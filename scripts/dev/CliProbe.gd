extends SceneTree

const OUTPUT_PATH := "res://data/manifests/cli_probe.json"


func _init() -> void:
	var payload := {
		"ok": true,
		"engine_version": Engine.get_version_info(),
		"cmdline_args": OS.get_cmdline_args(),
		"cmdline_user_args": OS.get_cmdline_user_args(),
	}
	var file := FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(payload, "\t"))
		file.store_string("\n")
	quit()
