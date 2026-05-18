extends Node

const MAIN_MENU := "res://scenes/menu/MainMenu.tscn"
const HERO_SELECT := "res://scenes/hero_select/HeroSelect.tscn"
const GAME := "res://scenes/game/GameRoot.tscn"
const SHOP := "res://scenes/shop/ShopRoot.tscn"
const RESULT := "res://scenes/result/ResultRoot.tscn"
const META_UNLOCKS := "res://scenes/meta/MetaUnlocks.tscn"
const SETTINGS := "res://scenes/settings/SettingsRoot.tscn"
const WORLD_MAP := "res://scenes/world_map/WorldMap.tscn"

var route_context: Dictionary = {}
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect

func current_scene() -> Node:
	return get_tree().current_scene

func current_scene_name() -> String:
	var scene: Node = current_scene()
	return scene.name if scene else ""

func _change(path: String) -> void:
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("Failed to change scene to %s: %s" % [path, error])
		return
	call_deferred("_play_transition_fade")

func try_change(path: String) -> int:
	return get_tree().change_scene_to_file(path)

func _play_transition_fade() -> void:
	if get_tree() == null or get_tree().root == null:
		return
	if _fade_layer == null or not is_instance_valid(_fade_layer):
		_fade_layer = CanvasLayer.new()
		_fade_layer.layer = 100
		_fade_layer.name = "SceneFade"
		_fade_rect = ColorRect.new()
		_fade_rect.color = Color(0.71, 0.88, 0.96, 0.0)
		_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fade_layer.add_child(_fade_rect)
		get_tree().root.add_child(_fade_layer)
	if _fade_rect == null or not is_instance_valid(_fade_rect):
		return
	_fade_rect.visible = true
	_fade_rect.modulate.a = 0.45
	var tween: Tween = create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.finished.connect(func() -> void:
		if is_instance_valid(_fade_rect):
			_fade_rect.visible = false
	)

func go_to_main_menu() -> void:
	_change(MAIN_MENU)

func go_to_hero_select() -> void:
	_change(HERO_SELECT)

func go_to_game() -> void:
	_change(GAME)

func go_to_shop() -> void:
	_change(SHOP)

func go_to_settlement() -> void:
	_change(GAME)

func go_to_victory() -> void:
	_change(RESULT)

func go_to_game_over() -> void:
	_change(RESULT)

func go_to_meta_unlocks() -> void:
	_change(META_UNLOCKS)

func go_to_settings(return_scene: String = "main_menu") -> void:
	route_context = {"return_scene": return_scene}
	_change(SETTINGS)

func go_to_world_map() -> void:
	_change(GAME)

func go_to_result(_result: Dictionary) -> void:
	_change(RESULT)
