extends Node

const LEVEL_SCENE: PackedScene = preload("res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn")
const QUESTION_BANK: Script = preload("res://Scripts/Quiz/QuizQuestionBank.gd")

var checks := 0
var failures := PackedStringArray()
var level: Node
var manager: Node
var quiz_ui: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	get_window().size = Vector2i(1280, 720)
	RunProgress.reset_run()
	var loaded_questions: Array[Dictionary] = QUESTION_BANK.load_questions()
	var short_question := _find_question(loaded_questions, "op_easy_01")
	var long_question := _find_question(loaded_questions, "loop_hard_01")
	var touch_question := _find_question(loaded_questions, "pf_easy_01")
	_check(not short_question.is_empty() and not long_question.is_empty() and not touch_question.is_empty(), "Short-answer and long-answer programming questions load from the existing bank")
	level = LEVEL_SCENE.instantiate()
	add_child(level)
	for _frame in range(5):
		await get_tree().process_frame
	manager = level.get_node_or_null("QuizManager")
	var player := level.get_node("Actors/Byte") as Node2D
	var first_trigger := level.get_node("Environment/QuizEncounters/QuizEncounter_01")
	_check(manager != null and player != null, "Live Sector 0 scene connects its existing quiz manager and Byte")
	if manager == null:
		_finish()
		return
	first_trigger.call("_on_body_entered", player)
	quiz_ui = manager.get("current_ui")
	_check(quiz_ui != null and get_tree().paused, "Actual gameplay encounter opens the quiz interface and pauses the scene tree")
	if quiz_ui == null:
		_finish()
		return
	manager.set("current_question", short_question)
	quiz_ui.call("configure", short_question, manager)
	await _frames(3)
	_check(_check_answer_layout(quiz_ui, Vector2i(1280, 720), 64, 21), "All four 1280×720 answer buttons are full width, ordered, visible, and readable")
	_check(_capture("res://Screenshots/QuizInterface_1280x720_short.png"), "Short-answer gameplay quiz screenshot captured at 1280×720")
	var buttons: Array = quiz_ui.get("option_buttons")
	await _click_button(buttons[0] as Button)
	_check(bool(manager.get("current_answer_correct")) and String(quiz_ui.get_node("Backdrop/Panel/Margin/Content/Feedback").text).begins_with("CORRECT"), "Mouse selection shows the existing correct-answer feedback")
	_check((buttons[0] as Button).get_theme_stylebox("disabled").get("bg_color") == Color(0.035, 0.24, 0.16, 1), "Correct choice remains visibly green after its button is disabled")
	_check(_capture("res://Screenshots/QuizInterface_correct_feedback.png"), "Correct-answer feedback screenshot captured")
	var coins_before_continue := int(RunProgress.data_coins)
	(quiz_ui.get_node("Backdrop/Panel/Margin/Content/Continue") as Button).pressed.emit()
	await get_tree().process_frame
	_check(not get_tree().paused and int(RunProgress.data_coins) == coins_before_continue + 2 and int(RunProgress.data_coins) == 2, "Continue resumes gameplay and awards the coin reward exactly once")
	manager.call("continue_after_question")
	_check(int(RunProgress.data_coins) == 2, "A duplicate Continue call cannot award the reward again")

	var second_trigger := level.get_node("Environment/QuizEncounters/QuizEncounter_02")
	second_trigger.call("_on_body_entered", player)
	quiz_ui = manager.get("current_ui")
	manager.set("current_question", long_question)
	quiz_ui.call("configure", long_question, manager)
	await _frames(3)
	_check(_check_answer_layout(quiz_ui, Vector2i(1280, 720), 64, 21), "Long-answer question keeps all four answer buttons visible at 1280×720")
	_check(_capture("res://Screenshots/QuizInterface_1280x720_long.png"), "Long-answer gameplay quiz screenshot captured at 1280×720")
	var compact_window := Vector2i(960, 540)
	get_window().size = compact_window
	await _frames(3)
	quiz_ui.call("_apply_responsive_layout", Vector2(compact_window))
	await _frames(2)
	_check(_check_answer_layout(quiz_ui, compact_window, 54, 18), "All four long answers remain visible and readable at 960×540")
	_check(_capture("res://Screenshots/QuizInterface_960x540_long.png"), "Compact quiz screenshot captured at 960×540")
	var number_key := InputEventKey.new()
	number_key.keycode = KEY_2
	number_key.pressed = true
	get_viewport().push_input(number_key)
	await get_tree().process_frame
	_check(not bool(manager.get("current_answer_correct")) and String(quiz_ui.get_node("Backdrop/Panel/Margin/Content/Feedback").text).begins_with("NOT QUITE"), "Number-key selection shows incorrect-answer feedback and the explanation")
	_check((quiz_ui.get("option_buttons") as Array)[1].get_theme_stylebox("disabled").get("bg_color") == Color(0.3, 0.055, 0.11, 1), "Incorrect selected choice remains visibly red after submission")
	_check(_capture("res://Screenshots/QuizInterface_incorrect_feedback.png"), "Incorrect-answer feedback screenshot captured")
	var continue_button := quiz_ui.get_node("Backdrop/Panel/Margin/Content/Continue") as Button
	_check(not String(quiz_ui.get_node("Backdrop/Panel/Margin/Content/Explanation").text).is_empty() and not continue_button.disabled, "Incorrect feedback keeps the explanation and Continue button available")
	get_window().size = Vector2i(393, 700)
	await _frames(3)
	quiz_ui.call("_apply_responsive_layout", Vector2(393, 700))
	await _frames(2)
	_check(_check_answer_layout(quiz_ui, Vector2i(393, 700), 54, 18), "Portrait Android layout keeps all four wrapped answers and controls inside the panel")
	_check(_capture("res://Screenshots/QuizInterface_393x700_portrait.png"), "Portrait quiz screenshot captured at 393×700")
	continue_button = quiz_ui.get_node("Backdrop/Panel/Margin/Content/Continue") as Button
	continue_button.pressed.emit()
	await get_tree().process_frame
	_check(not get_tree().paused and int(RunProgress.data_coins) == 2, "Continue after an incorrect answer resumes play without a reward")

	_finish()


func _check_answer_layout(ui: Node, expected_window: Vector2i, minimum_height: float, font_size: int) -> bool:
	var panel := ui.get_node("Backdrop/Panel") as Control
	var question_label := ui.get_node("Backdrop/Panel/Margin/Content/Question") as Control
	var options := ui.get("option_buttons") as Array
	if options.size() != 4 or get_window().size != expected_window:
		return false
	var panel_rect := panel.get_global_rect()
	var question_rect := question_label.get_global_rect()
	var previous_bottom := question_rect.end.y
	for entry in options:
		var button := entry as Button
		var rect := button.get_global_rect()
		if not button.is_visible_in_tree() or rect.size.x < panel_rect.size.x * 0.8 or rect.size.y < minimum_height:
			return false
		if rect.position.y < previous_bottom - 1.0 or rect.end.y > panel_rect.end.y - 2.0:
			return false
		if button.get_theme_font_size("font_size") < font_size or button.autowrap_mode == TextServer.AUTOWRAP_OFF or button.clip_text:
			return false
		previous_bottom = rect.end.y
	return true


func _click_button(button: Button) -> void:
	await get_tree().process_frame
	var position := button.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.pressed = true
	get_viewport().push_input(press)
	await get_tree().process_frame
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = position
	release.pressed = false
	get_viewport().push_input(release)
	await get_tree().process_frame


func _find_question(questions: Array[Dictionary], question_id: String) -> Dictionary:
	for entry in questions:
		if String(entry.get("id", "")) == question_id:
			return entry
	return {}


func _capture(path: String) -> bool:
	var absolute_directory := ProjectSettings.globalize_path("res://Screenshots")
	DirAccess.make_dir_recursive_absolute(absolute_directory)
	var screenshot := get_viewport().get_texture().get_image()
	return screenshot.save_png(ProjectSettings.globalize_path(path)) == OK


func _frames(count: int) -> void:
	for _frame in range(count):
		await get_tree().process_frame


func _finish() -> void:
	get_tree().paused = false
	print("QUIZ_INTERFACE_LAYOUT_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("QUIZ_INTERFACE_LAYOUT_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
