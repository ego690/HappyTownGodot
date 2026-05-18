extends Control

const ART_ASPECT := 16.0 / 9.0
const TITLE_RECT := Rect2(0.07, -0.0035, 0.312, 0.219)
const BUTTON_X := 0.092
const BUTTON_TOP := 0.396
const BUTTON_W := 0.275
const BUTTON_ASPECT := 1464.0 / 388.0
const BUTTON_GAP := 0.012

const MENU_BUTTONS := [
	{
		"id": "start",
		"label": "开始经营",
		"asset": "res://assets/ui/menu-parts/main-menu-button-start-image2-v7.png",
		"action": "_on_start_pressed",
	},
	{
		"id": "unlock",
		"label": "小镇收藏",
		"asset": "res://assets/ui/menu-parts/main-menu-button-unlock-image2-v7.png",
		"action": "_on_meta_pressed",
	},
	{
		"id": "settings",
		"label": "设置",
		"asset": "res://assets/ui/menu-parts/main-menu-button-settings-image2-v7.png",
		"action": "_on_settings_pressed",
	},
	{
		"id": "exit",
		"label": "退出",
		"asset": "res://assets/ui/menu-parts/main-menu-button-exit-image2-v7.png",
		"action": "_on_exit_pressed",
	},
]

@onready var art_layer: Control = $MenuStage/ArtLayer
@onready var hotspot_layer: Control = $MenuStage/Hotspots
@onready var status: Label = $Status

var title_art: TextureRect
var button_art_by_id: Dictionary = {}
var hotspot_by_id: Dictionary = {}


func _ready() -> void:
	_build_menu_art()
	resized.connect(_layout_menu_art)
	_layout_menu_art()
	AudioService.play_music("bgm_bgm_main_menu_loop")
	var mayor := ContentDB.hero("MAYOR")
	var stall := ContentDB.building("DRAFT_STALL")
	var bbq := ContentDB.building("BBQ")
	var level := ContentDB.level_for_day(1, false)
	status.text = "已加载 %d 个建筑、%d 位角色、%d 个关卡。校验：%s / %s / %s / %s" % [
		ContentDB.building_count(),
		ContentDB.hero_count(),
		ContentDB.level_count(),
		mayor.get("id", "?"),
		stall.get("id", "?"),
		bbq.get("id", "?"),
		level.get("id", "?"),
	]


func _build_menu_art() -> void:
	title_art = _make_texture_rect("TitleBoard", "res://assets/ui/menu-parts/main-menu-title-board-image2-v7.png")
	title_art.rotation_degrees = -1.2
	art_layer.add_child(title_art)
	for item: Dictionary in MENU_BUTTONS:
		var id := str(item["id"])
		var art := _make_texture_rect("%sArt" % id.capitalize(), str(item["asset"]))
		art.rotation_degrees = -1.0
		art_layer.add_child(art)
		button_art_by_id[id] = art

		var hotspot := Button.new()
		hotspot.name = "%sHotspot" % id.capitalize()
		hotspot.text = ""
		hotspot.tooltip_text = str(item["label"])
		hotspot.focus_mode = Control.FOCUS_ALL
		hotspot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hotspot.flat = true
		hotspot.modulate.a = 0.0
		hotspot.rotation_degrees = -1.0
		hotspot.pressed.connect(Callable(self, str(item["action"])))
		hotspot.mouse_entered.connect(func(button_id := id) -> void:
			_set_button_hover(button_id, true)
		)
		hotspot.mouse_exited.connect(func(button_id := id) -> void:
			_set_button_hover(button_id, false)
		)
		hotspot.button_down.connect(func(button_id := id) -> void:
			_set_button_pressed(button_id, true)
		)
		hotspot.button_up.connect(func(button_id := id) -> void:
			_set_button_pressed(button_id, false)
		)
		hotspot_layer.add_child(hotspot)
		hotspot_by_id[id] = hotspot


func _layout_menu_art() -> void:
	var viewport_size := size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = get_viewport_rect().size
	var art_size := Vector2(
		min(viewport_size.x, viewport_size.y * ART_ASPECT),
		min(viewport_size.y, viewport_size.x / ART_ASPECT)
	)
	var art_origin := (viewport_size - art_size) * 0.5
	art_layer.position = art_origin
	art_layer.size = art_size
	hotspot_layer.position = art_origin
	hotspot_layer.size = art_size

	_place_control(title_art, Rect2(
		TITLE_RECT.position * art_size,
		TITLE_RECT.size * art_size
	))
	var button_h := BUTTON_W * art_size.x / BUTTON_ASPECT
	var gap := BUTTON_GAP * art_size.y
	for index: int in MENU_BUTTONS.size():
		var item: Dictionary = MENU_BUTTONS[index]
		var id := str(item["id"])
		var rect := Rect2(
			Vector2(BUTTON_X * art_size.x, (BUTTON_TOP * art_size.y) + float(index) * (button_h + gap)),
			Vector2(BUTTON_W * art_size.x, button_h)
		)
		_place_control(button_art_by_id[id], rect)
		_place_control(hotspot_by_id[id], rect)

	status.position = Vector2(art_origin.x + art_size.x * 0.078, art_origin.y + art_size.y * 0.86)
	status.size = Vector2(art_size.x * 0.34, art_size.y * 0.08)


func _place_control(control: Control, rect: Rect2) -> void:
	control.position = rect.position
	control.size = rect.size
	control.pivot_offset = rect.size * 0.5


func _set_button_hover(id: String, enabled: bool) -> void:
	AudioService.play_sfx("sfx_menu_button")
	var art: TextureRect = button_art_by_id.get(id)
	if art == null:
		return
	art.scale = Vector2(1.035, 1.035) if enabled else Vector2.ONE
	art.modulate = Color(1.08, 1.08, 1.08, 1.0) if enabled else Color.WHITE


func _set_button_pressed(id: String, enabled: bool) -> void:
	var art: TextureRect = button_art_by_id.get(id)
	if art == null:
		return
	art.scale = Vector2(0.985, 0.985) if enabled else Vector2.ONE


func _make_texture_rect(node_name: String, path: String) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = _load_png_texture(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _load_png_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path)
	var image := Image.new()
	if image.load(path) != OK:
		return null
	return ImageTexture.create_from_image(image)


func _on_start_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	SceneRouter.go_to_hero_select()


func _on_meta_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	SceneRouter.go_to_meta_unlocks()


func _on_settings_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	SceneRouter.go_to_settings("main_menu")


func _on_exit_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	get_tree().quit()
