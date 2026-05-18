extends Control

const ThemeFactory := preload("res://scripts/ui/ThemeFactory.gd")
const ExportSmoke := preload("res://scripts/dev/ExportSmoke.gd")

@onready var status: Label = $Status
@onready var error_panel: PanelContainer = $ErrorPanel
@onready var error_message: Label = $ErrorPanel/Margin/Stack/Message

func _ready() -> void:
	status.text = "正在启动幸福小镇..."
	call_deferred("_boot")


func _boot() -> void:
	await get_tree().process_frame
	status.text = "正在加载界面..."
	await get_tree().process_frame
	get_tree().root.theme = ThemeFactory.create_theme()
	status.text = "正在加载游戏内容..."
	await get_tree().process_frame
	var content_ok: bool = ContentDB.load_all()
	status.text = "正在读取存档..."
	await get_tree().process_frame
	var save_ok: bool = SaveService.load_save()
	if not content_ok:
		_show_error("内容加载失败。请检查 data/content 和 data/manifests 里的 JSON 或资源清单。")
		if _should_run_rule_tests():
			print(JSON.stringify({"ok": false, "error": "content_load_failed"}))
			get_tree().quit(1)
		return
	if not save_ok:
		status.text = "存档异常，已使用默认存档。"
	else:
		status.text = "正在应用设置..."
	await get_tree().process_frame
	GameState.apply_current_menu_settings()
	if _should_run_rule_tests():
		var result: Dictionary = McpBridgeGame._cmd_debug_run_rule_tests()
		print(JSON.stringify(result))
		get_tree().quit(0 if bool(result.get("ok", false)) else 1)
		return
	if _should_run_visual_smoke():
		await get_tree().process_frame
		SceneRouter.go_to_main_menu()
		await get_tree().process_frame
		var visual_smoke := preload("res://scripts/dev/VisualSmoke.gd").new()
		add_child(visual_smoke)
		await visual_smoke.run()
		get_tree().quit(0)
		return
	if _should_run_export_smoke():
		var result := ExportSmoke.run(ContentDB, SaveService, AudioService, GameState, _smoke_output_path())
		print(JSON.stringify(result))
		get_tree().quit(0 if bool(result.get("ok", false)) else 1)
		return
	status.text = "正在进入主菜单..."
	await get_tree().process_frame
	var change_error: int = SceneRouter.try_change(SceneRouter.MAIN_MENU)
	if change_error != OK:
		_show_error("主菜单打开失败。Godot 错误码：%d" % change_error)


func _should_run_rule_tests() -> bool:
	return OS.get_cmdline_args().has("--run-rule-tests") or OS.get_cmdline_user_args().has("--run-rule-tests")

func _should_run_visual_smoke() -> bool:
	return OS.get_cmdline_args().has("--run-visual-smoke") or OS.get_cmdline_user_args().has("--run-visual-smoke")

func _should_run_export_smoke() -> bool:
	return OS.get_cmdline_args().has("--run-export-smoke") or OS.get_cmdline_user_args().has("--run-export-smoke")

func _smoke_output_path() -> String:
	for arg in OS.get_cmdline_user_args():
		var text := str(arg)
		if text.begins_with("--smoke-output="):
			return text.trim_prefix("--smoke-output=")
	return ""

func _show_error(message: String) -> void:
	status.visible = false
	error_panel.visible = true
	error_message.text = message
