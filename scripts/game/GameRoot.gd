extends Control

const ThemeFactory := preload("res://scripts/ui/ThemeFactory.gd")

@onready var topbar: Label = $Margin/Stack/Topbar
@onready var board: Panel = $Margin/Stack/BoardFrame/Board
@onready var back_button: Button = $Margin/Stack/Dock/SideDock/Actions/BackButton
@onready var blueprint_bar: HBoxContainer = $Margin/Stack/Dock/BlueprintScroll/BlueprintBar
@onready var hero_skill_button: Button = $Margin/Stack/Dock/SideDock/ItemSkillBar/HeroSkillButton
@onready var held_items_bar: HBoxContainer = $Margin/Stack/Dock/SideDock/ItemSkillBar/HeldItemsBar
@onready var service_button: Button = $Margin/Stack/Dock/SideDock/Actions/ServiceButton
@onready var confirm_button: Button = $Margin/Stack/Dock/SideDock/Actions/ConfirmButton
@onready var expand_button: Button = $Margin/Stack/Dock/SideDock/Actions/ExpandButton
@onready var demolish_button: Button = $Margin/Stack/Dock/SideDock/Actions/DemolishButton
@onready var service_progress: ProgressBar = $Margin/Stack/Dock/SideDock/ServiceProgress
@onready var settings_button: Button = $Margin/Stack/Dock/SideDock/Actions/SettingsButton
@onready var settlement_label: Label = $Margin/Stack/SettlementLabel
@onready var tutorial_overlay: CanvasLayer = $TutorialOverlay

var expand_mode: bool = false
var demolish_mode: bool = false
var active_item_id: String = ""
var last_settlement_audio_key: String = ""

func _ready() -> void:
	_ensure_play_session()
	if get_tree().root.theme == null:
		get_tree().root.theme = ThemeFactory.create_theme()
	_apply_static_text()
	_apply_static_icons()
	_apply_text_overrides()
	_bind_button_audio(back_button, false)
	_bind_button_audio(service_button, false)
	_bind_button_audio(confirm_button, false)
	_bind_button_audio(expand_button)
	_bind_button_audio(demolish_button)
	_bind_button_audio(settings_button, false)
	_bind_button_audio(hero_skill_button, false)
	back_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx__ui")
		SceneRouter.go_to_main_menu()
	)
	board.cell_clicked.connect(_on_cell_clicked)
	board.hover_cell_changed.connect(_on_hover_cell_changed)
	service_button.pressed.connect(_on_service_pressed)
	confirm_button.pressed.connect(_on_confirm_pressed)
	hero_skill_button.pressed.connect(_on_hero_skill_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	expand_button.toggled.connect(_on_expand_toggled)
	demolish_button.toggled.connect(_on_demolish_toggled)
	_refresh()
	_sync_music_for_phase()
	GameState.run_started.connect(func(_run_state: Dictionary) -> void:
		_refresh()
		_sync_music_for_phase()
	)
	GameState.run_changed.connect(func(_run_state: Dictionary) -> void:
		_refresh()
		_sync_music_for_phase()
	)
	GameState.inventory_changed.connect(func(_inventory: Dictionary) -> void: _rebuild_blueprints())
	GameState.held_items_changed.connect(func(_items: Array) -> void: _rebuild_item_slots())
	GameState.selected_blueprint_changed.connect(func(_building_id: String) -> void: _rebuild_blueprints())
	GameState.expansion_changed.connect(_on_expansion_changed)
	GameState.demolition_changed.connect(_on_demolition_changed)
	GameState.service_progress_changed.connect(_on_service_progress)
	GameState.settlement_ready.connect(_on_settlement_ready)
	_rebuild_blueprints()
	_rebuild_item_slots()
	call_deferred("_maybe_start_tutorial")

func _refresh() -> void:
	var run: Dictionary = GameState.run_state
	var day := int(run.get("day", 1))
	var level: Dictionary = run.get("level", ContentDB.level_for_day(day, false))
	var time_text: String = _remaining_time_text(run)
	topbar.text = "第 %d 天 | %s | 金币 %d | 目标 %d | %s | 关卡 %s" % [
		day,
		run.get("hero_id", "MAYOR"),
		int(run.get("gold", 0)),
		GameState.get_current_quota(),
		time_text,
		level.get("id", "OPENING"),
	]
	service_button.disabled = run.get("phase", "PREP") != "PREP"
	service_button.text = "开始营业"
	confirm_button.disabled = run.get("phase", "PREP") != "SETTLEMENT"
	confirm_button.text = "确认结算"
	expand_button.disabled = run.get("phase", "PREP") != "PREP" or GameState.is_grid_fully_unlocked()
	expand_button.text = "扩建 %dG" % GameState.get_expansion_cost()
	demolish_button.disabled = run.get("phase", "PREP") != "PREP"
	demolish_button.text = "拆除 -5G"
	settings_button.text = "设置"
	back_button.text = "主菜单"
	if expand_button.disabled and expand_button.button_pressed:
		expand_button.button_pressed = false
		expand_mode = false
	if demolish_button.disabled and demolish_button.button_pressed:
		demolish_button.button_pressed = false
		demolish_mode = false
	service_progress.visible = run.get("phase", "PREP") == "SIM"
	var hero: Dictionary = ContentDB.hero(str(run.get("hero_id", "MAYOR")))
	hero_skill_button.text = "%s (%d)" % [
		str(hero.get("activeName", hero.get("active_name", "Skill"))),
		int(run.get("skill_uses", 0)),
	]
	hero_skill_button.tooltip_text = str(hero.get("activeDesc", hero.get("active_desc", "")))
	hero_skill_button.disabled = run.get("phase", "PREP") != "PREP" or int(run.get("skill_uses", 0)) <= 0
	_rebuild_item_slots()

func _sync_music_for_phase() -> void:
	var phase: String = str(GameState.run_state.get("phase", "PREP"))
	if phase == "PREP":
		AudioService.play_music("bgm_bgm_planning_loop")
	elif phase == "SIM":
		AudioService.play_music("bgm_bgm_service_loop")
	elif phase == "SHOP":
		AudioService.play_music("bgm_bgm_shop_loop")
	elif phase == "FINISHED":
		AudioService.play_road_roller_music()

func _process(delta: float) -> void:
	GameState.advance_service(delta)

func _rebuild_blueprints() -> void:
	for child in blueprint_bar.get_children():
		child.queue_free()
	var inventory: Dictionary = GameState.run_state.get("inventory", {})
	var shown_count: int = 0
	for building_id in inventory.keys():
		var count := int(inventory[building_id])
		if count <= 0:
			continue
		var building := ContentDB.building(str(building_id))
		var cost: int = int(building.get("cost", 0))
		var button := Button.new()
		button.custom_minimum_size = Vector2(150, 150)
		button.icon = _load_texture(ContentDB.building_asset_path(str(building_id), "thumb"))
		button.expand_icon = false
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.add_theme_constant_override("icon_max_width", 78)
		button.add_theme_constant_override("h_separation", 4)
		button.add_theme_font_size_override("font_size", 14)
		button.add_theme_color_override("font_color", Color(0.13, 0.25, 0.22, 1.0))
		button.add_theme_color_override("font_disabled_color", Color(0.23, 0.3, 0.28, 0.72))
		button.text = "%s\nx%d  %dG" % [str(building.get("name", building_id)), count, int(building.get("cost", 0))]
		button.disabled = int(GameState.run_state.get("gold", 0)) < cost and not bool(building.get("can_build_with_debt", false))
		button.tooltip_text = str(building.get("desc", ""))
		if str(building_id) == GameState.selected_blueprint_id:
			button.text = "已选\n" + button.text
		button.pressed.connect(func(id := str(building_id)) -> void:
			AudioService.play_sfx("sfx_blueprint_select")
			GameState.select_blueprint(id)
		)
		_bind_button_audio(button, false)
		blueprint_bar.add_child(button)
		shown_count += 1
	if shown_count == 0:
		var empty_label := Label.new()
		empty_label.custom_minimum_size = Vector2(360, 132)
		empty_label.text = "暂无可用蓝图"
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		empty_label.add_theme_color_override("font_color", Color(0.32, 0.43, 0.4, 1.0))
		empty_label.add_theme_font_size_override("font_size", 18)
		blueprint_bar.add_child(empty_label)

func _rebuild_item_slots() -> void:
	for child in held_items_bar.get_children():
		child.queue_free()
	var items: Array = GameState.run_state.get("held_items", [])
	if not items.has(active_item_id):
		active_item_id = ""
	if items.is_empty():
		var empty_label := Label.new()
		empty_label.custom_minimum_size = Vector2(140, 36)
		empty_label.text = "道具：无"
		empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		held_items_bar.add_child(empty_label)
		return
	for item_id_variant: Variant in items:
		var item_id: String = str(item_id_variant)
		var item: Dictionary = ContentDB.consumable(item_id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(156, 48)
		button.icon = _load_texture(ContentDB.consumable_asset_path(item_id))
		button.expand_icon = false
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 28)
		button.text = "%s%s" % ["> " if item_id == active_item_id else "", str(item.get("name", item_id))]
		button.tooltip_text = str(item.get("desc", ""))
		button.disabled = GameState.run_state.get("phase", "PREP") != "PREP"
		button.pressed.connect(func(id := item_id) -> void:
			_on_item_slot_pressed(id)
		)
		_bind_button_audio(button, false)
		held_items_bar.add_child(button)

func _on_cell_clicked(cell_idx: int) -> void:
	if not _allows_prep_actions():
		return
	if active_item_id != "":
		var result: Dictionary = GameState.use_consumable(active_item_id, cell_idx)
		if bool(result.get("ok", false)):
			AudioService.play_sfx("sfx_purchase")
			settlement_label.text = "Used %s." % str(ContentDB.consumable(active_item_id).get("name", active_item_id))
			active_item_id = ""
			_refresh()
		else:
			AudioService.play_sfx("sfx_menu_button")
			settlement_label.text = "Choose a valid building target."
	elif expand_mode:
		if GameState.expand_cell(cell_idx):
			AudioService.play_sfx("sfx_shovel")
	elif demolish_mode:
		var result: Dictionary = GameState.demolish_cell(cell_idx)
		if bool(result.get("demolished", false)):
			AudioService.play_sfx("sfx_shovel")
	else:
		if GameState.place_selected_building(cell_idx):
			if board.has_method("spawn_build_effect"):
				board.spawn_build_effect(cell_idx)
			AudioService.play_sfx("sfx_build_complete")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_clear_selected_tool()
	elif event.is_action_pressed("ui_cancel"):
		_clear_selected_tool()

func _clear_selected_tool() -> void:
	expand_mode = false
	demolish_mode = false
	expand_button.button_pressed = false
	demolish_button.button_pressed = false
	board.expand_mode = false
	board.demolish_mode = false
	active_item_id = ""
	GameState.selected_blueprint_id = ""
	GameState.select_tool("")
	board.queue_redraw()
	_rebuild_blueprints()
	_rebuild_item_slots()

func _on_hover_cell_changed(cell_idx: int) -> void:
	if cell_idx < 0:
		settlement_label.text = ""
	elif expand_mode:
		settlement_label.text = "扩建地块 %d，花费 %dG。" % [cell_idx, GameState.get_expansion_cost()]
	elif demolish_mode:
		if GameState.run_state.get("owned_relic_ids", []).has("ROLE_ARCHITECT_REUSE"):
			settlement_label.text = "拆除地块 %d，并返还建造费用。" % cell_idx
		else:
			settlement_label.text = "拆除地块 %d，花费 5G。" % cell_idx

func _on_service_pressed() -> void:
	if not _allows_prep_actions():
		return
	AudioService.play_sfx("sfx__ui")
	AudioService.play_music("bgm_bgm_service_loop")
	var settlement := GameState.run_service_phase()
	_on_settlement_ready(settlement)

func _on_confirm_pressed() -> void:
	AudioService.play_sfx("sfx__ui")
	GameState.confirm_settlement()
	_refresh()
	if GameState.run_state.get("phase", "PREP") == "SHOP":
		AudioService.play_music("bgm_bgm_shop_loop")
		SceneRouter.go_to_shop()
	elif GameState.run_state.get("phase", "FINISHED") == "FINISHED":
		SceneRouter.go_to_result(GameState.run_state.get("settlement", {}))

func _on_hero_skill_pressed() -> void:
	if not _allows_prep_actions():
		return
	var result: Dictionary = GameState.use_hero_skill()
	if bool(result.get("ok", false)):
		AudioService.play_sfx("sfx_purchase")
		settlement_label.text = _hero_skill_feedback(result)
	else:
		AudioService.play_sfx("sfx_menu_button")
		settlement_label.text = "Skill unavailable."
	_refresh()

func _on_item_slot_pressed(item_id: String) -> void:
	if not _allows_prep_actions():
		return
	var item: Dictionary = ContentDB.consumable(item_id)
	if str(item.get("type", "")) == "TARGET":
		active_item_id = "" if active_item_id == item_id else item_id
		expand_mode = false
		demolish_mode = false
		expand_button.button_pressed = false
		demolish_button.button_pressed = false
		settlement_label.text = "Choose a building for %s." % str(item.get("name", item_id))
		AudioService.play_sfx("sfx_menu_button")
		_rebuild_item_slots()
		return
	var result: Dictionary = GameState.use_consumable(item_id)
	if bool(result.get("ok", false)):
		AudioService.play_sfx("sfx_purchase")
		settlement_label.text = "Used %s." % str(item.get("name", item_id))
	else:
		AudioService.play_sfx("sfx_menu_button")
		settlement_label.text = "Item unavailable."
	_refresh()

func _on_settings_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	SceneRouter.go_to_settings("game")

func _on_expand_toggled(enabled: bool) -> void:
	if enabled and not _allows_prep_actions():
		expand_button.button_pressed = false
		return
	expand_mode = enabled
	if enabled:
		demolish_mode = false
		demolish_button.button_pressed = false
		GameState.select_tool("EXPAND")
	else:
		GameState.select_tool("")
	board.expand_mode = enabled
	board.demolish_mode = false
	board.queue_redraw()

func _on_demolish_toggled(enabled: bool) -> void:
	if enabled and not _allows_prep_actions():
		demolish_button.button_pressed = false
		return
	demolish_mode = enabled
	if enabled:
		expand_mode = false
		expand_button.button_pressed = false
		GameState.select_tool("DEMOLISH")
	else:
		GameState.select_tool("")
	board.expand_mode = false
	board.demolish_mode = enabled
	board.queue_redraw()

func _on_expansion_changed(info: Dictionary) -> void:
	_refresh()
	board.queue_redraw()
	if bool(info.get("expanded", false)):
		if board.has_method("spawn_spark_effect"):
			board.spawn_spark_effect(int(info.get("cell_idx", -1)))
		settlement_label.text = "已扩建地块 %d，花费 %dG。" % [
			int(info.get("cell_idx", -1)),
			int(info.get("cost", 0)),
		]
	else:
		settlement_label.text = "扩建需要 %dG。" % int(info.get("cost", 0))

func _on_demolition_changed(info: Dictionary) -> void:
	_refresh()
	board.queue_redraw()
	if bool(info.get("demolished", false)):
		if board.has_method("spawn_demolition_effect"):
			board.spawn_demolition_effect(int(info.get("origin_idx", info.get("cell_idx", -1))))
		var refund: int = int(info.get("refund", 0))
		if refund > 0:
			settlement_label.text = "已拆除 %s（地块 %d），返还 %dG。" % [
				str(info.get("building_id", "")),
				int(info.get("origin_idx", info.get("cell_idx", -1))),
				refund,
			]
		else:
			settlement_label.text = "已拆除 %s（地块 %d），花费 %dG。" % [
				str(info.get("building_id", "")),
				int(info.get("origin_idx", info.get("cell_idx", -1))),
				int(info.get("cost", 0)),
			]
	else:
		var reason: String = str(info.get("reason", "invalid_target"))
		if reason == "no_demolish":
			settlement_label.text = "这个建筑不能拆除。"
		elif reason == "not_enough_gold":
			settlement_label.text = "拆除需要 %dG。" % int(info.get("cost", 0))
		else:
			settlement_label.text = "请选择已有建筑的地块。"

func _on_settlement_ready(settlement: Dictionary) -> void:
	_refresh()
	if settlement.is_empty():
		settlement_label.text = ""
		return
	var audio_key := "%s:%s:%s" % [
		str(settlement.get("day", GameState.run_state.get("day", 1))),
		str(settlement.get("success", false)),
		str(settlement.get("final_gold", GameState.run_state.get("gold", 0))),
	]
	if audio_key != last_settlement_audio_key:
		last_settlement_audio_key = audio_key
		if bool(settlement.get("success", false)):
			if not AudioService.play_stinger("bgm_mx_day_clear_stinger"):
				AudioService.play_sfx("sfx_day_clear")
			if board.has_method("spawn_firework_effect"):
				board.spawn_firework_effect()
		else:
			AudioService.stop_music()
			AudioService.play_sfx("sfx_checkout_coin")
	var service: Dictionary = GameState.run_state.get("service", {})
	var bonus_income: int = _service_bonus_total(service)
	var bonus_text: String = " | Bonus +%d" % bonus_income if bonus_income > 0 else ""
	var surplus: int = int(settlement.get("surplus", int(settlement.get("final_gold", 0)) - int(settlement.get("target", 0))))
	var reward_text: String = _reward_parts_text(settlement)
	settlement_label.text = "结算：%s | 收入 +%d%s | 游客 %d | 最终 %d/%d | 余量 %+d | 繁荣 %s = +%d" % [
		"成功" if bool(settlement.get("success", false)) else "失败",
		int(settlement.get("income", 0)),
		bonus_text,
		int(settlement.get("visitors_served", 0)),
		int(settlement.get("final_gold", 0)),
		int(settlement.get("target", 0)),
		surplus,
		reward_text,
		int(settlement.get("meta_reward", 0)),
	]

func _on_service_progress(progress: Dictionary) -> void:
	service_progress.value = float(progress.get("progress", 0.0)) * 100.0
	_refresh()

func _service_bonus_total(service: Dictionary) -> int:
	var total: int = 0
	for event: Dictionary in service.get("events", []):
		total += int(event.get("bonus_income", 0)) * int(event.get("visits", 0))
	return total

func _reward_parts_text(settlement: Dictionary) -> String:
	var labels := PackedStringArray()
	for part: Dictionary in settlement.get("reward_parts", []):
		labels.append("%s +%d" % [str(part.get("label", part.get("id", "Reward"))), int(part.get("value", 0))])
	if labels.is_empty():
		labels.append("Base +%d" % int(settlement.get("meta_reward_base", settlement.get("meta_reward", 0))))
		if int(settlement.get("meta_reward_bonus", 0)) > 0:
			labels.append("Relic +%d" % int(settlement.get("meta_reward_bonus", 0)))
	return " + ".join(labels)

func _remaining_time_text(run: Dictionary) -> String:
	var phase: String = str(run.get("phase", "PREP"))
	if phase != "SIM":
		return "阶段 %s" % phase
	var service: Dictionary = run.get("service", {})
	var duration: float = max(0.01, float(service.get("duration", 0.0)))
	var elapsed: float = clampf(float(service.get("elapsed", 0.0)), 0.0, duration)
	var remaining: float = max(0.0, duration - elapsed)
	return "剩余 %.1f秒" % remaining

func _hero_skill_feedback(result: Dictionary) -> String:
	var hero_id: String = str(result.get("hero_id", ""))
	if hero_id == "MAYOR":
		return "紧急拨款：+%dG。" % int(result.get("gold_gained", 0))
	if hero_id == "PROMOTER":
		return "促销热潮：%d 次消费带来 +%dG。" % [
			int(result.get("visitors_served", 0)),
			int(result.get("income", 0)),
		]
	if hero_id == "ARCHITECT":
		return "已翻新 %d 个建筑。" % result.get("buffed_cells", []).size()
	if hero_id == "INVESTOR":
		return "已强化 %d 张闲置蓝图。" % result.get("boosted_blueprints", []).size()
	return "技能已使用。"

func _apply_static_icons() -> void:
	service_button.icon = _load_texture(ContentDB.ui_asset_path("reward-coins"))
	confirm_button.icon = _load_texture(ContentDB.ui_asset_path("star-badge"))
	expand_button.icon = _load_texture(ContentDB.ui_asset_path("tool-shovel"))
	demolish_button.icon = _load_texture(ContentDB.ui_asset_path("tool-hammer"))
	for button: Button in [service_button, confirm_button, expand_button, demolish_button]:
		button.expand_icon = false
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		button.add_theme_constant_override("icon_max_width", 24)
		button.add_theme_constant_override("h_separation", 6)

func _apply_static_text() -> void:
	service_button.text = "开始营业"
	confirm_button.text = "确认结算"
	expand_button.text = "扩建"
	demolish_button.text = "拆除 -5G"
	settings_button.text = "设置"
	back_button.text = "主菜单"

func _apply_text_overrides() -> void:
	topbar.add_theme_color_override("font_color", Color(0.12, 0.25, 0.3, 1.0))
	topbar.add_theme_font_size_override("font_size", 18)
	settlement_label.add_theme_color_override("font_color", Color(0.14, 0.28, 0.23, 1.0))
	settlement_label.add_theme_font_size_override("font_size", 14)
	for button: Button in [
		back_button,
		service_button,
		confirm_button,
		expand_button,
		demolish_button,
		settings_button,
		hero_skill_button,
	]:
		button.add_theme_color_override("font_color", Color(0.13, 0.25, 0.22, 1.0))
		button.add_theme_color_override("font_hover_color", Color(0.08, 0.19, 0.19, 1.0))
		button.add_theme_color_override("font_pressed_color", Color(0.08, 0.17, 0.16, 1.0))
		button.add_theme_color_override("font_disabled_color", Color(0.22, 0.3, 0.28, 0.76))
		button.add_theme_font_size_override("font_size", 15)
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _ensure_play_session() -> void:
	if ContentDB.buildings_by_id.is_empty():
		ContentDB.load_all()
	if GameState.profile.is_empty():
		SaveService.load_save()
	if GameState.run_state.is_empty():
		GameState.start_run("MAYOR")

func _maybe_start_tutorial() -> void:
	var tutorial_state: Dictionary = GameState.profile.get("tutorial", {})
	if OS.is_debug_build() and bool(tutorial_state.get("skip_in_debug", false)):
		return
	if bool(GameState.profile.get("tutorial", {}).get("first_run_completed", false)):
		return
	if tutorial_overlay and tutorial_overlay.has_method("start"):
		tutorial_overlay.start([
			"starting_inventory",
			"place_building",
			"start_service",
			"settlement",
			"meta_progression",
		])

func _allows_prep_actions() -> bool:
	var phase: String = str(GameState.run_state.get("phase", "PREP"))
	return phase == "PREP"

func _bind_button_audio(button: BaseButton, click_sfx: bool = true) -> void:
	if button == null:
		return
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			AudioService.play_sfx("sfx_menu_button")
	)
	if click_sfx:
		button.pressed.connect(func() -> void:
			AudioService.play_sfx("sfx__ui")
		)

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
