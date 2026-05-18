class_name ThemeFactory
extends RefCounted

const SKY_100 := Color(0.917647, 0.960784, 0.980392, 1.0)
const SKY_200 := Color(0.862745, 0.92549, 0.952941, 1.0)
const CREAM_50 := Color(1.0, 0.992157, 0.968627, 1.0)
const CREAM_100 := Color(0.968627, 0.94902, 0.909804, 1.0)
const STONE_200 := Color(0.866667, 0.831373, 0.772549, 1.0)
const STONE_300 := Color(0.811765, 0.776471, 0.721569, 1.0)
const TEXT := Color(0.309804, 0.290196, 0.270588, 1.0)
const TEXT_SOFT := Color(0.431373, 0.4, 0.368627, 1.0)
const BLUE := Color(0.247059, 0.509804, 0.678431, 1.0)
const GOLD := Color(0.968627, 0.717647, 0.2, 1.0)
const GREEN := Color(0.435294, 0.631373, 0.376471, 1.0)

static func create_theme() -> Theme:
	var theme := Theme.new()
	var ui_font := load("res://assets/fonts/noto-sans-sc-vf.ttf") as FontFile
	if ui_font != null:
		theme.default_font = ui_font
	theme.set_font_size("font_size", "MenuButton", 20)
	theme.set_color("font_color", "MenuButton", TEXT)
	theme.set_color("font_hover_color", BLUE)
	theme.set_color("font_pressed_color", Color(0.2, 0.38, 0.5, 1.0))
	theme.set_color("font_outline_color", Color(1.0, 0.96, 0.74, 0.72))
	theme.set_constant("outline_size", "MenuButton", 2)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = CREAM_50
	panel_style.border_color = STONE_200
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 10
	panel_style.content_margin_right = 10
	panel_style.content_margin_top = 8
	panel_style.content_margin_bottom = 8
	theme.set_stylebox("panel", "PanelContainer", panel_style)
	theme.set_stylebox("panel", "Panel", panel_style)

	var button_normal := _button_style(CREAM_50, STONE_300)
	var button_hover := _button_style(Color(0.960784, 0.984314, 1.0, 1.0), Color(0.431373, 0.662745, 0.823529, 0.68))
	var button_pressed := _button_style(SKY_200, Color(0.431373, 0.662745, 0.823529, 0.78))
	var button_disabled := _button_style(Color(0.89, 0.88, 0.83, 0.9), Color(0.62, 0.58, 0.52, 0.42))
	var warning_normal := _button_style(Color(1.0, 0.941176, 0.909804, 1.0), Color(0.827451, 0.356863, 0.290196, 0.54))
	var warning_hover := _button_style(Color(1.0, 0.9, 0.84, 1.0), Color(0.827451, 0.356863, 0.290196, 0.72))
	var warning_pressed := _button_style(Color(1.0, 0.82, 0.76, 1.0), Color(0.65, 0.24, 0.18, 0.8))
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("hover", "Button", button_hover)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("disabled", "Button", button_disabled)
	theme.set_stylebox("normal", "WarningButton", warning_normal)
	theme.set_stylebox("hover", "WarningButton", warning_hover)
	theme.set_stylebox("pressed", "WarningButton", warning_pressed)
	theme.set_stylebox("disabled", "WarningButton", button_disabled)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", BLUE)
	theme.set_color("font_pressed_color", "Button", Color(0.2, 0.38, 0.5, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.43, 0.4, 0.37, 0.72))
	theme.set_color("font_color", "WarningButton", TEXT)
	theme.set_color("font_disabled_color", "WarningButton", Color(0.43, 0.4, 0.37, 0.72))

	var tooltip_style := _button_style(CREAM_50, STONE_200)
	theme.set_stylebox("panel", "TooltipPanel", tooltip_style)
	theme.set_color("font_color", "TooltipLabel", TEXT)
	theme.set_color("font_color", "Label", TEXT)
	theme.set_font_size("font_size", "Label", 16)
	theme.set_font_size("font_size", "Button", 16)
	return theme

static func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(7)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style
