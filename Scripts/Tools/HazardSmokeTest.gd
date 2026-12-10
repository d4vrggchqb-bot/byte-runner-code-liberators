extends Node2D

var checks := 0
var failures := PackedStringArray()

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var level_scene := load("res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn") as PackedScene
	_check(level_scene != null, "Level 1 scene resource loads")
	if level_scene != null:
		var level := level_scene.instantiate()
		add_child(level)
		_check(level.get_node_or_null("Environment/FallingBoulder") != null, "Level 1 contains FallingBoulder")
		_check(level.get_node_or_null("Environment/CrumblingPlatform") != null, "Level 1 contains CrumblingPlatform")
		_check(level.get_node_or_null("Environment/StoneSpikes") != null, "Level 1 contains StoneSpikes")
		_check(level.get_node_or_null("Environment/PoisonPool") != null, "Level 1 contains PoisonPool")
		_check(level.get_node_or_null("Environment/SwingingBlade") != null, "Level 1 contains SwingingBlade")
		_check(level.get_node_or_null("Environment/PoisonDartTrap") != null, "Level 1 contains PoisonDartTrap")
		var buildings := level.get_node("Environment/Buildings") as TileMapLayer
		_check(not buildings.collision_enabled and buildings.z_index < 0, "Buildings remain background and non-collidable")
		var props := level.get_node("Environment/Props") as TileMapLayer
		_check(not props.collision_enabled, "Props layer is non-collidable")
		level.queue_free()
		await get_tree().process_frame

	var byte_scene := load("res://Scenes/Player/Byte.tscn") as PackedScene
	var boulder_scene := load("res://Scenes/Hazards/FallingBoulder.tscn") as PackedScene
	var crumble_scene := load("res://Scenes/Hazards/CrumblingPlatform.tscn") as PackedScene
	var spikes_scene := load("res://Scenes/Hazards/StoneSpikes.tscn") as PackedScene
	var pool_scene := load("res://Scenes/Hazards/PoisonPool.tscn") as PackedScene
	var blade_scene := load("res://Scenes/Hazards/SwingingBlade.tscn") as PackedScene
	var trap_scene := load("res://Scenes/Hazards/PoisonDartTrap.tscn") as PackedScene
	var dart_scene := load("res://Scenes/Hazards/PoisonDart.tscn") as PackedScene
	_check(byte_scene != null and boulder_scene != null and crumble_scene != null, "Existing Byte, boulder, and crumble scenes load")
	_check(spikes_scene != null and pool_scene != null and blade_scene != null and trap_scene != null and dart_scene != null, "All four new hazards and dart projectile load")
	if byte_scene == null or boulder_scene == null or crumble_scene == null or spikes_scene == null or pool_scene == null or blade_scene == null or trap_scene == null or dart_scene == null:
		_finish()
		return

	var boulder := boulder_scene.instantiate() as Node2D
	boulder.position = Vector2(0, 0)
	boulder.set("reset_delay", 0.35)
	add_child(boulder)
	var byte := await _spawn_stationary_byte(Vector2(0, 50), byte_scene)
	await get_tree().create_timer(0.65).timeout
	_check(int(byte.get("current_health")) == 76, "Falling boulder damages Byte on impact")
	await get_tree().create_timer(0.55).timeout
	_check(is_equal_approx(boulder.position.y, 0.0) and boulder.get_node("Sprite2D").visible, "Falling boulder resets after impact")
	boulder.queue_free()
	byte.queue_free()
	await get_tree().process_frame

	var platform := crumble_scene.instantiate() as Node2D
	platform.position = Vector2(300, 200)
	platform.set("warning_time", 0.2)
	platform.set("reset_delay", 0.25)
	add_child(platform)
	var byte_on_platform := await _spawn_stationary_byte(Vector2(300, 173), byte_scene)
	await get_tree().create_timer(0.45).timeout
	_check(not platform.get_node("Visuals").visible, "Crumbling platform collapses after standing warning")
	_check((platform.get_node("CollisionShape2D") as CollisionShape2D).disabled, "Collapsed platform collision disables")
	await get_tree().create_timer(0.35).timeout
	_check(platform.get_node("Visuals").visible and not (platform.get_node("CollisionShape2D") as CollisionShape2D).disabled, "Crumbling platform restores")
	platform.queue_free()
	byte_on_platform.queue_free()
	await get_tree().process_frame

	var spikes_byte := await _spawn_stationary_byte(Vector2(600, 100), byte_scene)
	var spikes := spikes_scene.instantiate() as Area2D
	spikes.position = Vector2(600, 122)
	add_child(spikes)
	await get_tree().create_timer(0.15).timeout
	_check(int(spikes_byte.get("current_health")) == 82, "Stone spikes damage Byte on contact")
	spikes_byte.call("take_damage", 40, spikes.global_position, 0.0)
	_check(int(spikes_byte.get("current_health")) == 82, "Byte invulnerability blocks a second hazard hit")
	await get_tree().create_timer(0.2).timeout
	_check(int(spikes_byte.get("current_health")) == 82, "Stone spikes do not damage every physics frame")
	spikes.queue_free()
	spikes_byte.queue_free()
	await get_tree().process_frame

	var pool_byte := await _spawn_stationary_byte(Vector2(800, 100), byte_scene)
	var pool := pool_scene.instantiate() as Area2D
	pool.position = Vector2(800, 126)
	add_child(pool)
	await get_tree().create_timer(0.15).timeout
	_check(int(pool_byte.get("current_health")) == 93, "Poison pool damages Byte on entry")
	await get_tree().create_timer(0.45).timeout
	_check(int(pool_byte.get("current_health")) == 93, "Poison pool uses a damage interval")
	await get_tree().create_timer(0.8).timeout
	_check(int(pool_byte.get("current_health")) == 86, "Poison pool applies a later damage tick")
	pool.queue_free()
	pool_byte.queue_free()
	await get_tree().process_frame

	var blade_byte := await _spawn_stationary_byte(Vector2(1000, 47), byte_scene)
	var blade := blade_scene.instantiate() as Node2D
	blade.position = Vector2(1000, 0)
	add_child(blade)
	var starting_blade_angle: float = blade.get_node("SwingArm").rotation
	await get_tree().create_timer(0.2).timeout
	_check(not is_equal_approx(blade.get_node("SwingArm").rotation, starting_blade_angle), "Swinging blade moves through its arc")
	_check(int(blade_byte.get("current_health")) == 80, "Swinging blade damages Byte when its hitbox sweeps through")
	await get_tree().create_timer(0.25).timeout
	_check(int(blade_byte.get("current_health")) == 80, "Swinging blade hitbox does not repeat damage per frame")
	blade.queue_free()
	blade_byte.queue_free()
	await get_tree().process_frame

	var dart_byte := await _spawn_stationary_byte(Vector2(1420, 84), byte_scene)
	var trap = trap_scene.instantiate()
	trap.position = Vector2(1500, 100)
	add_child(trap)
	var fired_count := [0]
	trap.projectile_fired.connect(func(_projectile): fired_count[0] += 1)
	await get_tree().create_timer(0.75).timeout
	_check(fired_count[0] == 1, "Dart trap detects Byte and fires a projectile")
	_check(int(dart_byte.get("current_health")) == 88, "Poison dart projectile damages Byte")
	await get_tree().create_timer(0.25).timeout
	_check(fired_count[0] == 1, "Dart trap cooldown prevents excessive projectile spawning")

	_finish()

func _spawn_stationary_byte(spawn_position: Vector2, byte_scene: PackedScene) -> CharacterBody2D:
	var byte := byte_scene.instantiate() as CharacterBody2D
	byte.position = spawn_position
	add_child(byte)
	await get_tree().physics_frame
	byte.set("gravity", 0.0)
	byte.set("move_speed", 0.0)
	byte.position = spawn_position
	return byte

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)

func _finish() -> void:
	print("HAZARD_SMOKE_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("HAZARD_TEST_FAIL: " + failure)
	await get_tree().create_timer(3.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)
