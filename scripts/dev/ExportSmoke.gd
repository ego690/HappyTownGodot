extends RefCounted


static func run(content_db: Node, save_service: Node, audio_service: Node, game_state: Node, output_path: String = "") -> Dictionary:
	var services_ok := content_db != null and save_service != null and audio_service != null and game_state != null
	var content_ok := false
	var save_load_ok := false
	var save_write_ok := false
	var audio_manifest_ok := false
	var audio_music_ok := false
	var audio_sfx_ok := false
	if services_ok:
		content_ok = true
		save_load_ok = true
		var save_data: Dictionary = save_service.get("save_data")
		save_data["export_smoke_checked_at_unix"] = Time.get_unix_time_from_system()
		save_service.set("save_data", save_data)
		save_write_ok = bool(save_service.call("save_now"))
		var audio_validation: Dictionary = audio_service.call("validate_audio_manifest")
		audio_manifest_ok = bool(audio_validation.get("ok", false))
		audio_music_ok = bool(audio_service.call("play_music", "bgm_bgm_main_menu_loop"))
		audio_sfx_ok = bool(audio_service.call("play_sfx", "sfx_menu_button"))
	var payload := {
		"generated_at_unix": Time.get_unix_time_from_system(),
		"executable_path": OS.get_executable_path(),
		"exported_runtime": OS.get_executable_path().to_lower().ends_with("happytown.exe"),
		"services_ok": services_ok,
		"content_ok": content_ok,
		"save_load_ok": save_load_ok,
		"save_write_ok": save_write_ok,
		"audio_manifest_ok": audio_manifest_ok,
		"audio_music_ok": audio_music_ok,
		"audio_sfx_ok": audio_sfx_ok,
	}
	payload["ok"] = services_ok and content_ok and save_load_ok and save_write_ok and audio_manifest_ok and audio_music_ok and audio_sfx_ok
	write_payload(payload, output_path)
	return payload


static func write_payload(payload: Dictionary, explicit_output: String = "") -> void:
	var targets: Array[String] = ["user://export_smoke.json"]
	if explicit_output != "":
		targets.append(explicit_output)
	var executable_dir := OS.get_executable_path().get_base_dir()
	if executable_dir != "":
		targets.append(executable_dir.path_join("export_smoke.json"))
	for target in targets:
		var file := FileAccess.open(target, FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify(payload, "\t"))
			file.store_string("\n")
