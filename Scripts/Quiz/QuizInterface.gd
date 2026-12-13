extends CanvasLayer

@onready var title_label: Label = $Backdrop/Panel/Margin/Content/Title
@onready var topic_label: Label = $Backdrop/Panel/Margin/Content/Topic
@onready var question_label: Label = $Backdrop/Panel/Margin/Content/Question
@onready var panel: PanelContainer = $Backdrop/Panel
@onready var margin_container: MarginContainer = $Backdrop/Panel/Margin
@onready var content: VBoxContainer = $Backdrop/Panel/Margin/Content
@onready var options_box: VBoxContainer = $Backdrop/Panel/Margin/Content/Options
@onready var feedback_label: Label = $Backdrop/Panel/Margin/Content/Feedback
@onready var explanation_label: Label = $Backdrop/Panel/Margin/Content/Explanation
@onready var continue_button: Button = $Backdrop/Panel/Margin/Content/Continue

var manager: Node
var question: Dictionary
var option_buttons: Array[Button] = []
var answered := false
var selected_index := -1
var _base_option_styles: Array[StyleBox] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	continue_button.pressed.connect(_on_continue_pressed)
	continue_button.disabled = true
	for index in range(options_box.get_child_count()):
		var button := options_box.get_child(index) as Button
		option_buttons.append(button)
		_base_option_styles.append(button.get_theme_stylebox("normal"))
		button.pressed.connect(_on_option_pressed.bind(index))
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()


func configure(question_data: Dictionary, quiz_manager: Node) -> void:
	question = question_data
	manager = quiz_manager
	answered = false
	selected_index = -1
	title_label.text = "KNOWLEDGE CHECK  //  SECTOR %d" % (int(manager.get("sector_number")) + 1)
	topic_label.text = String(question["topic"]).to_upper() + "   ·   " + ["BASIC", "INTERMEDIATE", "ADVANCED"][int(question["difficulty"])]
	question_label.text = String(question["question"])
	for index in range(4):
		var button := option_buttons[index]
		button.text = "%s   %s" % [["A", "B", "C", "D"][index], String(question["options"][index])]
		button.disabled = false
		button.add_theme_stylebox_override("normal", _base_option_styles[index])
	feedback_label.text = "Choose the best answer."
	feedback_label.add_theme_color_override("font_color", Color(0.94, 0.96, 1, 1))
	explanation_label.text = ""
	continue_button.text = "CONTINUE"
	continue_button.disabled = true
	_apply_responsive_layout()
	option_buttons[0].grab_focus()


func show_result(is_correct: bool, correct_answer: String, explanation: String, reward: String) -> void:
	answered = true
	var correct_index := int(question.get("correct_index", -1))
	for index in range(option_buttons.size()):
		var button := option_buttons[index]
		button.disabled = true
		var result_style: StyleBoxFlat
		if index == correct_index:
			result_style = _make_state_style(Color(0.035, 0.24, 0.16, 1), Color(0.25, 1.0, 0.68, 1))
		elif index == selected_index:
			result_style = _make_state_style(Color(0.3, 0.055, 0.11, 1), Color(1.0, 0.32, 0.42, 1))
		else:
			result_style = _make_state_style(Color(0.035, 0.065, 0.095, 1), Color(0.18, 0.34, 0.4, 1))
		button.add_theme_stylebox_override("normal", result_style)
		button.add_theme_stylebox_override("disabled", result_style)
		button.add_theme_color_override("font_disabled_color", Color(0.94, 0.97, 1, 1))
	if is_correct:
		feedback_label.text = "CORRECT  //  REWARD: %s" % reward
		feedback_label.add_theme_color_override("font_color", Color(0.25, 1.0, 0.68))
	else:
		feedback_label.text = "NOT QUITE  //  CORRECT ANSWER: %s" % correct_answer
		feedback_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.48))
	explanation_label.text = explanation
	continue_button.disabled = false
	continue_button.grab_focus()
	_apply_responsive_layout()


func _on_option_pressed(index: int) -> void:
	if answered or manager == null or index < 0 or index >= option_buttons.size():
		return
	selected_index = index
	AudioManager.play_sfx("quiz_select")
	option_buttons[index].add_theme_stylebox_override("normal", _make_state_style(Color(0.24, 0.08, 0.28, 1), Color(1, 0.28, 0.77, 1)))
	manager.call("submit_answer", index)


func _on_continue_pressed() -> void:
	if answered and manager != null:
		manager.call("continue_after_question")


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not answered and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		_on_option_pressed(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif answered and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE):
		_on_continue_pressed()
		get_viewport().set_input_as_handled()


func _apply_responsive_layout(requested_size: Vector2 = Vector2.ZERO) -> void:
	var physical_size := requested_size
	if physical_size.x <= 0.0 or physical_size.y <= 0.0:
		physical_size = Vector2(get_window().size)
	if physical_size.x <= 0.0 or physical_size.y <= 0.0:
		physical_size = Vector2(1280, 720)
	var logical_size := get_viewport().get_visible_rect().size
	var ui_scale := logical_size.x / maxf(float(get_window().size.x), 1.0)
	var compact := physical_size.y < 620.0 or physical_size.x < 520.0
	var panel_x_pixels := 10.0 if physical_size.x < 520.0 else clampf(physical_size.x * 0.05, 24.0, 72.0)
	var panel_y_pixels := 8.0 if physical_size.y < 560.0 else clampf(physical_size.y * 0.05, 16.0, 36.0)
	var panel_x := panel_x_pixels * ui_scale
	var panel_y := panel_y_pixels * ui_scale
	panel.offset_left = panel_x
	panel.offset_right = -panel_x
	panel.offset_top = panel_y
	panel.offset_bottom = -panel_y
	var horizontal_padding := roundi((14 if compact else 24) * ui_scale)
	var vertical_padding := roundi((10 if compact else 16) * ui_scale)
	margin_container.add_theme_constant_override("margin_left", horizontal_padding)
	margin_container.add_theme_constant_override("margin_right", horizontal_padding)
	margin_container.add_theme_constant_override("margin_top", vertical_padding)
	margin_container.add_theme_constant_override("margin_bottom", vertical_padding)
	content.add_theme_constant_override("separation", roundi((5 if compact else 8) * ui_scale))
	title_label.add_theme_font_size_override("font_size", roundi((18 if compact else 20) * ui_scale))
	topic_label.add_theme_font_size_override("font_size", roundi((13 if compact else 15) * ui_scale))
	question_label.custom_minimum_size.y = roundi((58 if compact else 76) * ui_scale)
	question_label.add_theme_font_size_override("font_size", roundi((18 if compact else 20) * ui_scale))
	options_box.add_theme_constant_override("separation", roundi((6 if compact else 8) * ui_scale))
	for index in range(option_buttons.size()):
		var button := option_buttons[index]
		button.custom_minimum_size.y = roundi((54 if compact else 64) * ui_scale)
		button.add_theme_font_size_override("font_size", roundi((18 if compact else 21) * ui_scale))
		button.clip_text = false
		var base_style := _base_option_styles[index] as StyleBoxFlat
		base_style.content_margin_left = (10.0 if compact else 16.0) * ui_scale
		base_style.content_margin_right = (10.0 if compact else 16.0) * ui_scale
		if not answered:
			button.add_theme_stylebox_override("normal", base_style)
	feedback_label.add_theme_font_size_override("font_size", roundi((16 if compact else 18) * ui_scale))
	explanation_label.custom_minimum_size.y = roundi((30 if compact else 42) * ui_scale)
	explanation_label.add_theme_font_size_override("font_size", roundi((13 if compact else 15) * ui_scale))
	continue_button.custom_minimum_size = Vector2(roundi((200 if compact else 220) * ui_scale), roundi((44 if compact else 48) * ui_scale))
	continue_button.add_theme_font_size_override("font_size", roundi((16 if compact else 18) * ui_scale))


func _make_state_style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(4)
	var ui_scale := get_viewport().get_visible_rect().size.x / maxf(float(get_window().size.x), 1.0)
	style.content_margin_left = (10 if get_window().size.x < 520 else 16) * ui_scale
	style.content_margin_right = style.content_margin_left
	style.content_margin_top = 7 * ui_scale
	style.content_margin_bottom = 7 * ui_scale
	return style
