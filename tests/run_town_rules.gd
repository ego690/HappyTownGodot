extends SceneTree

const RESULT_PATH := "res://../godot-rule-tests.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var content_db := root.get_node_or_null("ContentDB")
	var save_service := root.get_node_or_null("SaveService")
	var mcp_bridge := root.get_node_or_null("McpBridgeGame")
	var services_ok: bool = content_db != null and save_service != null and mcp_bridge != null
	var content_ok: bool = services_ok and bool(content_db.call("load_all"))
	var save_ok: bool = services_ok and bool(save_service.call("load_save"))
	var result: Dictionary
	if not services_ok:
		result = {"ok": false, "error": "services_missing"}
	elif not content_ok:
		result = {"ok": false, "error": "content_load_failed"}
	elif not save_ok:
		result = {"ok": false, "error": "save_load_failed"}
	else:
		result = mcp_bridge.call("_cmd_debug_run_rule_tests")
	_write_result(result)
	quit(0 if bool(result.get("ok", false)) else 1)


func _write_result(result: Dictionary) -> void:
	var file := FileAccess.open(RESULT_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Unable to write rule test result: %s" % RESULT_PATH)
		return
	file.store_string(JSON.stringify(result, "\t"))
