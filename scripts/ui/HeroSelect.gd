extends Control

@onready var hero_grid: GridContainer = $Margin/Stack/Body/HeroPanel/HeroMargin/HeroGrid
@onready var back_button: Button = $Margin/Stack/Header/BackButton
@onready var title_label: Label = $Margin/Stack/Header/Title
@onready var hero_art: TextureRect = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/HeroArt
@onready var hero_name_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/HeroName
@onready var quote_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/Quote
@onready var passive_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/Passive
@onready var active_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/Active
@onready var inventory_label: Label = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/Inventory
@onready var start_button: Button = $Margin/Stack/Body/DetailPanel/DetailMargin/DetailStack/StartButton

var selected_hero_id: String = ""


func _ready() -> void:
	title_label.text = "出身选择"
	back_button.text = "返回"
	start_button.text = "以此出身开始游戏"
	back_button.pressed.connect(func() -> void:
		AudioService.play_sfx("sfx_menu_button")
		SceneRouter.go_to_main_menu()
	)
	start_button.pressed.connect(_on_start_pressed)
	var heroes: Array = ContentDB.all_heroes()
	if not heroes.is_empty():
		selected_hero_id = str(heroes[0].get("id", "MAYOR"))
	_rebuild_hero_grid()
	_refresh_detail()


func _rebuild_hero_grid() -> void:
	for child in hero_grid.get_children():
		child.queue_free()
	for hero: Dictionary in ContentDB.all_heroes():
		var hero_id: String = str(hero.get("id", ""))
		var button := Button.new()
		button.custom_minimum_size = Vector2(292, 86)
		button.icon = _load_texture(ContentDB.hero_asset_path(hero_id, false))
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s%s\n%s\n每日 %d 次技能" % [
			"> " if hero_id == selected_hero_id else "",
			str(hero.get("name", hero_id)),
			str(hero.get("desc", "")),
			int(hero.get("maxUses", hero.get("max_uses", 1))),
		]
		button.tooltip_text = str(hero.get("passive", ""))
		button.pressed.connect(func(id := hero_id) -> void:
			selected_hero_id = id
			AudioService.play_sfx("sfx_menu_button")
			_rebuild_hero_grid()
			_refresh_detail()
		)
		hero_grid.add_child(button)


func _refresh_detail() -> void:
	var hero: Dictionary = ContentDB.hero(selected_hero_id)
	if hero.is_empty():
		start_button.disabled = true
		return
	start_button.disabled = false
	hero_art.texture = _load_texture(ContentDB.hero_asset_path(selected_hero_id, true))
	hero_name_label.text = str(hero.get("name", selected_hero_id))
	quote_label.text = str(hero.get("quote", ""))
	passive_label.text = "被动：%s" % str(hero.get("passive", ""))
	active_label.text = "主动：%s - %s（每日 %d 次）" % [
		str(hero.get("activeName", hero.get("active_name", ""))),
		str(hero.get("activeDesc", hero.get("active_desc", ""))),
		int(hero.get("maxUses", hero.get("max_uses", 1))),
	]
	inventory_label.text = "起始蓝图：\n%s" % _starting_inventory_summary(selected_hero_id)


func _starting_inventory_summary(hero_id: String) -> String:
	var inventory: Dictionary = ContentDB.hero_starting_blueprints(hero_id)
	var lines: Array[String] = []
	for building_id: Variant in inventory.keys():
		var count: int = int(inventory.get(building_id, 0))
		if count <= 0:
			continue
		var building: Dictionary = ContentDB.building(str(building_id))
		lines.append("%s x%d" % [str(building.get("name", building_id)), count])
	if lines.is_empty():
		return "没有起始蓝图。"
	return "\n".join(lines)


func _on_start_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	GameState.start_run(selected_hero_id)
	AudioService.play_music("bgm_bgm_planning_loop")
	SceneRouter.go_to_game()

func _load_texture(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path)
