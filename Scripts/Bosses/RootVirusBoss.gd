extends CharacterBody2D

signal health_changed(current_health: int, maximum_health: int)
signal phase_changed(new_phase: int)
signal attack_cue(pattern_name: String, warning_duration: float)
signal boss_defeated
signal defeat_sequence_finished

const PROJECTILE_SCENE: PackedScene = preload("res://Scenes/Bosses/RootVirusProjectile.tscn")

@export var max_health: int = 360
@export var attack_damage: int = 14
@export var gravity: float = 980.0
@export var move_speed: float = 95.0
@export var dash_speed: float = 430.0
@export var transition_invulnerability: float = 0.65
@export var base_telegraph_duration: float = 0.8
@export var auto_start: bool = true

@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Node2D = $Visual
@onready var dash_area: Area2D = $DashHitbox
@onready var dash_shape: CollisionShape2D = $DashHitbox/CollisionShape2D

var current_health: int
var phase: int = 1
var is_defeated := false
var is_invulnerable := false
var attack_warning_left := 0.0
var current_attack_pattern := ""
var arena_min_x := 4010.0
var arena_max_x := 4440.0
var _phase_invulnerability_left := 0.0
var _dash_left := 0.0
var _dash_direction := 1.0
var _movement_target_x := -1.0
var _dash_hit_players: Dictionary = {}
var _ai_running := false


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	current_health = max_health
	collision_layer = 2
	collision_mask = 1
	dash_area.collision_layer = 0
	dash_area.collision_mask = 1
	dash_area.monitoring = false
	dash_shape.disabled = true
	dash_area.body_entered.connect(_on_dash_body_entered)
	health_changed.emit(current_health, max_health)
	if visual.has_method("set_phase"):
		visual.call("set_phase", phase)
	if auto_start:
		_start_ai.call_deferred()


func _physics_process(delta: float) -> void:
	if is_defeated:
		return
	_phase_invulnerability_left = maxf(0.0, _phase_invulnerability_left - delta)
	attack_warning_left = maxf(0.0, attack_warning_left - delta)
	is_invulnerable = _phase_invulnerability_left > 0.0
	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)
	if _dash_left > 0.0:
		_dash_left = maxf(0.0, _dash_left - delta)
		velocity.x = _dash_direction * dash_speed
	elif _movement_target_x >= 0.0:
		var distance_x := _movement_target_x - global_position.x
		velocity.x = signf(distance_x) * move_speed if absf(distance_x) > 8.0 else 0.0
		if is_zero_approx(velocity.x):
			_movement_target_x = -1.0
	else:
		velocity.x = 0.0
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)
	if visual.has_method("set_warning"):
		visual.call("set_warning", attack_warning_left > 0.0, is_invulnerable)


func set_arena_bounds(left_x: float, right_x: float) -> void:
	arena_min_x = left_x
	arena_max_x = right_x
	global_position.x = clampf(global_position.x, arena_min_x, arena_max_x)


func take_damage(amount: int, _source_position: Vector2 = Vector2.ZERO, _knockback_strength: float = 0.0) -> void:
	if is_defeated or is_invulnerable or amount <= 0:
		return
	current_health = maxi(0, current_health - amount)
	AudioManager.play_sfx("boss_damage", self, 0.08)
	health_changed.emit(current_health, max_health)
	if visual.has_method("flash_hurt"):
		visual.call("flash_hurt")
	_update_phase()
	if current_health <= 0:
		_begin_defeat()


func perform_attack(pattern_name: String) -> void:
	if is_defeated or is_invulnerable:
		return
	var warning_duration := base_telegraph_duration if phase == 1 else (base_telegraph_duration * 0.78 if phase == 2 else base_telegraph_duration * 0.56)
	current_attack_pattern = pattern_name
	attack_warning_left = warning_duration
	attack_cue.emit(pattern_name, warning_duration)
	if visual.has_method("set_attack_pattern"):
		visual.call("set_attack_pattern", pattern_name)
	await get_tree().create_timer(warning_duration).timeout
	if is_defeated or is_invulnerable:
		current_attack_pattern = ""
		return
	AudioManager.play_sfx("boss_attack", self, 0.16)
	await _execute_pattern(pattern_name)
	current_attack_pattern = ""


func get_phase_patterns() -> Array[String]:
	match phase:
		1:
			return ["virus_bolt", "shockwave"]
		2:
			return ["double_bolt", "dash_wave", "cross_burst"]
		_:
			return ["radial_burst", "double_bolt", "dash_wave"]


func _start_ai() -> void:
	if _ai_running or is_defeated:
		return
	_ai_running = true
	while not is_defeated:
		var player := _get_player()
		if player == null:
			await get_tree().create_timer(0.3).timeout
			continue
		var destination := clampf(player.global_position.x + (-145.0 if player.global_position.x > global_position.x else 145.0), arena_min_x + 48.0, arena_max_x - 48.0)
		_movement_target_x = destination
		await get_tree().create_timer(0.75 if phase == 1 else 0.58).timeout
		var available_patterns := get_phase_patterns()
		var pattern: String = available_patterns[randi_range(0, available_patterns.size() - 1)]
		await perform_attack(pattern)
		await get_tree().create_timer(0.9 if phase == 1 else (0.6 if phase == 2 else 0.35)).timeout


func _execute_pattern(pattern_name: String) -> void:
	match pattern_name:
		"virus_bolt":
			_fire_aimed_bolt(1.0)
		"double_bolt":
			_fire_aimed_bolt(1.0)
			await get_tree().create_timer(0.22).timeout
			if not is_defeated:
				_fire_aimed_bolt(1.0)
		"shockwave":
			_fire_projectile(Vector2.LEFT, "shockwave", attack_damage)
			_fire_projectile(Vector2.RIGHT, "shockwave", attack_damage)
		"dash_wave":
			var player := _get_player()
			_dash_direction = signf(player.global_position.x - global_position.x) if player != null else 1.0
			if is_zero_approx(_dash_direction):
				_dash_direction = 1.0
			_dash_hit_players.clear()
			_dash_left = 0.42 if phase == 2 else 0.52
			dash_shape.set_deferred("disabled", false)
			dash_area.set_deferred("monitoring", true)
			await get_tree().create_timer(_dash_left).timeout
			_dash_left = 0.0
			dash_area.set_deferred("monitoring", false)
			dash_shape.set_deferred("disabled", true)
		"cross_burst":
			_fire_fan(5, 0.72, attack_damage - 2)
		"radial_burst":
			for index in range(8):
				var angle := TAU * float(index) / 8.0
				_fire_projectile(Vector2(cos(angle), sin(angle)), "orb", attack_damage - 4)
			await get_tree().create_timer(0.18).timeout
			if not is_defeated:
				for index in range(8):
					var angle := TAU * (float(index) + 0.5) / 8.0
					_fire_projectile(Vector2(cos(angle), sin(angle)), "orb", attack_damage - 4)


func _fire_aimed_bolt(speed_scale: float) -> void:
	var player := _get_player()
	if player == null:
		return
	var direction := (player.global_position - global_position).normalized()
	_fire_projectile(direction, "orb", attack_damage, speed_scale)


func _fire_fan(count: int, spread: float, damage: int) -> void:
	var player := _get_player()
	if player == null:
		return
	var base_direction := (player.global_position - global_position).normalized()
	var base_angle := base_direction.angle()
	for index in range(count):
		var offset := lerpf(-spread, spread, float(index) / float(count - 1))
		_fire_projectile(Vector2.from_angle(base_angle + offset), "orb", damage)


func _fire_projectile(direction: Vector2, projectile_kind: String, damage: int, speed_scale: float = 1.0) -> void:
	var projectile := PROJECTILE_SCENE.instantiate() as Area2D
	projectile.set("projectile_kind", projectile_kind)
	projectile.set("damage", damage)
	projectile.set("speed", (285.0 if projectile_kind == "orb" else 220.0) * speed_scale * (1.0 + float(phase - 1) * 0.16))
	projectile.set("arena_min_x", arena_min_x - 70.0)
	projectile.set("arena_max_x", arena_max_x + 70.0)
	projectile.global_position = global_position + direction.normalized() * 38.0
	get_parent().add_child(projectile)
	projectile.set("direction", direction.normalized())


func _on_dash_body_entered(body: Node2D) -> void:
	if _dash_left <= 0.0 or is_defeated or not body.is_in_group("player"):
		return
	var id := body.get_instance_id()
	if _dash_hit_players.has(id):
		return
	_dash_hit_players[id] = true
	if body.has_method("take_damage"):
		body.take_damage(attack_damage + 2, global_position, 260.0)


func _get_player() -> Node2D:
	for node in get_tree().get_nodes_in_group("player"):
		if node is Node2D and not node.get("is_dead"):
			return node as Node2D
	return null


func _update_phase() -> void:
	var next_phase := 1
	if current_health <= int(float(max_health) / 3.0):
		next_phase = 3
	elif current_health <= int(float(max_health) * 2.0 / 3.0):
		next_phase = 2
	if next_phase == phase:
		return
	phase = next_phase
	AudioManager.play_sfx("boss_phase")
	_phase_invulnerability_left = transition_invulnerability
	is_invulnerable = true
	phase_changed.emit(phase)
	if visual.has_method("set_phase"):
		visual.call("set_phase", phase)


func _begin_defeat() -> void:
	if is_defeated:
		return
	is_defeated = true
	AudioManager.play_sfx("boss_defeat")
	_ai_running = false
	_dash_left = 0.0
	current_attack_pattern = ""
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	body_shape.set_deferred("disabled", true)
	dash_area.set_deferred("monitoring", false)
	dash_shape.set_deferred("disabled", true)
	remove_from_group("enemies")
	remove_from_group("bosses")
	for projectile in get_tree().get_nodes_in_group("boss_projectiles"):
		projectile.queue_free()
	if visual.has_method("play_defeat"):
		visual.call("play_defeat")
	boss_defeated.emit()
	_finish_defeat_sequence.call_deferred()


func _finish_defeat_sequence() -> void:
	await get_tree().create_timer(1.8).timeout
	defeat_sequence_finished.emit()
	queue_free()
