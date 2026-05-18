extends Node

const DEFAULT_MUSIC_ID := "bgm_bgm_main_menu_loop"
const MANIFEST_PATH := "res://data/manifests/audio_manifest.json"
const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const SFX_ALIASES := {
	"sfx__ui": "sfx_ui_click",
	"sfx__ui2": "sfx_ui_click_alt",
	"sfx": "sfx_shovel",
	"sfx_purchase": "sfx_ui_click_alt",
	"sfx_gift_open": "sfx_pack_open",
	"sfx_coin_throw": "sfx_ui_click_alt",
	"sfx_day_clear": "sfx_resource_submit",
}
const TRACK_VOLUMES := {
	"bgm_bgm_main_menu_loop": 0.42,
	"bgm_bgm_shop_loop": 0.38,
	"bgm_bgm_planning_loop": 0.36,
	"bgm_bgm_service_loop": 0.34,
	"bgm_bgm_road_roller_loop": 0.42,
	"bgm_mx_day_clear_stinger": 0.54,
	"sfx_menu_button": 0.76,
	"sfx_ui_click": 0.72,
	"sfx_ui_transition": 0.62,
	"sfx_blueprint_select": 0.82,
	"sfx_resource_submit": 0.58,
	"sfx_shovel": 0.66,
	"sfx_book_flip": 0.82,
	"sfx_build_complete": 0.62,
	"sfx_money_scatter": 0.6,
	"sfx_checkout_coin": 0.58,
	"sfx_pack_open": 0.6,
	"sfx_coin_throw": 0.62,
	"sfx_coin_pickup": 0.86,
}

var music_player: AudioStreamPlayer
var stinger_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []
var audio_manifest: Dictionary = {}
var music_volume: float = 1.0
var sfx_volume: float = 1.0
var current_music_id: String = ""
var current_stinger_id: String = ""
var pending_music_after_stinger: String = ""

func _ready() -> void:
	_ensure_audio_bus(MUSIC_BUS)
	_ensure_audio_bus(SFX_BUS)
	load_audio_manifest()
	music_player = AudioStreamPlayer.new()
	music_player.bus = MUSIC_BUS
	add_child(music_player)
	stinger_player = AudioStreamPlayer.new()
	stinger_player.bus = MUSIC_BUS
	stinger_player.finished.connect(_on_stinger_finished)
	add_child(stinger_player)
	for i in range(12):
		var player := AudioStreamPlayer.new()
		player.bus = SFX_BUS
		add_child(player)
		sfx_players.append(player)

func load_audio_manifest() -> bool:
	if not FileAccess.file_exists(MANIFEST_PATH):
		push_warning("Missing audio manifest: %s" % MANIFEST_PATH)
		audio_manifest = {}
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("Invalid audio manifest: %s" % MANIFEST_PATH)
		audio_manifest = {}
		return false
	audio_manifest = parsed
	return true

func play_music(id: String = DEFAULT_MUSIC_ID) -> bool:
	var entry: Dictionary = _audio_entry(id, "bgm")
	if entry.is_empty() or music_player == null:
		return false
	if current_music_id == id and music_player.playing:
		return true
	var stream: AudioStream = _load_stream(entry)
	if stream == null:
		return false
	_configure_loop(stream, bool(entry.get("loop", true)))
	music_player.stream = stream
	music_player.volume_db = _db_for(id, entry)
	music_player.play()
	current_music_id = id
	return true

func stop_music() -> void:
	if music_player:
		music_player.stop()
	current_music_id = ""

func play_road_roller_music() -> bool:
	return play_music("bgm_bgm_road_roller_loop")

func play_stinger(id: String, resume_music_id: String = "") -> bool:
	var entry: Dictionary = _audio_entry(id, "bgm")
	if entry.is_empty() or stinger_player == null:
		return false
	var stream: AudioStream = _load_stream(entry)
	if stream == null:
		return false
	_configure_loop(stream, false)
	pending_music_after_stinger = resume_music_id
	current_stinger_id = id
	if music_player:
		music_player.stop()
	if stinger_player.playing:
		stinger_player.stop()
	stinger_player.stream = stream
	stinger_player.volume_db = _db_for(id, entry)
	stinger_player.play()
	return true

func play_sfx(id: String) -> bool:
	var resolved_id: String = str(SFX_ALIASES.get(id, id))
	var entry: Dictionary = _audio_entry(resolved_id, "sfx")
	if entry.is_empty():
		return false
	var stream: AudioStream = _load_stream(entry)
	if stream == null:
		return false
	var player := _available_sfx_player()
	player.stream = stream
	player.volume_db = _db_for(resolved_id, entry)
	player.play()
	return true

func validate_audio_manifest() -> Dictionary:
	if audio_manifest.is_empty():
		load_audio_manifest()
	var missing_paths: Array[String] = []
	var wrong_kind: Array[String] = []
	for id: Variant in audio_manifest.keys():
		var entry: Dictionary = audio_manifest[id]
		var kind: String = str(entry.get("kind", ""))
		if kind != "bgm" and kind != "sfx":
			wrong_kind.append(str(id))
		var path: String = str(entry.get("path", ""))
		if path == "" or not ResourceLoader.exists(path):
			missing_paths.append("%s:%s" % [str(id), path])
	return {
		"ok": missing_paths.is_empty() and wrong_kind.is_empty(),
		"missing_paths": missing_paths,
		"wrong_kind": wrong_kind,
		"count": audio_manifest.size(),
	}

func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	if music_player and current_music_id != "":
		var entry: Dictionary = audio_manifest.get(current_music_id, {})
		music_player.volume_db = _db_for(current_music_id, entry)
	if stinger_player and stinger_player.playing and current_stinger_id != "":
		var stinger_entry: Dictionary = audio_manifest.get(current_stinger_id, {})
		stinger_player.volume_db = _db_for(current_stinger_id, stinger_entry)
	_update_bus_volume(MUSIC_BUS, music_volume)

func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	_update_bus_volume(SFX_BUS, sfx_volume)

func _audio_entry(id: String, expected_kind: String) -> Dictionary:
	if audio_manifest.is_empty():
		load_audio_manifest()
	var entry: Dictionary = audio_manifest.get(id, {})
	if entry.is_empty():
		push_warning("Missing audio id: %s" % id)
		return {}
	if str(entry.get("kind", "")) != expected_kind:
		push_warning("Audio id %s is not kind %s." % [id, expected_kind])
		return {}
	return entry

func _load_stream(entry: Dictionary) -> AudioStream:
	var path: String = str(entry.get("path", ""))
	if path == "" or not ResourceLoader.exists(path):
		push_warning("Missing audio resource: %s" % path)
		return null
	var stream: Resource = load(path)
	if stream is AudioStream:
		return stream
	push_warning("Resource is not an AudioStream: %s" % path)
	return null

func _db_for(id: String, entry: Dictionary) -> float:
	var entry_volume: float = float(entry.get("volume", 1.0))
	var track_volume: float = float(TRACK_VOLUMES.get(id, entry_volume))
	return linear_to_db(clampf(track_volume, 0.0, 1.0))

func _on_stinger_finished() -> void:
	current_stinger_id = ""
	if pending_music_after_stinger != "":
		var next_music := pending_music_after_stinger
		pending_music_after_stinger = ""
		play_music(next_music)

func _configure_loop(stream: AudioStream, loop_enabled: bool) -> void:
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop_enabled else AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamMP3:
		stream.loop = loop_enabled
	elif stream is AudioStreamOggVorbis:
		stream.loop = loop_enabled

func _available_sfx_player() -> AudioStreamPlayer:
	for player: AudioStreamPlayer in sfx_players:
		if not player.playing:
			return player
	return sfx_players[0]

func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var index: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, "Master")

func _update_bus_volume(bus_name: String, value: float) -> void:
	var index: int = AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(value, 0.0, 1.0)))
