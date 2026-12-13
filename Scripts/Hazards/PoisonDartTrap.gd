extends Node2D
class_name PoisonDartTrap

signal projectile_fired(projectile: Area2D)

const DART_SCENE: PackedScene = preload("res://Scenes/Hazards/PoisonDart.tscn")

@export var detection_radius: float = 230.0
@export var shot_cooldown: float = 1.8
@export var initial_delay: float = 0.35
@export var muzzle_direction: Vector2 = Vector2.LEFT

@onready var detection_area: Area2D = $DetectionArea

var _target: Node2D
var _cooldown_left := 0.0

func _ready() -> void:
	detection_area.collision_layer = 0
	detection_area.collision_mask = 1
	detection_area.body_entered.connect(_on_detection_body_entered)
	detection_area.body_exited.connect(_on_detection_body_exited)
	var circle := detection_area.get_node("CollisionShape2D").shape as CircleShape2D
	circle.radius = detection_radius
	_cooldown_left = initial_delay
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(_target):
		_target = null
		for body in detection_area.get_overlapping_bodies():
			if body.is_in_group("player"):
				_target = body
				break
	if not is_instance_valid(_target):
		return
	_cooldown_left -= delta
	if _cooldown_left <= 0.0:
		_fire_at_target()
		_cooldown_left = shot_cooldown

func _draw() -> void:
	draw_rect(Rect2(-20, -18, 40, 26), Color("171529"))
	draw_rect(Rect2(-17, -15, 34, 20), Color("394052"))
	draw_rect(Rect2(-13, -12, 7, 5), Color("98a4bc"))
	draw_rect(Rect2(6, -11, 7, 5), Color("98a4bc"))
	draw_rect(Rect2(-8, -7, 16, 9), Color("26302f"))
	draw_rect(Rect2(-4, -5, 8, 5), Color("55ba66"))
	draw_set_transform(Vector2(0, -16), muzzle_direction.angle(), Vector2.ONE)
	draw_rect(Rect2(15, -5, 15, 10), Color("171529"))
	draw_rect(Rect2(17, -3, 12, 6), Color("6b7882"))
	draw_rect(Rect2(25, -2, 5, 4), Color("b7e87c"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_detection_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_target = body

func _on_detection_body_exited(body: Node2D) -> void:
	if body == _target:
		_target = null

func _fire_at_target() -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		_target = null
		return
	AudioManager.play_sfx("dart_fire", self, shot_cooldown * 0.8)
	var direction := (_target.global_position - global_position).normalized()
	if direction.is_zero_approx():
		direction = muzzle_direction.normalized()
	var projectile = DART_SCENE.instantiate()
	get_tree().current_scene.add_child(projectile)
	projectile.global_position = global_position + muzzle_direction.normalized() * 30.0 + Vector2(0, -16)
	projectile.call("launch", direction)
	projectile_fired.emit(projectile)
