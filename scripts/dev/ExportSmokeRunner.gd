extends SceneTree

const ExportSmoke := preload("res://scripts/dev/ExportSmoke.gd")

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var content_db := root.get_node_or_null("ContentDB")
	var save_service := root.get_node_or_null("SaveService")
	var audio_service := root.get_node_or_null("AudioService")
	var game_state := root.get_node_or_null("GameState")
	if content_db:
		content_db.call("load_all")
	if save_service:
		save_service.call("load_save")
	var payload := ExportSmoke.run(content_db, save_service, audio_service, game_state, _explicit_output_path())
	print(JSON.stringify(payload))
	quit(0 if bool(payload["ok"]) else 1)


func _explicit_output_path() -> String:
	for arg in OS.get_cmdline_user_args():
		var text := str(arg)
		if text.begins_with("--smoke-output="):
			return text.trim_prefix("--smoke-output=")
	return ""
