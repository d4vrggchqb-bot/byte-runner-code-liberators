extends Node

const PLAYER_SCENE: PackedScene = preload("res://Scenes/Player/Byte.tscn")
const BUG_SCENE: PackedScene = preload("res://Scenes/Enemies/BugDrone.tscn")
const LOGIC_SCENE: PackedScene = preload("res://Scenes/Enemies/LogicDrone.tscn")
const LOOP_SCENE: PackedScene = preload("res://Scenes/Enemies/LoopSpriter.tscn")

var failures: PackedStringArray = []


func _ready() -> void:
	call_deferred("_run_smoke_test")


func _run_smoke_test() -> void:
	var arena := Node2D.new()
	arena.name = "TemporaryTestArena"
	add_child(arena)
	_add_test_floor(arena)

	var player := PLAYER_SCENE.instantiate()
	player.global_position = Vector2(300.0, 428.0)
	arena.add_child(player)
	await _wait_physics_frames(3)
	Input.action_press("move_right")
	await get_tree().create_timer(0.12).timeout
	Input.action_release("move_right")
	_check(player.global_position.x > 315.0, "Byte movement action moves the existing character controller")
	Input.action_press("jump")
	await get_tree().create_timer(0.05).timeout
	Input.action_release("jump")
	_check(player.velocity.y < 0.0, "Byte jump action applies the configured jump velocity")
	player.global_position = Vector2(300.0, 428.0)
	player.velocity = Vector2.ZERO
	await _wait_physics_frames(2)
	var bug := BUG_SCENE.instantiate()
	bug.global_position = Vector2(350.0, 428.0)
	arena.add_child(bug)
	var far_bug := BUG_SCENE.instantiate()
	far_bug.global_position = Vector2(800.0, 428.0)
	arena.add_child(far_bug)
	var far_bug_start: Vector2 = far_bug.global_position
	var logic := LOGIC_SCENE.instantiate()
	logic.global_position = Vector2(950.0, 300.0)
	arena.add_child(logic)
	var loop := LOOP_SCENE.instantiate()
	loop.global_position = Vector2(1150.0, 300.0)
	arena.add_child(loop)

	await _wait_physics_frames(3)
	var bug_health_before: int = bug.current_health
	var far_bug_health_before: int = far_bug.current_health
	var player_health_before: int = player.current_health
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().create_timer(0.5).timeout
	_check(bug.current_health == bug_health_before - player.attack_damage, "Byte attack damages Bug Drone exactly once in the hit area")

	_check(player.current_health < player_health_before, "Bug Drone attack damages Byte after its windup")

	var logic_start: Vector2 = logic.global_position
	var loop_start: Vector2 = loop.global_position
	await get_tree().create_timer(0.45).timeout
	_check(logic.global_position.distance_to(logic_start) > 1.0, "Logic Drone hover patrol moves without a target")
	_check(loop.global_position.distance_to(loop_start) > 1.0, "Loop Spriter orbit patrol moves without a target")
	_check(far_bug.global_position.distance_to(far_bug_start) > 1.0, "Bug Drone patrol stays active outside detection range")

	await get_tree().create_timer(0.35).timeout
	Input.action_press("attack")
	await get_tree().physics_frame
	Input.action_release("attack")
	await get_tree().create_timer(0.5).timeout
	_check(far_bug.current_health == far_bug_health_before, "Byte attack does not damage enemies outside AttackArea")

	await get_tree().create_timer(player._invulnerability_left + 0.05).timeout
	logic.global_position = player.global_position + Vector2(145.0, 0.0)
	var health_before_logic_attack: int = player.current_health
	await get_tree().create_timer(1.1).timeout
	_check(player.current_health < health_before_logic_attack, "Logic Drone pursues and attacks Byte at range")

	await get_tree().create_timer(player._invulnerability_left + 0.05).timeout
	loop.global_position = player.global_position + Vector2(60.0, 0.0)
	var health_before_loop_attack: int = player.current_health
	await get_tree().create_timer(0.8).timeout
	_check(player.current_health < health_before_loop_attack, "Loop Spriter uses its own hitbox to attack Byte")

	await get_tree().create_timer(player._invulnerability_left + 0.05).timeout
	var health_before_invulnerability: int = player.current_health
	player.take_damage(5, player.global_position + Vector2(-10.0, 0.0))
	player.take_damage(5, player.global_position + Vector2(-10.0, 0.0))
	_check(player.current_health == health_before_invulnerability - 5, "Player invulnerability blocks repeated damage")

	var death_probe = LOOP_SCENE.instantiate()
	death_probe.global_position = Vector2(1450.0, 300.0)
	arena.add_child(death_probe)
	await get_tree().physics_frame
	death_probe.take_damage(999)
	var health_after_lethal: int = death_probe.current_health
	death_probe.take_damage(999)
	_check(death_probe.is_dead and health_after_lethal == 0 and death_probe.current_health == 0 and death_probe.animated_sprite.animation == "death", "Enemy death prevents repeated damage and holds Death animation")

	var dead_player = PLAYER_SCENE.instantiate()
	dead_player.global_position = Vector2(1750.0, 428.0)
	arena.add_child(dead_player)
	await get_tree().physics_frame
	dead_player.take_damage(999)
	dead_player.take_damage(1)
	_check(dead_player.is_dead and dead_player.current_health == 0 and dead_player.animated_sprite.animation == "death", "Player death disables further damage and plays Death")

	if failures.is_empty():
		print("COMBAT_SMOKE_TEST: PASS (13 checks)")
	else:
		for failure in failures:
			push_error("COMBAT_SMOKE_TEST: " + failure)
	print("COMBAT_SMOKE_TEST_FAILURES: " + str(failures.size()))
	await get_tree().create_timer(3600.0).timeout


func _add_test_floor(parent: Node) -> void:
	var floor_body := StaticBody2D.new()
	floor_body.name = "TemporaryFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 3
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(2200.0, 40.0)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(800.0, 470.0)
	parent.add_child(floor_body)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)












