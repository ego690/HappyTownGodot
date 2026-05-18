extends Control

@onready var music_slider: HSlider = $Panel/Margin/Stack/MusicSlider
@onready var title_label: Label = $Panel/Margin/Stack/Title
@onready var music_label: Label = $Panel/Margin/Stack/MusicLabel
@onready var sfx_label: Label = $Panel/Margin/Stack/SfxLabel
@onready var sfx_slider: HSlider = $Panel/Margin/Stack/SfxSlider
@onready var feedback_label: Label = $Panel/Margin/Stack/Feedback
@onready var game_actions: HBoxContainer = $Panel/Margin/Stack/GameActions
@onready var resume_button: Button = $Panel/Margin/Stack/GameActions/ResumeButton
@onready var restart_button: Button = $Panel/Margin/Stack/GameActions/RestartButton
@onready var surrender_button: Button = $Panel/Margin/Stack/GameActions/SurrenderButton
@onready var debug_actions: HBoxContainer = $Panel/Margin/Stack/DebugActions
@onready var reset_tutorial_button: Button = $Panel/Margin/Stack/DebugActions/ResetTutorialButton
@onready var skip_tutorial_debug_button: Button = $Panel/Margin/Stack/DebugActions/SkipTutorialDebugButton
@onready var reset_meta_button: Button = $Panel/Margin/Stack/DebugActions/ResetMetaButton
@onready var menu_button: Button = $Panel/Margin/Stack/NavActions/MenuButton
@onready var back_button: Button = $Panel/Margin/Stack/NavActions/BackButton

var return_scene: String = "main_menu"
var _loading_values: bool = false


func _ready() -> void:
	title_label.text = "设置"
	music_label.text = "音乐"
	sfx_label.text = "音效"
	resume_button.text = "继续"
	restart_button.text = "重开当天"
	surrender_button.text = "认输"
	reset_tutorial_button.text = "重置教程"
	reset_meta_button.text = "重置解锁"
	menu_button.text = "主菜单"
	back_button.text = "返回"
	return_scene = str(SceneRouter.route_context.get("return_scene", "main_menu"))
	var settings: Dictionary = GameState.profile.get("menu_settings", {})
	_loading_values = true
	music_slider.value = float(settings.get("music_volume", 1.0))
	sfx_slider.value = float(settings.get("sfx_volume", 1.0))
	_loading_values = false
	game_actions.visible = return_scene == "game"
	debug_actions.visible = OS.is_debug_build()
	music_slider.value_changed.connect(func(value: float) -> void:
		_on_volume_changed("music_volume", value)
	)
	sfx_slider.value_changed.connect(func(value: float) -> void:
		_on_volume_changed("sfx_volume", value)
	)
	resume_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_game()
	)
	restart_button.pressed.connect(_on_restart_pressed)
	surrender_button.pressed.connect(_on_surrender_pressed)
	reset_tutorial_button.pressed.connect(_on_reset_tutorial_pressed)
	skip_tutorial_debug_button.pressed.connect(_on_skip_tutorial_debug_pressed)
	reset_meta_button.pressed.connect(_on_reset_meta_pressed)
	menu_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_main_menu()
	)
	back_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		_go_back()
	)
	_refresh_debug_labels()


func _on_volume_changed(key: String, value: float) -> void:
	if _loading_values:
		return
	GameState.update_menu_settings({key: value})
	feedback_label.text = "已保存。"


func _on_restart_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	GameState.start_day()
	SceneRouter.go_to_game()


func _on_surrender_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	var settlement := {
		"day": int(GameState.run_state.get("day", 1)),
		"success": false,
		"final_gold": int(GameState.run_state.get("gold", 0)),
		"target": GameState.get_current_quota(),
		"visitors_served": 0,
		"meta_reward": 0,
	}
	GameState.finish_run("GAME_OVER", settlement)
	SceneRouter.go_to_result(settlement)

func _on_reset_tutorial_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	GameState.reset_tutorial()
	feedback_label.text = "教程已重置。"
	_refresh_debug_labels()

func _on_skip_tutorial_debug_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	var tutorial: Dictionary = GameState.profile.get("tutorial", {})
	var next_value: bool = not bool(tutorial.get("skip_in_debug", false))
	GameState.update_tutorial_state({"skip_in_debug": next_value})
	feedback_label.text = "调试跳过教程：%s。" % ("开" if next_value else "关")
	_refresh_debug_labels()

func _on_reset_meta_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	GameState.reset_meta_unlocks()
	feedback_label.text = "局外解锁已重置。"


func _go_back() -> void:
	if return_scene == "game":
		SceneRouter.go_to_game()
	else:
		SceneRouter.go_to_main_menu()

func _refresh_debug_labels() -> void:
	if not OS.is_debug_build():
		return
	var tutorial: Dictionary = GameState.profile.get("tutorial", {})
	skip_tutorial_debug_button.text = "跳过教程：%s" % ("开" if bool(tutorial.get("skip_in_debug", false)) else "关")
