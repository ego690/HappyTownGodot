extends SceneTree

const PATHS := [
	"res://scenes/menu/MainMenu.tscn",
	"res://scripts/ui/MainMenu.gd",
	"res://assets/ui/background-main-menu.png",
	"res://assets/ui/menu-parts/main-menu-button-start-image2-v7.png",
	"res://assets/ui/menu-parts/main-menu-button-unlock-image2-v7.png",
	"res://assets/ui/menu-parts/main-menu-button-settings-image2-v7.png",
	"res://assets/ui/menu-parts/main-menu-button-exit-image2-v7.png",
]

func _initialize() -> void:
	var lines: Array[String] = []
	for path: String in PATHS:
		lines.append("%s exists=%s type=%s" % [path, ResourceLoader.exists(path), ResourceLoader.get_resource_type(path)])
		var resource := ResourceLoader.load(path)
		lines.append("%s loaded=%s" % [path, resource != null])
	var packed := ResourceLoader.load("res://scenes/menu/MainMenu.tscn")
	if packed is PackedScene:
		var scene := packed.instantiate()
		lines.append("instantiate=%s name=%s" % [scene != null, scene.name if scene != null else ""])
		if scene != null:
			scene.free()
	var file := FileAccess.open("res://main_menu_diagnose.txt", FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(lines))
	quit()
