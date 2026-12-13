extends Node

const PLAYER_SCENE: PackedScene = preload("res://Scenes/Player/Byte.tscn")
const BOSS_SCENE: PackedScene = preload("res://Scenes/Bosses/RootVirusBoss.tscn")
const SECTOR_2_PATH := "res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"

var checks := 0
var failures := PackedStringArray()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	RunProgress.reset_run()
	QuizRunState.reset_run()
	_check(BOSS_SCENE != null, "Root Virus boss scene resource loads")
	var boss := BOSS_SCENE.instantiate() as CharacterBody2D
	boss.set("auto_start", false)
	boss.set("base_telegraph_duration", 0.03)
	boss.set("gravity", 0.0)
	boss.position = Vector2(400, 350)
	add_child(boss)
	boss.call("set_arena_bounds", 200.0, 500.0)
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	player.position = Vector2(330, 350)
	player.set("gravity", 0.0)
	add_child(player)
	await _wait_frames(2)
	_check(boss.is_in_group("enemies") and boss.is_in_group("bosses"), "Byte's existing attack system recognizes Root Virus as a damageable enemy")
	_check(int(boss.get("current_health")) == int(boss.get("max_health")), "Root Virus starts with its dedicated boss health")
	boss.call("take_damage", 40, player.global_position, 0.0)
	_check(int(boss.get("current_health")) == 320 and int(boss.get("phase")) == 1, "Boss damage reduces health without leaving Phase 1 prematurely")
	boss.call("take_damage", 80, player.global_position, 0.0)
	_check(int(boss.get("phase")) == 2 and bool(boss.get("is_invulnerable")), "Two-thirds health threshold starts Phase 2 with a transition guard")
	var health_during_guard := int(boss.get("current_health"))
	boss.call("take_damage", 20, player.global_position, 0.0)
	_check(int(boss.get("current_health")) == health_during_guard, "Phase transition invulnerability blocks immediate follow-up hits")
	_check((boss.call("get_phase_patterns") as Array).has("double_bolt") and (boss.call("get_phase_patterns") as Array).has("dash_wave"), "Phase 2 enables combined and movement-pressure attacks")
	await get_tree().create_timer(0.72).timeout
	boss.call("take_damage", 120, player.global_position, 0.0)
	_check(int(boss.get("phase")) == 3, "One-third health threshold starts the final phase")
	_check((boss.call("get_phase_patterns") as Array).has("radial_burst"), "Phase 3 enables Root Virus's desperate radial attack")
	await get_tree().create_timer(0.72).timeout
	var cues := [0]
	boss.connect("attack_cue", func(_pattern: String, _duration: float) -> void: cues[0] += 1)
	await boss.call("perform_attack", "virus_bolt")
	_check(cues[0] == 1, "Boss announces an attack telegraph before firing")
	await _wait_frames(15)
	_check(int(player.get("current_health")) < int(player.get("max_health")), "Boss projectile damages Byte through the existing damage method")
	var health_after_hit := int(player.get("current_health"))
	player.call("take_damage", 10, boss.global_position, 0.0)
	_check(int(player.get("current_health")) == health_after_hit, "Byte's existing invulnerability prevents repeated boss damage")
	var defeats := [0]
	boss.connect("boss_defeated", func() -> void: defeats[0] += 1)
	boss.call("take_damage", 1000, player.global_position, 0.0)
	boss.call("take_damage", 1000, player.global_position, 0.0)
	_check(bool(boss.get("is_defeated")) and defeats[0] == 1, "Lethal damage stops Root Virus and emits one defeat event")
	_check(not boss.is_in_group("enemies") and get_tree().get_nodes_in_group("boss_projectiles").is_empty(), "Defeated boss cannot be attacked again and clears active projectiles")
	await get_tree().create_timer(1.9).timeout
	_check(not is_instance_valid(boss), "Boss defeat sequence finishes and cleans up its scene")
	player.queue_free()
	await get_tree().process_frame

	var sector_packed := load(SECTOR_2_PATH) as PackedScene
	_check(sector_packed != null, "Sector 2 with the boss arena loads")
	if sector_packed != null:
		RunProgress.reset_run()
		RunProgress.data_coins = 7
		RunProgress.weapon_upgrade_count = 2
		var level := sector_packed.instantiate()
		add_child(level)
		await _wait_frames(5)
		var arena := level.get_node_or_null("BossArenaController")
		var exit_gate := level.get_node_or_null("Environment/LevelExit") as LevelExit
		var player_at_exit := level.get_node_or_null("Actors/Byte") as CharacterBody2D
		_check(int(level.get("world_width")) >= 4700 and arena != null, "Sector 2 extends into a dedicated boss arena without replacing earlier terrain")
		_check(exit_gate != null and exit_gate.requires_boss_defeat, "Sector 2 final exit is locked until Root Virus is defeated")
		_check(player_at_exit != null and int(player_at_exit.get("attack_damage")) == 36 and int(player_at_exit.get("data_coins")) == 7, "Boss arena starts with the player's preserved run statistics")
		if arena != null:
			arena.call("_start_encounter")
			var boss_instances := get_tree().get_nodes_in_group("bosses")
			_check(bool(arena.get("encounter_started")) and boss_instances.size() == 1, "Encounter starts once and creates one Root Virus")
			arena.call("_on_encounter_body_entered", player_at_exit)
			_check(get_tree().get_nodes_in_group("bosses").size() == 1, "Re-entering the encounter trigger cannot spawn a duplicate boss")
			var arena_boss: Node = boss_instances[0]
			arena_boss.call("take_damage", 9999, player_at_exit.global_position, 0.0)
			var right_gate: Node = arena.get("right_gate")
			_check(RunProgress.root_virus_defeated and right_gate.is_queued_for_deletion(), "Boss defeat opens the arena gate and unlocks the final exit")
			var completion_events := [0]
			RunProgress.final_run_completed.connect(func(_stats: Dictionary) -> void: completion_events[0] += 1)
			exit_gate.call("_on_body_entered", player_at_exit)
			var captured: Dictionary = RunProgress.final_run_stats
			_check(completion_events[0] == 1 and RunProgress.run_is_complete, "Final exit emits one completed-run event")
			_check(int(captured.get("data_coins", 0)) == 7 and int(captured.get("weapon_upgrades", 0)) == 2 and int(captured.get("health_remaining", 0)) == int(player_at_exit.get("max_health")), "Victory preserves the final run statistics")
			exit_gate.call("_on_body_entered", player_at_exit)
			_check(completion_events[0] == 1, "Final victory cannot be triggered more than once")
		level.queue_free()
		await get_tree().process_frame

	print("ROOT_VIRUS_BOSS_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("ROOT_VIRUS_BOSS_TEST_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
