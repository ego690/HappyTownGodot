extends Control

const WorldRules := preload("res://scripts/rules/WorldMapRules.gd")

@onready var title_label: Label = $Margin/Stack/Header/Title
@onready var supplies_label: Label = $Margin/Stack/Header/Supplies
@onready var map_panel: Panel = $Margin/Stack/Body/MapPanel
@onready var cells_layer: Control = $Margin/Stack/Body/MapPanel/CellsLayer
@onready var info_title: Label = $Margin/Stack/Body/InfoPanel/InfoMargin/InfoStack/InfoTitle
@onready var info_body: Label = $Margin/Stack/Body/InfoPanel/InfoMargin/InfoStack/InfoBody
@onready var choice_box: VBoxContainer = $Margin/Stack/Body/InfoPanel/InfoMargin/InfoStack/ChoiceBox
@onready var feedback_label: Label = $Margin/Stack/Feedback
@onready var move_button: Button = $Margin/Stack/Actions/MoveButton
@onready var resolve_button: Button = $Margin/Stack/Actions/ResolveButton
@onready var town_button: Button = $Margin/Stack/Actions/TownButton
@onready var menu_button: Button = $Margin/Stack/Actions/MenuButton

var selected_cell_id: String = ""

func _ready() -> void:
	AudioService.play_music("bgm_bgm_planning_loop")
	GameState.ensure_world_map()
	GameState.world_map_changed.connect(func(_map: Dictionary) -> void: _refresh())
	GameState.world_tile_resolved.connect(_on_world_tile_resolved)
	move_button.pressed.connect(_on_move_pressed)
	resolve_button.pressed.connect(_on_resolve_pressed)
	town_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx__ui")
		SceneRouter.go_to_game()
	)
	menu_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx__ui")
		SceneRouter.go_to_main_menu()
	)
	_refresh()

func _refresh() -> void:
	var map: Dictionary = GameState.ensure_world_map()
	title_label.text = "World Map | Chapter %d | Seed %d" % [int(map.get("chapter", 1)), int(map.get("seed", 0))]
	supplies_label.text = "Supplies %d | Roller %d | Pressure %d" % [
		int(map.get("map_gold", map.get("starting_map_gold", 0))),
		int(map.get("roller", {}).get("progress", -1)),
		WorldRules.roller_pressure(map),
	]
	move_button.text = "Move: %s" % ("On" if bool(map.get("selected_move_mode", false)) else "Off")
	town_button.disabled = str(map.get("active_tile_id", "")) == "" and GameState.run_state.get("phase", "") != "PREP"
	_rebuild_cells(map)
	_refresh_info(map)

func _rebuild_cells(map: Dictionary) -> void:
	for child in cells_layer.get_children():
		child.queue_free()
	var size: int = int(map.get("size", 9))
	var gap: float = 8.0
	var available: Vector2 = map_panel.size
	if available.x <= 0.0:
		available = Vector2(620, 620)
	var cell_size: float = floor(min((available.x - gap * float(size + 1)) / float(size), (available.y - gap * float(size + 1)) / float(size)))
	cell_size = clamp(cell_size, 42.0, 68.0)
	var offset: Vector2 = Vector2(
		max(12.0, (available.x - (cell_size * size + gap * float(size - 1))) * 0.5),
		max(12.0, (available.y - (cell_size * size + gap * float(size - 1))) * 0.5)
	)
	for cell: Dictionary in map.get("cells", []):
		var button := Button.new()
		var row := int(cell.get("row", 0))
		var col := int(cell.get("col", 0))
		var id := str(cell.get("id", ""))
		button.position = offset + Vector2(float(col) * (cell_size + gap), float(row) * (cell_size + gap))
		button.size = Vector2(cell_size, cell_size)
		button.custom_minimum_size = Vector2(cell_size, cell_size)
		var icon := _cell_icon(map, cell)
		button.icon = icon
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.text = "" if icon != null else _cell_text(map, cell)
		button.tooltip_text = _cell_tooltip(map, cell)
		button.disabled = not WorldRules.is_revealed(map, cell) or not bool(cell.get("walkable", false))
		button.modulate = _cell_color(map, cell)
		if id == selected_cell_id:
			button.text = "•" if button.text == "" else "[%s]" % button.text
		button.pressed.connect(func(cell_id := id) -> void:
			selected_cell_id = cell_id
			AudioService.play_sfx("sfx_menu_button")
			if bool(GameState.world_map_state.get("selected_move_mode", false)) and GameState.can_move_world_to(cell_id):
				var result := GameState.move_world_to(cell_id)
				feedback_label.text = _result_text(result)
			else:
				_refresh()
		)
		cells_layer.add_child(button)

func _refresh_info(map: Dictionary) -> void:
	for child in choice_box.get_children():
		child.queue_free()
	var cell := WorldRules.get_cell_by_id(map, selected_cell_id)
	if cell.is_empty():
		var pos: Dictionary = map.get("player_pos", {})
		cell = WorldRules.get_cell(map, int(pos.get("row", 0)), int(pos.get("col", 0)))
		selected_cell_id = str(cell.get("id", ""))
	var type := str(cell.get("type", ""))
	var type_info := ContentDB.world_tile_info(type)
	var region := ContentDB.world_region(str(cell.get("region_id", "")))
	info_title.text = "%s | %s" % [str(type_info.get("label", type)), str(region.get("shortName", region.get("short_name", cell.get("region_id", ""))))]
	info_body.text = "%s\nStatus: %s\nCell %s | Time penalty %d" % [
		str(region.get("desc", "")),
		WorldRules.status_label(map, cell),
		str(cell.get("id", "")),
		WorldRules.cell_time_penalty(map, cell),
	]
	resolve_button.disabled = cell.is_empty() or not WorldRules.is_revealed(map, cell) or str(cell.get("id", "")) != _player_cell_id(map)
	if not map.get("pending_choice", {}).is_empty():
		_build_choice_buttons(map.get("pending_choice", {}))

func _build_choice_buttons(choice: Dictionary) -> void:
	var title := Label.new()
	title.text = str(choice.get("title", "Choice"))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice_box.add_child(title)
	for option: Dictionary in choice.get("options", []):
		var button := Button.new()
		button.custom_minimum_size = Vector2(260, 48)
		button.text = "%s\n%s" % [str(option.get("label", option.get("id", ""))), str(option.get("desc", ""))]
		button.disabled = bool(option.get("disabled", false))
		button.tooltip_text = str(option.get("disabledReason", ""))
		button.pressed.connect(func(id := str(option.get("id", ""))) -> void:
			var result := GameState.choose_world_option(id)
			feedback_label.text = _result_text(result)
			AudioService.play_sfx("sfx_purchase" if bool(result.get("ok", false)) else "sfx_menu_button")
		)
		choice_box.add_child(button)

func _on_move_pressed() -> void:
	AudioService.play_sfx("sfx__ui")
	GameState.toggle_world_move_mode()

func _on_resolve_pressed() -> void:
	AudioService.play_sfx("sfx__ui")
	var result := GameState.resolve_current_world_tile()
	feedback_label.text = _result_text(result)
	if str(result.get("action", "")) == "encounter":
		SceneRouter.go_to_game()

func _on_world_tile_resolved(result: Dictionary) -> void:
	feedback_label.text = _result_text(result)

func _cell_text(map: Dictionary, cell: Dictionary) -> String:
	if not WorldRules.is_revealed(map, cell):
		return "?"
	if str(cell.get("id", "")) == _player_cell_id(map):
		return "P"
	var type := str(cell.get("type", ""))
	if WorldRules.is_completed(map, cell):
		return "ok"
	var marks := WorldRules.roller_mark_turns(map, cell)
	if marks > 0:
		return "!%d" % marks
	var labels := {
		"START": "S",
		"EMPTY": ".",
		"NORMAL": "N",
		"ELITE": "E",
		"EVENT": "?",
		"REST": "R",
		"SHOP": "$",
		"CHEST": "C",
		"LOOKOUT": "L",
		"OBSTACLE": "X",
		"BOSS": "B",
	}
	return labels.get(type, type.left(1))

func _cell_icon(map: Dictionary, cell: Dictionary) -> Texture2D:
	if not WorldRules.is_revealed(map, cell):
		return _load_texture(_pick_asset_path(["fog_cloud_01", "fog_cloud_02", "fog_cloud_03"]))
	if str(cell.get("id", "")) == _player_cell_id(map):
		return _load_texture(_pick_asset_path(["move_target", "poi_start"]))
	if WorldRules.is_completed(map, cell):
		return _load_texture(_pick_asset_path(["completed_stamp", "reward_claimed_stamp"]))
	var marks := WorldRules.roller_mark_turns(map, cell)
	if marks > 0:
		return _load_texture(_pick_asset_path(["pressure_tape", "roller_warning", "pressure_tracks"]))
	if WorldRules.can_move_to(map, cell):
		return _load_texture(_pick_asset_path(["move_target"]))
	var type := str(cell.get("type", ""))
	var candidates: Array[String] = []
	match type:
		"START":
			candidates.append("poi_start")
		"EMPTY":
			candidates.append("region_bg_grass_neutral_01")
			candidates.append("region_tile_oldtown_edge")
		"NORMAL":
			candidates.append("poi_normal")
			candidates.append("center_poi_combat")
		"ELITE":
			candidates.append("poi_elite")
		"EVENT":
			candidates.append("poi_event")
			candidates.append("center_poi_event")
		"REST":
			candidates.append("poi_rest")
			candidates.append("center_poi_rest")
		"SHOP":
			candidates.append("poi_shop")
			candidates.append("center_poi_shop")
		"CHEST":
			candidates.append("poi_chest")
		"LOOKOUT":
			candidates.append("poi_lookout")
		"OBSTACLE":
			candidates.append("poi_obstacle")
			candidates.append("center_poi_obstacle")
		"BOSS":
			candidates.append("poi_boss")
		_:
			candidates.append("region_bg_grass_neutral_01")
	return _load_texture(_pick_asset_path(candidates))

func _cell_tooltip(map: Dictionary, cell: Dictionary) -> String:
	var info := ContentDB.world_tile_info(str(cell.get("type", "")))
	return "%s\n%s\n%s" % [
		str(info.get("label", cell.get("type", ""))),
		str(ContentDB.world_region(str(cell.get("region_id", ""))).get("shortName", cell.get("region_id", ""))),
		WorldRules.status_label(map, cell),
	]

func _cell_color(map: Dictionary, cell: Dictionary) -> Color:
	if not WorldRules.is_revealed(map, cell):
		return Color(0.58, 0.66, 0.68, 0.72)
	if not bool(cell.get("walkable", false)):
		return Color(0.42, 0.45, 0.43, 1.0)
	if str(cell.get("id", "")) == _player_cell_id(map):
		return Color(1.0, 0.88, 0.36, 1.0)
	if WorldRules.can_move_to(map, cell):
		return Color(0.67, 0.9, 0.72, 1.0)
	if WorldRules.is_completed(map, cell):
		return Color(0.76, 0.88, 0.96, 1.0)
	if WorldRules.roller_mark_turns(map, cell) > 0:
		return Color(0.98, 0.64, 0.46, 1.0)
	match str(cell.get("region_id", "")):
		"VOLCANO":
			return Color(0.96, 0.72, 0.55, 1.0)
		"GHOST":
			return Color(0.72, 0.74, 0.92, 1.0)
		"FINANCE":
			return Color(0.74, 0.86, 0.96, 1.0)
		_:
			return Color(0.78, 0.9, 0.72, 1.0)

func _player_cell_id(map: Dictionary) -> String:
	var pos: Dictionary = map.get("player_pos", {})
	return WorldRules.cell_id(int(pos.get("row", 0)), int(pos.get("col", 0)))

func _result_text(result: Dictionary) -> String:
	if not bool(result.get("ok", false)):
		return "Unavailable: %s" % str(result.get("reason", "unknown"))
	var action := str(result.get("action", "choice"))
	if action == "encounter":
		return "Encounter launched. Build the town to clear this route."
	if result.has("reward"):
		var reward: Dictionary = result.get("reward", {})
		return "Reward: +%d supplies, +%d blueprints." % [int(reward.get("mapGold", 0)), int(reward.get("packCount", 0))]
	if action == "choice":
		return "Choose how to resolve this stop."
	if result.has("option"):
		return "Resolved: %s." % str(result.get("option", {}).get("label", "choice"))
	return "Resolved: %s." % action

func _pick_asset_path(candidates: Array[String]) -> String:
	for candidate: String in candidates:
		var path := ContentDB.world_map_asset_path(candidate)
		if path != "":
			return path
	return ""

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
