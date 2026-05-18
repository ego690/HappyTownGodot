extends Control

const MetaProgressLib := preload("res://scripts/rules/MetaProgress.gd")

@onready var currency_label: Label = $Margin/Stack/Header/Currency
@onready var title_label: Label = $Margin/Stack/Header/Title
@onready var back_button: Button = $Margin/Stack/Header/BackButton
@onready var buildings_button: Button = $Margin/Stack/Tabs/BuildingsButton
@onready var relics_button: Button = $Margin/Stack/Tabs/RelicsButton
@onready var entries_grid: GridContainer = $Margin/Stack/Body/ListPanel/ListMargin/Scroll/Entries
@onready var detail_art: TextureRect = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/DetailArt
@onready var detail_title: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/DetailTitle
@onready var detail_text: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/DetailText
@onready var feedback_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/Feedback
@onready var unlock_button: Button = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/UnlockButton

var active_type: String = "building"
var selected_id: String = ""


func _ready() -> void:
	AudioService.play_music("bgm_bgm_main_menu_loop")
	title_label.text = "局外解锁"
	back_button.text = "返回"
	buildings_button.text = "建筑"
	relics_button.text = "遗物"
	back_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_main_menu()
	)
	buildings_button.pressed.connect(func() -> void:
		_set_active_type("building")
	)
	relics_button.pressed.connect(func() -> void:
		_set_active_type("relic")
	)
	unlock_button.pressed.connect(_on_unlock_pressed)
	GameState.save_changed.connect(func(_save_data: Dictionary) -> void:
		_refresh()
	)
	_select_first_locked()
	_refresh()


func _set_active_type(next_type: String) -> void:
	active_type = next_type
	buildings_button.button_pressed = active_type == "building"
	relics_button.button_pressed = active_type == "relic"
	_select_first_locked()
	AudioService.play_sfx("sfx_menu_button")
	_refresh()


func _select_first_locked() -> void:
	selected_id = ""
	for id: String in _entry_ids():
		if not _is_unlocked(id):
			selected_id = id
			return
	var ids: Array[String] = _entry_ids()
	if not ids.is_empty():
		selected_id = ids[0]


func _refresh() -> void:
	currency_label.text = "繁荣 %d" % int(GameState.profile.get("meta_currency", 0))
	_rebuild_entries()
	_refresh_detail()


func _rebuild_entries() -> void:
	for child in entries_grid.get_children():
		child.queue_free()
	for id: String in _entry_ids():
		var item: Dictionary = _item_for_id(id)
		var button := Button.new()
		button.custom_minimum_size = Vector2(190, 108)
		var cost: int = _cost_for_id(id)
		var unlocked: bool = _is_unlocked(id)
		var art_path := _art_path_for_id(id, unlocked)
		button.icon = _load_texture(art_path)
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s\n%s" % [
			str(item.get("name", id)),
			"已解锁" if unlocked else "%d 星" % cost,
		]
		if id == selected_id:
			button.text = "> " + button.text
		button.tooltip_text = str(item.get("desc", ""))
		button.pressed.connect(func(next_id := id) -> void:
			selected_id = next_id
			AudioService.play_sfx("sfx_menu_button")
			_refresh()
		)
		entries_grid.add_child(button)


func _refresh_detail() -> void:
	var item: Dictionary = _item_for_id(selected_id)
	if item.is_empty():
		detail_title.text = "暂无解锁"
		detail_text.text = ""
		detail_art.texture = null
		unlock_button.disabled = true
		return
	var cost: int = _cost_for_id(selected_id)
	var unlocked: bool = _is_unlocked(selected_id)
	var can_afford: bool = int(GameState.profile.get("meta_currency", 0)) >= cost
	detail_art.texture = _load_texture(_art_path_for_id(selected_id, unlocked))
	detail_title.text = str(item.get("name", selected_id))
	if active_type == "building":
		detail_text.text = "建筑 | %s | 建造 %dG | 收入 %d\n%s" % [
			str(item.get("rarity", "COMMON")),
			int(item.get("cost", 0)),
			int(item.get("income", 0)),
			str(item.get("desc", "")),
		]
	else:
		detail_text.text = "遗物 | 商店 %dG\n%s" % [
			int(item.get("cost", 0)),
			str(item.get("desc", "")),
		]
	if unlocked:
		unlock_button.text = "已解锁"
		unlock_button.disabled = true
	elif can_afford:
		unlock_button.text = "解锁 %d" % cost
		unlock_button.disabled = false
	else:
		unlock_button.text = "需要 %d" % cost
		unlock_button.disabled = true


func _on_unlock_pressed() -> void:
	var result: Dictionary
	if active_type == "building":
		result = GameState.unlock_building(selected_id)
	else:
		result = GameState.unlock_relic(selected_id)
	if bool(result.get("ok", false)):
		AudioService.play_sfx("sfx_purchase")
		feedback_label.text = "已解锁 %s。" % str(_item_for_id(selected_id).get("name", selected_id))
	else:
		AudioService.play_sfx("sfx_menu_button")
		feedback_label.text = "暂时无法解锁：%s。" % str(result.get("reason", "unknown"))
	_refresh()


func _entry_ids() -> Array[String]:
	if active_type == "relic":
		return MetaProgressLib.all_unlockable_relic_ids()
	return MetaProgressLib.all_unlockable_building_ids()


func _item_for_id(id: String) -> Dictionary:
	if active_type == "relic":
		return ContentDB.relic(id)
	return ContentDB.building(id)


func _cost_for_id(id: String) -> int:
	if active_type == "relic":
		return GameState.relic_unlock_cost(id)
	return GameState.building_unlock_cost(id)


func _is_unlocked(id: String) -> bool:
	if active_type == "relic":
		return GameState.profile.get("unlocked_relic_ids", []).has(id)
	return GameState.profile.get("unlocked_building_ids", []).has(id)

func _art_path_for_id(id: String, unlocked: bool = true) -> String:
	if active_type == "relic":
		if not unlocked:
			var locked_relic := ContentDB.ui_asset_path("locked-relic-silhouette")
			if locked_relic != "":
				return locked_relic
		return ContentDB.relic_asset_path(id)
	if not unlocked:
		var locked_building := ContentDB.ui_asset_path("locked-building-silhouette")
		if locked_building != "":
			return locked_building
	return ContentDB.building_asset_path(id, "thumb")

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
