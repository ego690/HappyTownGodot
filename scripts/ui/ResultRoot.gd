extends Control

@onready var title_label: Label = $Panel/Margin/Stack/Title
@onready var reward_art: TextureRect = $Panel/Margin/Stack/RewardArt
@onready var summary_label: Label = $Panel/Margin/Stack/Summary
@onready var reward_label: Label = $Panel/Margin/Stack/Reward
@onready var unlocks_button: Button = $Panel/Margin/Stack/Actions/UnlocksButton
@onready var new_run_button: Button = $Panel/Margin/Stack/Actions/NewRunButton
@onready var menu_button: Button = $Panel/Margin/Stack/Actions/MenuButton


func _ready() -> void:
	var settlement: Dictionary = GameState.run_state.get("settlement", {})
	var status: String = str(GameState.run_state.get("finish_status", ""))
	if status == "GAME_OVER" or not bool(settlement.get("success", false)):
		AudioService.play_road_roller_music()
	else:
		AudioService.play_music("bgm_bgm_main_menu_loop")
	unlocks_button.disabled = false
	unlocks_button.text = "局外解锁"
	new_run_button.text = "新一局"
	menu_button.text = "主菜单"
	unlocks_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_meta_unlocks()
	)
	new_run_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_hero_select()
	)
	menu_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_main_menu()
	)
	_refresh()


func _refresh() -> void:
	var settlement: Dictionary = GameState.run_state.get("settlement", {})
	var status: String = str(GameState.run_state.get("finish_status", ""))
	var won: bool = status == "VICTORY" or bool(settlement.get("success", false))
	var surplus: int = int(settlement.get("surplus", int(settlement.get("final_gold", GameState.run_state.get("gold", 0))) - int(settlement.get("target", GameState.get_current_quota()))))
	title_label.text = "阶段复兴完成" if won else "经营中止"
	reward_art.texture = _load_texture(ContentDB.ui_asset_path("reward-chest" if won else "collection-empty"))
	unlocks_button.icon = _load_texture(ContentDB.ui_asset_path("meta-unlock-star"))
	new_run_button.icon = _load_texture(ContentDB.ui_asset_path("blueprint-pack"))
	for button: Button in [unlocks_button, new_run_button]:
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary_label.text = "第 %d 天 | 最终 %d / 目标 %d | 余量 %+d | 游客 %d" % [
		int(settlement.get("day", GameState.run_state.get("day", 1))),
		int(settlement.get("final_gold", GameState.run_state.get("gold", 0))),
		int(settlement.get("target", GameState.get_current_quota())),
		surplus,
		int(settlement.get("visitors_served", 0)),
	]
	var reward_parts: String = _reward_parts_text(settlement)
	reward_label.text = "局外奖励 %s = +%d | 当前繁荣 %d" % [
		reward_parts,
		int(settlement.get("meta_reward", 0)),
		int(GameState.profile.get("meta_currency", 0)),
	]

func _reward_parts_text(settlement: Dictionary) -> String:
	var labels := PackedStringArray()
	for part: Dictionary in settlement.get("reward_parts", []):
		labels.append("%s +%d" % [str(part.get("label", part.get("id", "Reward"))), int(part.get("value", 0))])
	if labels.is_empty():
		labels.append("基础 +%d" % int(settlement.get("meta_reward_base", settlement.get("meta_reward", 0))))
		if int(settlement.get("meta_reward_bonus", 0)) > 0:
			labels.append("遗物 +%d" % int(settlement.get("meta_reward_bonus", 0)))
	return " + ".join(labels)

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
