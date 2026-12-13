extends Node

const QUIZ_SCENE: PackedScene = preload("res://Scenes/UI/QuizInterface.tscn")
const ENCOUNTER_SCRIPT: Script = preload("res://Scripts/Quiz/QuizEncounter.gd")
const QUESTION_BANK: Script = preload("res://Scripts/Quiz/QuizQuestionBank.gd")

var sector_number: int = 0
var player: Node
var questions: Array[Dictionary] = []
var current_question: Dictionary = {}
var current_ui: Node
var current_answer_correct := false
var answer_submitted := false
var quiz_active := false
var _previous_pause_state := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(level: Node, sector: int, trigger_positions: Array[Vector2]) -> void:
	sector_number = sector
	player = level.get_node_or_null("Actors/Byte")
	questions = QUESTION_BANK.load_questions()
	var encounter_parent := level.get_node_or_null("Environment/QuizEncounters") as Node2D
	if encounter_parent == null:
		encounter_parent = Node2D.new()
		encounter_parent.name = "QuizEncounters"
		level.get_node("Environment").add_child(encounter_parent)
	for index in range(trigger_positions.size()):
		var encounter := Area2D.new()
		encounter.name = "QuizEncounter_%02d" % (index + 1)
		encounter.collision_layer = 0
		encounter.collision_mask = 1
		encounter.set_script(ENCOUNTER_SCRIPT)
		encounter.position = trigger_positions[index]
		var shape_node := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(52.0, 64.0)
		shape_node.shape = shape
		encounter.add_child(shape_node)
		encounter_parent.add_child(encounter)
		encounter.connect("quiz_requested", _on_encounter_requested)


func _on_encounter_requested(_encounter: Area2D) -> void:
	if quiz_active or player == null or player.get("is_dead") == true:
		return
	current_question = QuizRunState.choose_question(questions, sector_number)
	if current_question.is_empty():
		return
	answer_submitted = false
	current_answer_correct = false
	quiz_active = true
	_previous_pause_state = get_tree().paused
	current_ui = QUIZ_SCENE.instantiate()
	current_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	get_parent().add_child(current_ui)
	current_ui.call("configure", current_question, self)
	AudioManager.play_sfx("quiz_open")
	get_tree().paused = true


func submit_answer(answer_index: int) -> void:
	if not quiz_active or answer_submitted or answer_index < 0 or answer_index > 3:
		return
	answer_submitted = true
	current_answer_correct = answer_index == int(current_question["correct_index"])
	AudioManager.play_sfx("quiz_correct" if current_answer_correct else "quiz_incorrect")
	current_ui.call("show_result", current_answer_correct, String(current_question["options"][int(current_question["correct_index"])]), String(current_question["explanation"]), _reward_description())


func continue_after_question() -> void:
	if not quiz_active or not answer_submitted:
		return
	AudioManager.play_sfx("quiz_continue")
	var question_id := String(current_question["id"])
	var is_first_completion: bool = QuizRunState.record_answer(question_id, current_answer_correct)
	if is_first_completion and current_answer_correct:
		_apply_reward(String(current_question["reward"]))
	if is_instance_valid(current_ui):
		current_ui.queue_free()
	current_ui = null
	current_question = {}
	quiz_active = false
	answer_submitted = false
	get_tree().paused = _previous_pause_state


func _apply_reward(reward: String) -> void:
	if player == null or not is_instance_valid(player) or player.get("is_dead") == true:
		return
	match reward:
		"coin":
			player.call("collect_data_coin", 2)
		"health":
			player.call("apply_powerup", "Health Recovery")
		"weapon":
			player.call("apply_powerup", "Weapon Upgrade")
		"overclock":
			player.call("apply_powerup", "Code Overclock")
		"shield":
			player.call("apply_powerup", "Plasma Shield")


func _reward_description() -> String:
	match String(current_question.get("reward", "coin")):
		"coin": return "2 Data Coins"
		"health": return "Health Recovery"
		"weapon": return "Weapon Upgrade"
		"overclock": return "Code Overclock"
		"shield": return "Plasma Shield"
	return "No reward"
