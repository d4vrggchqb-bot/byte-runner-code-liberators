extends Node

var checks := 0
var failures := PackedStringArray()

const LEVEL_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Keep the test controller alive while SceneTree replaces the current scene.
	call_deferred("_run")


func _run() -> void:
	reparent(get_tree().root)
	await get_tree().process_frame
	RunProgress.reset_run()
	RunProgress.add_data_coins(13)
	RunProgress.add_weapon_upgrade()
	QuizRunState.record_answer("progression_test", true)
	var transitions := 0
	for index in range(LEVEL_PATHS.size() - 1):
		var err := get_tree().change_scene_to_file(LEVEL_PATHS[index])
		_check(err == OK, "Level %d loads before exit activation" % (index + 1))
		await _wait_for_scene(LEVEL_PATHS[index])
		await _wait_frames(8)
		var level := get_tree().current_scene
		var player := level.get_node_or_null("Actors/Byte") as CharacterBody2D
		var exit_gate := level.get_node_or_null("Environment/LevelExit") as LevelExit
		_check(player != null and player.is_in_group("player"), "Level %d spawns Byte" % (index + 1))
		_check(exit_gate != null and exit_gate.monitoring and exit_gate.collision_mask & player.collision_layer != 0, "Level %d exit monitors Byte's collision layer" % (index + 1))
		if player == null or exit_gate == null:
			break
		var emitted := [0]
		exit_gate.level_completed.connect(func(_title: String) -> void: emitted[0] += 1)
		if index == 0:
			# Verify the authored Sector 0 exit through its real physics overlap.
			player.global_position = exit_gate.global_position
			await _wait_frames(3)
		else:
			# Exercise the connected Area2D callback directly for the generated
			# exit while still checking the actual SceneTree replacement below.
			exit_gate.call("_on_body_entered", player)
			exit_gate.call("_on_body_entered", player)
		await _wait_for_scene(LEVEL_PATHS[index + 1])
		transitions += 1
		_check(emitted[0] == 1, "Level %d exit activates exactly once" % (index + 1))
		_check(get_tree().current_scene.scene_file_path == LEVEL_PATHS[index + 1], "Level %d exit actually loads the next sector" % (index + 1))
		await _wait_frames(4)
		var next_player := get_tree().current_scene.get_node_or_null("Actors/Byte") as CharacterBody2D
		var spawn := get_tree().current_scene.get_node_or_null("SpawnPoints/ByteSpawn") as Marker2D
		_check(next_player != null and spawn != null and next_player.global_position.distance_to(spawn.global_position) < 48.0, "Next level spawns Byte at its designated spawn point")
		_check(RunProgress.data_coins == 13 and RunProgress.weapon_upgrade_count == 1, "Coins and permanent upgrades survive transition")
		_check(QuizRunState.correct_count() == 1 and QuizRunState.answered_count() == 1, "Quiz run progress survives transition")

	# Level 3 must retain its boss and only show victory after the boss is defeated.
	var level3 := get_tree().current_scene
	var player3 := level3.get_node("Actors/Byte") as CharacterBody2D
	var arena := level3.get_node("BossArenaController")
	var exit3 := level3.get_node("Environment/LevelExit") as LevelExit
	arena.call("_start_encounter")
	await _wait_frames(2)
	var bosses := get_tree().get_nodes_in_group("bosses")
	_check(bosses.size() == 1 and exit3.requires_boss_defeat, "Level 3 starts one Root Virus encounter and gates its exit")
	if not bosses.is_empty():
		bosses[0].call("take_damage", 9999, player3.global_position, 0.0)
	await _wait_frames(2)
	_check(RunProgress.root_virus_defeated, "Root Virus defeat unlocks the final exit")
	get_tree().paused = false
	exit3.call("_on_body_entered", player3)
	var ui := level3.get_node_or_null("GameUI") as GameUI
	_check(RunProgress.run_is_complete and ui != null and ui.victory_visible, "Boss defeat and final exit show the existing Victory screen")
	_check(transitions == 2, "Exactly two inter-sector transitions occurred before the boss victory")
	print("LEVEL_PROGRESSION_INTEGRATION_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("LEVEL_PROGRESSION_TEST_FAIL: " + failure)
	get_tree().quit(0 if failures.is_empty() else 1)


func _wait_for_scene(path: String) -> void:
	for _attempt in range(120):
		await get_tree().process_frame
		if get_tree().current_scene != null and get_tree().current_scene.scene_file_path == path:
			return
	_check(false, "Scene transition reaches " + path)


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
