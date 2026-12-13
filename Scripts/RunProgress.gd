extends Node

signal final_run_completed(stats: Dictionary)

var data_coins: int = 0
var weapon_upgrade_count: int = 0
var root_virus_defeated: bool = false
var run_is_complete: bool = false
var final_run_stats: Dictionary = {}
var sector_reached: int = 0


func add_data_coins(amount: int) -> int:
	if amount > 0:
		data_coins += amount
	return data_coins


func add_weapon_upgrade() -> int:
	weapon_upgrade_count += 1
	return weapon_upgrade_count


func reset_run() -> void:
	data_coins = 0
	weapon_upgrade_count = 0
	root_virus_defeated = false
	run_is_complete = false
	final_run_stats.clear()
	sector_reached = 0
	QuizRunState.reset_run()


func mark_sector_reached(sector_index: int) -> void:
	sector_reached = maxi(sector_reached, clampi(sector_index, 0, 2))


func correct_answers_count() -> int:
	return QuizRunState.correct_count()


func complete_run(player: Node) -> Dictionary:
	if run_is_complete:
		return final_run_stats
	root_virus_defeated = true
	run_is_complete = true
	final_run_stats = {
		"data_coins": data_coins,
		"weapon_upgrades": weapon_upgrade_count,
		"health_remaining": int(player.get("current_health")) if is_instance_valid(player) else 0,
		"questions_answered": QuizRunState.answered_count(),
		"questions_correct": QuizRunState.correct_count(),
		"sector_reached": sector_reached
	}
	final_run_completed.emit(final_run_stats.duplicate(true))
	return final_run_stats
