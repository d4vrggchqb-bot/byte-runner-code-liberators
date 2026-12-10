extends CharacterBody2D

signal health_changed(current_health: int, maximum_health: int)
signal player_damaged(amount: int, health_remaining: int)
signal player_died

@export_group("Movement")
@export var move_speed: float = 220.0
@export var jump_velocity: float = -420.0
@export var gravity: float = 980.0
@export_group("Combat")
@export var max_health: int = 100
@export var attack_damage: int = 20
@export var attack_cooldown: float = 0.42
@export var attack_windup: float = 0.14
@export var attack_active_time: float = 0.14
@export var attack_knockback: float = 225.0
@export var hurt_lock_duration: float = 0.28
@export var invulnerability_duration: float = 0.9
@export var damage_knockback: float = 250.0

@onready var visual: Node2D = $Visual
@onready var animated_sprite: AnimatedSprite2D = $Visual/AnimatedSprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var attack_area: Area2D = $AttackArea
@onready var attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D

var current_health: int
var facing_direction: float = 1.0
var is_dead: bool = false
var is_attacking: bool = false
var _attack_active: bool = false
var _attack_cooldown_left: float = 0.0
var _hurt_lock_left: float = 0.0
var _invulnerability_left: float = 0.0
var _knockback_left: float = 0.0
var _hit_targets: Dictionary = {}


func _ready() -> void:
	add_to_group("player")
	current_health = max_health
	collision_layer = 1
	collision_mask = 3
	attack_area.collision_layer = 0
	attack_area.collision_mask = 2
	attack_area.monitoring = false
	attack_shape.disabled = true
	attack_area.body_entered.connect(_on_attack_area_body_entered)
	animated_sprite.play("idle")
	health_changed.emit(current_health, max_health)


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	_hurt_lock_left = maxf(0.0, _hurt_lock_left - delta)
	_invulnerability_left = maxf(0.0, _invulnerability_left - delta)
	_knockback_left = maxf(0.0, _knockback_left - delta)
	visual.modulate.a = 0.45 if _invulnerability_left > 0.0 and int(float(Time.get_ticks_msec()) / 70.0) % 2 == 0 else 1.0

	if not is_on_floor():
		velocity.y += gravity * delta
	else:
		velocity.y = maxf(velocity.y, 0.0)

	var direction := Input.get_axis("move_left", "move_right")
	if _knockback_left > 0.0 or _hurt_lock_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 600.0 * delta)
	else:
		velocity.x = direction * move_speed
	if Input.is_action_just_pressed("jump") and is_on_floor() and _hurt_lock_left <= 0.0:
		velocity.y = jump_velocity
	if Input.is_action_just_pressed("attack"):
		_start_attack()

	move_and_slide()
	if not is_zero_approx(direction) and _knockback_left <= 0.0:
		_set_facing(direction)
	_update_animation()


func take_damage(amount: int, source_position: Vector2 = Vector2.ZERO, knockback_strength: float = -1.0) -> void:
	if is_dead or amount <= 0 or _invulnerability_left > 0.0:
		return
	current_health = maxi(0, current_health - amount)
	health_changed.emit(current_health, max_health)
	player_damaged.emit(amount, current_health)
	if current_health <= 0:
		_die()
		return
	_hurt_lock_left = hurt_lock_duration
	_invulnerability_left = invulnerability_duration
	var strength := damage_knockback if knockback_strength < 0.0 else knockback_strength
	var direction := signf(global_position.x - source_position.x)
	if is_zero_approx(direction):
		direction = -facing_direction
	velocity = Vector2(direction * strength, -strength * 0.32)
	_knockback_left = 0.2
	if animated_sprite.sprite_frames.has_animation("hurt"):
		animated_sprite.play("hurt")


func _set_facing(direction: float) -> void:
	if is_zero_approx(direction):
		return
	facing_direction = signf(direction)
	animated_sprite.flip_h = facing_direction < 0.0
	attack_shape.position.x = absf(attack_shape.position.x) * facing_direction


func _start_attack() -> void:
	if is_dead or is_attacking or _attack_cooldown_left > 0.0 or _hurt_lock_left > 0.0:
		return
	if not animated_sprite.sprite_frames.has_animation("attack"):
		return
	is_attacking = true
	_attack_cooldown_left = attack_cooldown
	_hit_targets.clear()
	animated_sprite.play("attack")
	call_deferred("_run_attack")


func _run_attack() -> void:
	var frames := animated_sprite.sprite_frames.get_frame_count("attack")
	var fps := maxf(animated_sprite.sprite_frames.get_animation_speed("attack"), 1.0)
	var animation_duration := float(frames) / fps
	var windup := minf(attack_windup, animation_duration * 0.7)
	await get_tree().create_timer(windup).timeout
	if is_dead:
		return
	_attack_active = true
	attack_shape.position.x = absf(attack_shape.position.x) * facing_direction
	attack_shape.set_deferred("disabled", false)
	attack_area.set_deferred("monitoring", true)
	await get_tree().physics_frame
	for body in attack_area.get_overlapping_bodies():
		_apply_attack_hit(body)
	await get_tree().create_timer(attack_active_time).timeout
	_attack_active = false
	attack_area.set_deferred("monitoring", false)
	attack_shape.set_deferred("disabled", true)
	var recovery := maxf(0.0, animation_duration - windup - attack_active_time)
	if recovery > 0.0:
		await get_tree().create_timer(recovery).timeout
	is_attacking = false


func _apply_attack_hit(body: Node2D) -> void:
	if not _attack_active or not is_instance_valid(body) or not body.is_in_group("enemies"):
		return
	var instance_id := body.get_instance_id()
	if _hit_targets.has(instance_id):
		return
	_hit_targets[instance_id] = true
	if body.has_method("take_damage"):
		body.take_damage(attack_damage, global_position, attack_knockback)


func _on_attack_area_body_entered(body: Node2D) -> void:
	_apply_attack_hit(body)


func _update_animation() -> void:
	if is_dead:
		return
	if _hurt_lock_left > 0.0 and animated_sprite.sprite_frames.has_animation("hurt"):
		if animated_sprite.animation != "hurt":
			animated_sprite.play("hurt")
	elif is_attacking:
		if animated_sprite.animation != "attack":
			animated_sprite.play("attack")
	elif not is_on_floor() and animated_sprite.sprite_frames.has_animation("jump"):
		if animated_sprite.animation != "jump":
			animated_sprite.play("jump")
	elif absf(velocity.x) > 5.0 and animated_sprite.sprite_frames.has_animation("run"):
		if animated_sprite.animation != "run":
			animated_sprite.play("run")
	else:
		if animated_sprite.animation != "idle":
			animated_sprite.play("idle")


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	is_attacking = false
	_attack_active = false
	remove_from_group("player")
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	attack_area.set_deferred("monitoring", false)
	attack_shape.set_deferred("disabled", true)
	body_shape.set_deferred("disabled", true)
	player_died.emit()
	if animated_sprite.sprite_frames.has_animation("death"):
		animated_sprite.play("death")


