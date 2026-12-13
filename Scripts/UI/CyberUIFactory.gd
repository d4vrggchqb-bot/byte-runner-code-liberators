extends RefCounted
class_name CyberUIFactory

const CYAN := Color("48f4e5")
const MAGENTA := Color("fa3fbd")
const INK := Color("081522")
const MUTED := Color("a8c4d4")


static func make_label(text: String, size: int = 20, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


static func make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 54)
	button.focus_mode = Control.FOCUS_ALL
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _button_box(Color(0.025, 0.075, 0.12, 0.94), CYAN))
	button.add_theme_stylebox_override("hover", _button_box(CYAN, CYAN))
	button.add_theme_stylebox_override("pressed", _button_box(MAGENTA, MAGENTA))
	button.add_theme_stylebox_override("focus", _button_box(Color(0.025, 0.075, 0.12, 0.94), MAGENTA))
	button.mouse_entered.connect(func() -> void: AudioManager.play_sfx("ui_hover", button, 0.08))
	button.focus_entered.connect(func() -> void: AudioManager.play_sfx("ui_hover", button, 0.08))
	button.pressed.connect(func() -> void: AudioManager.play_sfx("ui_select"))
	return button


static func make_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.035, 0.075, 0.94)
	style.border_color = CYAN
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	panel.add_theme_stylebox_override("panel", style)
	return panel


static func _button_box(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(3)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style
