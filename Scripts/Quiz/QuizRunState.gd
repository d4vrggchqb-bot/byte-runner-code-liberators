extends Node

var asked_question_ids: Dictionary = {}
var answered_question_results: Dictionary = {}
var _random := RandomNumberGenerator.new()


func _ready() -> void:
	_random.randomize()


func choose_question(questions: Array[Dictionary], sector_number: int) -> Dictionary:
	var eligible: Array[Dictionary] = []
	for question in questions:
		if int(question["difficulty"]) == sector_number and not asked_question_ids.has(String(question["id"])):
			eligible.append(question)
	if eligible.is_empty():
		for question in questions:
			if not asked_question_ids.has(String(question["id"])):
				eligible.append(question)
	if eligible.is_empty():
		return {}
	var selected: Dictionary = eligible[_random.randi_range(0, eligible.size() - 1)]
	asked_question_ids[String(selected["id"])] = true
	return selected


func record_answer(question_id: String, was_correct: bool) -> bool:
	if answered_question_results.has(question_id):
		return false
	answered_question_results[question_id] = was_correct
	return true


func answered_count() -> int:
	return answered_question_results.size()


func correct_count() -> int:
	var count := 0
	for was_correct in answered_question_results.values():
		if was_correct:
			count += 1
	return count


func reset_run() -> void:
	asked_question_ids.clear()
	answered_question_results.clear()
