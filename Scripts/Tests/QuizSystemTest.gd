extends Node

const LEVEL_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]
const QUESTION_BANK: Script = preload("res://Scripts/Quiz/QuizQuestionBank.gd")

var checks := 0
var failures := PackedStringArray()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	QuizRunState.reset_run()
	RunProgress.reset_run()
	var questions: Array[Dictionary] = QUESTION_BANK.load_questions()
	_check(questions.size() == 21, "Question bank loads 21 reusable questions")
	var topics: Dictionary = {}
	var valid_choices := true
	for question in questions:
		topics[String(question["topic"])] = true
		valid_choices = valid_choices and question["options"].size() == 4 and int(question["correct_index"]) in range(4) and not String(question["explanation"]).is_empty()
	_check(topics.size() == 7, "Question bank covers all seven requested topic categories")
	_check(valid_choices, "Every question has four choices, a valid answer, and an explanation")
	var beginner := QuizRunState.choose_question(questions, 0)
	var intermediate := QuizRunState.choose_question(questions, 1)
	var advanced := QuizRunState.choose_question(questions, 2)
	_check(int(beginner["difficulty"]) == 0 and int(intermediate["difficulty"]) == 1 and int(advanced["difficulty"]) == 2, "Question selection follows sector difficulty progression")
	_check(beginner["id"] != intermediate["id"] and beginner["id"] != advanced["id"] and intermediate["id"] != advanced["id"], "Question selection avoids repeats across the run")
	QuizRunState.reset_run()

	var level_index := 0
	var previous_question_id := ""
	var previous_coins := 0
	for level_path in LEVEL_PATHS:
		var packed := load(level_path) as PackedScene
		_check(packed != null, "Quiz-enabled sector %d loads" % level_index)
		if packed == null:
			level_index += 1
			continue
		var level := packed.instantiate()
		add_child(level)
		await _wait_frames(4)
		var encounter_parent := level.get_node_or_null("Environment/QuizEncounters") as Node2D
		var manager := level.get_node_or_null("QuizManager")
		var player := level.get_node_or_null("Actors/Byte")
		_check(encounter_parent != null and encounter_parent.get_child_count() == 3, "Sector %d has three gameplay quiz triggers" % level_index)
		_check(manager != null and player != null, "Sector %d connects quiz manager to Byte" % level_index)
		if manager == null or encounter_parent == null or player == null:
			level.queue_free()
			await get_tree().process_frame
			level_index += 1
			continue

		var trigger := encounter_parent.get_child(0) as Area2D
		var pause_timer := Timer.new()
		pause_timer.wait_time = 2.0
		pause_timer.one_shot = true
		level.add_child(pause_timer)
		pause_timer.start()
		var coins_before := int(player.get("data_coins"))
		trigger.call("_on_body_entered", player)
		_check(bool(manager.get("quiz_active")) and get_tree().paused, "Sector %d quiz opens and pauses gameplay" % level_index)
		var paused_time_left := pause_timer.time_left
		await get_tree().create_timer(0.12, true).timeout
		_check(is_equal_approx(pause_timer.time_left, paused_time_left), "Gameplay timers suspend while the quiz is open")
		var question: Dictionary = manager.get("current_question")
		_check(int(question["difficulty"]) == level_index, "Sector %d displays its intended difficulty" % level_index)
		if not previous_question_id.is_empty():
			_check(String(question["id"]) != previous_question_id, "Sector %d receives a question not shown earlier this run" % level_index)
		previous_question_id = String(question["id"])
		var correct_index := int(question["correct_index"])
		if level_index == 0:
			manager.call("submit_answer", (correct_index + 1) % 4)
			var ui: Node = manager.get("current_ui")
			_check(not bool(manager.get("current_answer_correct")) and String(ui.get_node("Backdrop/Panel/Margin/Content/Feedback").text).begins_with("NOT QUITE"), "Incorrect answers show clear corrective feedback")
			_check(not String(ui.get_node("Backdrop/Panel/Margin/Content/Explanation").text).is_empty(), "Incorrect answers include a learning explanation")
			manager.call("continue_after_question")
			_check(not get_tree().paused and int(player.get("data_coins")) == coins_before, "Wrong answers resume play without removing health or granting a reward")
			trigger.call("_on_body_entered", player)
			_check(not bool(manager.get("quiz_active")), "A trigger cannot reopen while Byte remains inside it")
			var next_trigger := encounter_parent.get_child(1) as Area2D
			next_trigger.call("_on_body_entered", player)
			question = manager.get("current_question")
			question["reward"] = "coin"
			manager.call("submit_answer", int(question["correct_index"]))
			ui = manager.get("current_ui")
			_check(bool(manager.get("current_answer_correct")) and String(ui.get_node("Backdrop/Panel/Margin/Content/Feedback").text).begins_with("CORRECT"), "Correct answers show positive feedback and the reward")
			_check(int(player.get("data_coins")) == coins_before, "Correct rewards wait until the completed question continues")
			manager.call("continue_after_question")
			var rewarded_coins := int(player.get("data_coins"))
			manager.call("continue_after_question")
			_check(rewarded_coins == coins_before + 2 and int(player.get("data_coins")) == rewarded_coins, "Correct reward is applied once and only once")
			var hud := level.get_node("GameplayHUD")
			_check(String(hud.get_node("Panel/Margin/VBox/Coins").text).ends_with(str(rewarded_coins)), "Gameplay HUD updates after quiz reward coins")
			previous_coins = rewarded_coins
		else:
			_check(int(player.get("data_coins")) == previous_coins, "Sector %d resumes the run-wide coin total" % level_index)
			question["reward"] = "weapon"
			manager.call("submit_answer", correct_index)
			manager.call("continue_after_question")
			_check(not get_tree().paused, "Sector %d quiz resumes gameplay after completion" % level_index)
			var expected_coin_total := coins_before + (2 if String(question["reward"]) == "coin" else 0)
			_check(int(player.get("data_coins")) == expected_coin_total, "Sector %d applies its correct-answer reward once" % level_index)
			_check(int(player.get("weapon_upgrade_count")) == RunProgress.weapon_upgrade_count, "Sector %d preserves permanent weapon upgrades" % level_index)
		previous_coins = int(player.get("data_coins"))
		_check(QuizRunState.answered_count() >= level_index + 1, "Sector %d question is recorded in run progression" % level_index)
		level.queue_free()
		await get_tree().process_frame
		level_index += 1

	print("QUIZ_SYSTEM_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("QUIZ_SYSTEM_TEST_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().process_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
