extends CharacterBody2D
class_name FallingBoulder

@export var gravity: float = 1000.0
@export var reset_delay: float = 1.0
@export var damage: int = 24
@export var detection_radius: float = 136.0

@onready var trigger_area: Area2D = $TriggerArea
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D

var _home_position: Vector2
var _target_player: Node2D
var _falling := false
var _spent := false
var _trigger_blocked := false

func _ready() -> void:
	_home_position = global_position
	collision_layer = 0
	collision_mask = 1
	trigger_area.collision_layer = 0
	trigger_area.collision_mask = 1
	trigger_area.body_entered.connect(_on_trigger_body_entered)
	trigger_area.body_exited.connect(_on_trigger_body_exited)
	var trigger_shape := trigger_area.get_node("CollisionShape2D").shape as CircleShape2D
	trigger_shape.radius = detection_radius

func _physics_process(delta: float) -> void:
	if not _falling or _spent:
		return
	velocity.y += gravity * delta
	move_and_slide()
	if is_instance_valid(_target_player):
		var horizontal_distance := absf(global_position.x - _target_player.global_position.x)
		var vertical_distance := global_position.y - _target_player.global_position.y
		if horizontal_distance <= 24.0 and vertical_distance >= -36.0 and vertical_distance <= 36.0:
			_damage_player(_target_player)
			_impact_and_reset()
			return
	for index in get_slide_collision_count():
		var collider := get_slide_collision(index).get_collider()
		if collider is Node2D and collider.is_in_group("player"):
			_damage_player(collider as Node2D)
		_impact_and_reset()
		return
	if global_position.y > _home_position.y + 520.0:
		_impact_and_reset()

func _on_trigger_body_entered(body: Node2D) -> void:
	if _falling or _spent or _trigger_blocked or not body.is_in_group("player"):
		return
	_target_player = body
	_trigger_blocked = true
	_falling = true

func _on_trigger_body_exited(body: Node2D) -> void:
	if body == _target_player:
		_target_player = null
	if body.is_in_group("player"):
		_trigger_blocked = false

func _damage_player(player: Node2D) -> void:
	if player.has_method("take_damage"):
		player.call("take_damage", damage, global_position, 280.0)

func _impact_and_reset() -> void:
	if _spent:
		return
	_spent = true
	AudioManager.play_sfx("boulder_impact", self, 0.2)
	_falling = false
	_target_player = null
	velocity = Vector2.ZERO
	collision_shape.set_deferred("disabled", true)
	sprite.visible = false
	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return
	global_position = _home_position
	collision_shape.set_deferred("disabled", false)
	sprite.visible = true
	_spent = false
