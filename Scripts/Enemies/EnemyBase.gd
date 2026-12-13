class_name EnemyBase
extends CharacterBody2D

signal enemy_damaged(enemy: EnemyBase, amount: int, health_remaining: int)
signal enemy_died(enemy: EnemyBase)

@export_group("Health")
@export var max_health: int = 40
@export_group("Senses")
@export var detection_radius: float = 220.0
@export var aggro_drop_range: float = 360.0
@export_group("Attack")
@export var attack_damage: int = 10
@export var attack_range: float = 58.0
@export var attack_cooldown: float = 1.2
@export var attack_windup: float = 0.22
@export var attack_active_time: float = 0.12
@export var attack_knockback: float = 190.0
@export var attack_hitbox_size: Vector2 = Vector2(64.0, 42.0)
@export var attack_area_offset: float = 32.0
@export_group("Physics")
@export var gravity_enabled: bool = true
@export var gravity: float = 980.0
@export var knockback_drag: float = 900.0

@onready var animated_sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var detection_area: Area2D = $DetectionArea
@onready var detection_shape: CollisionShape2D = $DetectionArea/CollisionShape2D
@onready var attack_area: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D

var current_health: int
var is_dead: bool = false
var target: Node2D
var home_position: Vector2
var facing_direction: float = 1.0
var _attack_cooldown_left: float = 0.0
var _hurt_lock_left: float = 0.0
var _knockback_left: float = 0.0
var _attack_running: bool = false
var _attack_hit_active: bool = false
var _attack_struck: Dictionary = {}


func _ready() -> void:
	add_to_group("enemies")
	current_health = max_health
	home_position = global_position
	collision_layer = 2
	collision_mask = 1
	detection_area.collision_layer = 0
	detection_area.collision_mask = 1
	attack_area.collision_layer = 0
	attack_area.collision_mask = 1
	attack_area.monitoring = false
	if detection_shape.shape is CircleShape2D:
		var circle := detection_shape.shape.duplicate() as CircleShape2D
		circle.radius = detection_radius
		detection_shape.shape = circle
	if attack_shape.shape is RectangleShape2D:
		var rectangle := attack_shape.shape.duplicate() as RectangleShape2D
		rectangle.size = attack_hitbox_size
		attack_shape.shape = rectangle
	attack_shape.disabled = true
	detection_area.body_entered.connect(_on_detection_body_entered)
	attack_area.body_entered.connect(_on_attack_body_entered)
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("idle"):
		animated_sprite.play("idle")


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	_hurt_lock_left = maxf(0.0, _hurt_lock_left - delta)
	_knockback_left = maxf(0.0, _knockback_left - delta)
	if gravity_enabled and not is_on_floor():
		velocity.y += gravity * delta
	elif gravity_enabled:
		velocity.y = maxf(velocity.y, 0.0)
	if _knockback_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, knockback_drag * delta)
	move_and_slide()


func can_act() -> bool:
	return not is_dead and not _attack_running and _hurt_lock_left <= 0.0 and _knockback_left <= 0.0


func get_target() -> Node2D:
	if not is_instance_valid(target) or target.is_queued_for_deletion():
		target = null
		return null
	if global_position.distance_to(target.global_position) > aggro_drop_range:
		target = null
		return null
	return target


func set_facing(direction: float) -> void:
	if is_zero_approx(direction):
		return
	facing_direction = signf(direction)
	animated_sprite.flip_h = facing_direction < 0.0
	attack_shape.position.x = attack_area_offset * facing_direction


func update_state_animation(moving: bool) -> void:
	if is_dead or animated_sprite.sprite_frames == null:
		return
	if _attack_running and animated_sprite.sprite_frames.has_animation("attack"):
		_play_animation("attack")
	elif _hurt_lock_left > 0.0 and animated_sprite.sprite_frames.has_animation("hurt"):
		_play_animation("hurt")
	elif not is_on_floor() and animated_sprite.sprite_frames.has_animation("jump"):
		_play_animation("jump")
	elif moving and animated_sprite.sprite_frames.has_animation("run"):
		_play_animation("run")
	else:
		_play_animation("idle")


func request_attack(victim: Node2D) -> void:
	if is_dead or _attack_running or _attack_cooldown_left > 0.0 or not is_instance_valid(victim):
		return
	_attack_running = true
	_attack_cooldown_left = attack_cooldown
	var script_path: String = get_script().resource_path if get_script() != null else ""
	var attack_sound := "bug_attack" if script_path.contains("BugDroneAI") else ("logic_attack" if script_path.contains("LogicDroneAI") else "loop_attack")
	AudioManager.play_sfx(attack_sound, self, attack_cooldown * 0.8)
	set_facing(victim.global_position.x - global_position.x)
	call_deferred("_run_attack", victim)


func _run_attack(victim: Node2D) -> void:
	if is_dead:
		_attack_running = false
		return
	_play_animation("attack")
	velocity.x = 0.0
	var frames := 1
	var fps := 8.0
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("attack"):
		frames = animated_sprite.sprite_frames.get_frame_count("attack")
		fps = maxf(animated_sprite.sprite_frames.get_animation_speed("attack"), 1.0)
	var animation_duration := float(frames) / fps
	var windup := minf(attack_windup, animation_duration * 0.75)
	await get_tree().create_timer(windup).timeout
	if is_dead:
		return
	if not is_instance_valid(victim) or victim.is_queued_for_deletion():
		victim = null
	attack_shape.position.x = attack_area_offset * facing_direction
	_attack_struck.clear()
	_attack_hit_active = true
	attack_shape.set_deferred("disabled", false)
	attack_area.set_deferred("monitoring", true)
	await get_tree().create_timer(attack_active_time).timeout
	if is_dead:
		return
	for body in attack_area.get_overlapping_bodies():
		_apply_enemy_attack_hit(body)
	_attack_hit_active = false
	attack_area.set_deferred("monitoring", false)
	attack_shape.set_deferred("disabled", true)
	var recovery := maxf(0.0, animation_duration - windup - attack_active_time)
	if recovery > 0.0:
		await get_tree().create_timer(recovery).timeout
	_attack_running = false


func take_damage(amount: int, source_position: Vector2 = Vector2.ZERO, knockback_strength: float = 0.0) -> void:
	if is_dead or amount <= 0 or _hurt_lock_left > 0.0:
		return
	current_health = maxi(0, current_health - amount)
	AudioManager.play_sfx("enemy_hit", self, 0.08)
	enemy_damaged.emit(self, amount, current_health)
	if current_health <= 0:
		_die()
		return
	_hurt_lock_left = 0.24
	if knockback_strength > 0.0:
		apply_knockback(source_position, knockback_strength)
	_play_animation("hurt")


func apply_knockback(source_position: Vector2, strength: float) -> void:
	var direction := signf(global_position.x - source_position.x)
	if is_zero_approx(direction):
		direction = facing_direction
	velocity.x = direction * strength
	velocity.y = -strength * 0.28
	_knockback_left = 0.16


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	AudioManager.play_sfx("enemy_death")
	_attack_running = false
	_attack_hit_active = false
	velocity = Vector2.ZERO
	target = null
	collision_layer = 0
	collision_mask = 0
	detection_area.set_deferred("monitoring", false)
	attack_area.set_deferred("monitoring", false)
	body_shape.set_deferred("disabled", true)
	attack_shape.set_deferred("disabled", true)
	remove_from_group("enemies")
	enemy_died.emit(self)
	_play_animation("death")
	var duration := 0.2
	if animated_sprite.sprite_frames != null and animated_sprite.sprite_frames.has_animation("death"):
		var fps := maxf(animated_sprite.sprite_frames.get_animation_speed("death"), 1.0)
		duration = float(animated_sprite.sprite_frames.get_frame_count("death")) / fps
	await get_tree().create_timer(duration + 0.08).timeout
	queue_free()


func _on_detection_body_entered(body: Node2D) -> void:
	if is_dead or not body.is_in_group("player"):
		return
	if global_position.distance_to(body.global_position) <= detection_radius:
		target = body


func _on_attack_body_entered(body: Node2D) -> void:
	_apply_enemy_attack_hit(body)


func _apply_enemy_attack_hit(body: Node2D) -> void:
	if not _attack_hit_active or not is_instance_valid(body) or not body.is_in_group("player"):
		return
	var instance_id := body.get_instance_id()
	if _attack_struck.has(instance_id):
		return
	_attack_struck[instance_id] = true
	if body.has_method("take_damage"):
		body.take_damage(attack_damage, global_position, attack_knockback)


func _play_animation(animation_name: String) -> void:
	if animated_sprite.sprite_frames == null or not animated_sprite.sprite_frames.has_animation(animation_name):
		return
	if animated_sprite.animation != animation_name or not animated_sprite.is_playing():
		animated_sprite.play(animation_name)





