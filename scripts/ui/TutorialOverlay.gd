extends CanvasLayer

signal dismissed

@onready var shade: ColorRect = $Shade
@onready var panel: PanelContainer = $Panel
@onready var title_label: Label = $Panel/Margin/Stack/Title
@onready var copy_label: Label = $Panel/Margin/Stack/Copy
@onready var next_button: Button = $Panel/Margin/Stack/Actions/NextButton
@onready var skip_button: Button = $Panel/Margin/Stack/Actions/SkipButton

var steps: Array = []
var step_index: int = 0
var block_input: bool = true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_apply_web_tutorial_style()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	skip_button.text = "跳过"
	next_button.text = "下一步"
	next_button.pressed.connect(_on_next_pressed)
	skip_button.pressed.connect(_finish)

func start(step_ids: Array = []) -> void:
	var tutorial: Dictionary = ContentDB.tutorial
	steps = tutorial.get("steps", [])
	if not step_ids.is_empty():
		steps = steps.filter(func(step: Dictionary) -> bool:
			return step_ids.has(str(step.get("id", "")))
		)
	step_index = 0
	if steps.is_empty():
		_finish()
		return
	visible = true
	_show_step()

func _show_step() -> void:
	var step: Dictionary = steps[step_index]
	title_label.text = "指引 %d / %d" % [step_index + 1, steps.size()]
	copy_label.text = str(step.get("copy", ""))
	next_button.text = "完成" if step_index >= steps.size() - 1 else "下一步"
	GameState.update_tutorial_state({"current_step_id": str(step.get("id", ""))})

func _apply_web_tutorial_style() -> void:
	shade.color = Color(0.12, 0.11, 0.09, 0.62)
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(1.0, 0.992157, 0.968627, 0.99)
	card_style.border_color = Color(0.866667, 0.831373, 0.772549, 0.92)
	card_style.set_border_width_all(2)
	card_style.set_corner_radius_all(8)
	card_style.content_margin_left = 18
	card_style.content_margin_right = 18
	card_style.content_margin_top = 16
	card_style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", card_style)
	title_label.add_theme_color_override("font_color", Color(0.247059, 0.509804, 0.678431, 1.0))
	title_label.add_theme_font_size_override("font_size", 20)
	copy_label.add_theme_color_override("font_color", Color(0.309804, 0.290196, 0.270588, 1.0))
	copy_label.add_theme_font_size_override("font_size", 16)
	_apply_secondary_button_style(skip_button)
	_apply_primary_button_style(next_button)

func _apply_primary_button_style(button: Button) -> void:
	var normal := _button_style(Color(1.0, 0.843137, 0.427451, 1.0), Color(0.784314, 0.517647, 0.12549, 1.0))
	var hover := _button_style(Color(1.0, 0.882353, 0.501961, 1.0), Color(0.784314, 0.517647, 0.12549, 1.0))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.968627, 0.717647, 0.2, 1.0), Color(0.62, 0.38, 0.08, 1.0)))
	button.add_theme_color_override("font_color", Color(0.423529, 0.254902, 0.086275, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.423529, 0.254902, 0.086275, 1.0))

func _apply_secondary_button_style(button: Button) -> void:
	var normal := _button_style(Color(0.960784, 0.984314, 1.0, 0.94), Color(0.431373, 0.662745, 0.823529, 0.46))
	var hover := _button_style(Color(0.917647, 0.960784, 0.980392, 1.0), Color(0.431373, 0.662745, 0.823529, 0.68))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", _button_style(Color(0.862745, 0.92549, 0.952941, 1.0), Color(0.431373, 0.662745, 0.823529, 0.76)))
	button.add_theme_color_override("font_color", Color(0.196078, 0.435294, 0.619608, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.196078, 0.435294, 0.619608, 1.0))

func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _on_next_pressed() -> void:
	AudioService.play_sfx("sfx_menu_button")
	if step_index >= steps.size() - 1:
		_finish()
		return
	step_index += 1
	_show_step()

func _finish() -> void:
	AudioService.play_sfx("sfx_menu_button")
	visible = false
	GameState.update_tutorial_state({
		"first_run_completed": true,
		"current_step_id": "",
	})
	dismissed.emit()
