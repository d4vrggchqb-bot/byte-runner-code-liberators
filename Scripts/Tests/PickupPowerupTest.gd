extends Node

const PLAYER_SCENE: PackedScene = preload("res://Scenes/Player/Byte.tscn")
const COIN_SCENE: PackedScene = preload("res://Scenes/Pickups/DataCoin.tscn")
const POWERUP_SCENE: PackedScene = preload("res://Scenes/Pickups/PowerupCube.tscn")
const LEVEL_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]
const EXPECTED_COINS := [7, 9, 16]
const EXPECTED_CUBES := [4, 4, 5]

var checks := 0
var failures := PackedStringArray()


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	RunProgress.reset_run()
	var arena := Node2D.new()
	add_child(arena)
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	arena.add_child(player)
	await get_tree().physics_frame
	player.set("gravity", 0.0)
	player.position = Vector2.ZERO
	var coin := COIN_SCENE.instantiate() as Area2D
	arena.add_child(coin)
	await _wait_frames(2)
	_check(int(player.get("data_coins")) == 1, "Touching a Data Coin increments Byte's coin count")
	coin.call("_on_body_entered", player)
	_check(int(player.get("data_coins")) == 1, "A collected Data Coin cannot be collected twice")
	_check(coin.get("collected"), "Data Coin marks itself collected")
	var pickup_damage := int(player.get("attack_damage"))
	var weapon_cube := POWERUP_SCENE.instantiate() as Area2D
	weapon_cube.set("powerup_type", 1)
	arena.add_child(weapon_cube)
	await _wait_frames(2)
	_check(int(player.get("attack_damage")) > pickup_damage, "Touching a power-up cube applies its configured effect")
	weapon_cube.call("_on_body_entered", player)
	_check(int(player.get("attack_damage")) == pickup_damage + int(player.get("weapon_upgrade_amount")), "A power-up cube effect is applied only once")

	player.call("take_damage", 50)
	player.call("apply_powerup", "Health Recovery")
	_check(int(player.get("current_health")) == 80, "Health Recovery restores the configured amount")
	player.call("apply_powerup", "Health Recovery")
	_check(int(player.get("current_health")) == int(player.get("max_health")), "Health Recovery does not exceed maximum health")

	var original_damage := int(player.get("attack_damage"))
	player.call("apply_powerup", "Weapon Upgrade")
	_check(int(player.get("attack_damage")) > original_damage, "Weapon Upgrade permanently increases attack damage")

	player.set("overclock_duration", 0.18)
	var original_speed := float(player.get("move_speed"))
	var original_cooldown := float(player.get("attack_cooldown"))
	player.call("apply_powerup", "Code Overclock")
	_check(float(player.get("move_speed")) > original_speed and float(player.get("attack_cooldown")) < original_cooldown, "Code Overclock improves movement and attack speed")
	await get_tree().create_timer(0.3).timeout
	_check(is_equal_approx(float(player.get("move_speed")), original_speed) and is_equal_approx(float(player.get("attack_cooldown")), original_cooldown), "Code Overclock restores base stats when it expires")

	player.set("overclock_duration", 3.0)
	player.set("shield_duration", 0.18)
	player.call("apply_powerup", "Code Overclock")
	player.call("apply_powerup", "Plasma Shield")
	_check(is_equal_approx(float(player.get("move_speed")), original_speed) and String(player.get("active_powerup_name")) == "Plasma Shield", "A new timed power-up replaces and clears the previous timed effect")
	await get_tree().create_timer(0.3).timeout
	_check(String(player.get("active_powerup_name")).is_empty(), "A replaced power-up timer does not keep the previous effect active")

	player.set("shield_duration", 0.18)
	player.call("apply_powerup", "Plasma Shield")
	player.call("take_damage", 20)
	_check(int(player.get("current_health")) == int(player.get("max_health")), "Plasma Shield blocks damage while active")
	await get_tree().create_timer(0.3).timeout
	player.set("_invulnerability_left", 0.0)
	player.call("take_damage", 10)
	_check(int(player.get("current_health")) == int(player.get("max_health")) - 10, "Plasma Shield stops protecting Byte after expiration")

	player.call("apply_powerup", "Code Overclock")
	player.set("_invulnerability_left", 0.0)
	player.call("take_damage", 9999)
	_check(bool(player.get("is_dead")) and is_equal_approx(float(player.get("move_speed")), original_speed), "Death clears temporary power-up effects")
	RunProgress.reset_run()
	var reset_player := PLAYER_SCENE.instantiate()
	arena.add_child(reset_player)
	await get_tree().physics_frame
	_check(int(reset_player.get("data_coins")) == 0 and int(reset_player.get("current_health")) == int(reset_player.get("max_health")) and String(reset_player.get("active_powerup_name")).is_empty(), "A fresh Byte starts with reset collectibles and power-ups")
	await get_tree().create_timer(1.0).timeout

	for index in range(LEVEL_PATHS.size()):
		var packed := load(LEVEL_PATHS[index]) as PackedScene
		_check(packed != null, "Sector %d scene loads with pickups" % index)
		if packed == null:
			continue
		var level := packed.instantiate()
		add_child(level)
		await get_tree().process_frame
		await get_tree().process_frame
		var pickups := level.get_node_or_null("Environment/Pickups") as Node2D
		var hud := level.get_node_or_null("GameplayHUD")
		var coin_count := 0
		var cube_count := 0
		var visible_pickups := true
		if pickups != null:
			for pickup in pickups.get_children():
				if pickup.scene_file_path.ends_with("DataCoin.tscn"):
					coin_count += 1
				else:
					cube_count += 1
				visible_pickups = visible_pickups and pickup.get_node("Visual").visible and pickup.monitoring
		_check(coin_count == EXPECTED_COINS[index] and cube_count == EXPECTED_CUBES[index], "Sector %d has exactly %d Data Coins and %d power-up cubes" % [index, EXPECTED_COINS[index], EXPECTED_CUBES[index]])
		_check(visible_pickups, "Sector %d pickups are active and visible in the gameplay scene" % index)
		_check(hud != null, "Sector %d displays the gameplay HUD" % index)
		_check(level.get_node_or_null("PickupPlacement") != null and level.get_node_or_null("QuizPlacement") != null, "Sector %d connects pickup and quiz placement components" % index)
		var ground := level.get_node_or_null("Environment/Ground") as TileMapLayer
		if pickups != null and ground != null:
			var clear_of_solid_tiles := true
			var clear_of_hazards := true
			for pickup in pickups.get_children():
				if ground.get_cell_source_id(ground.local_to_map(pickup.position)) >= 0:
					clear_of_solid_tiles = false
				if _inside_damaging_hazard(pickup.global_position, level.get_node("Environment") as Node2D):
					clear_of_hazards = false
			_check(clear_of_solid_tiles, "Sector %d pickup centers are clear of solid terrain" % index)
			_check(clear_of_hazards, "Sector %d pickups are outside damaging hazard hit areas" % index)
		var level_player := level.get_node_or_null("Actors/Byte")
		if level_player != null and hud != null:
			var previous_count := int(level_player.get("data_coins"))
			level_player.call("collect_data_coin", 1)
			_check(String(hud.get_node("Panel/Margin/VBox/Coins").text).ends_with(str(previous_count + 1)), "Sector %d HUD updates with Byte's live coin count" % index)
			_check(int(level_player.get("data_coins")) == previous_count + 1, "Sector %d starts with the run-wide coin total" % index)
		if index == 1:
			var platform_probe := PLAYER_SCENE.instantiate() as CharacterBody2D
			platform_probe.name = "PlatformCollisionProbe"
			platform_probe.position = Vector2(1120, 230)
			level.get_node("Actors").add_child(platform_probe)
			await _wait_frames(45)
			_check(platform_probe.is_on_floor() and platform_probe.global_position.y < 360.0, "Sector 1 Byte can land and stand on a raised platform")
		level.queue_free()
		await get_tree().process_frame

	print("PICKUP_POWERUP_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("PICKUP_POWERUP_TEST_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _wait_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().physics_frame


func _inside_damaging_hazard(point: Vector2, environment: Node2D) -> bool:
	for hazard in environment.get_children():
		if hazard.name.begins_with("StoneSpikes") or hazard.name.begins_with("PoisonPool"):
			var shape_node := hazard.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if shape_node != null and shape_node.shape is RectangleShape2D:
				var size := (shape_node.shape as RectangleShape2D).size
				var danger_rect := Rect2(shape_node.global_position - size * 0.5, size)
				if danger_rect.has_point(point):
					return true
		elif hazard.name.begins_with("SwingingBlade"):
			if hazard.global_position.distance_to(point) < 58.0:
				return true
		elif hazard.name.begins_with("FallingBoulder"):
			if hazard.global_position.distance_to(point) < 27.0:
				return true
	return false


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
