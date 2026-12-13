extends Area2D

@export var damage: int = 12
@export var speed: float = 260.0
@export var lifetime: float = 5.0
@export var arena_min_x: float = -1000.0
@export var arena_max_x: float = 10000.0
@export var direction: Vector2 = Vector2.LEFT
@export var projectile_kind: String = "orb"

var _life_left: float
var _hit_players: Dictionary = {}
var _visual: Polygon2D


func _ready() -> void:
	add_to_group("boss_projectiles")
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	_life_left = lifetime
	_visual = Polygon2D.new()
	_visual.polygon = PackedVector2Array([-9, -9, 9, -9, 12, 0, 9, 9, -9, 9, -12, 0])
	_visual.color = Color(1.0, 0.18, 0.54) if projectile_kind == "orb" else Color(1.0, 0.65, 0.18)
	_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_visual)
	var collision := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0 if projectile_kind == "orb" else 20.0
	collision.shape = circle
	add_child(collision)
	if projectile_kind == "shockwave":
		_visual.scale = Vector2(1.6, 0.65)
		collision.scale = Vector2(1.7, 0.65)


func _physics_process(delta: float) -> void:
	_life_left -= delta
	position += direction.normalized() * speed * delta
	if _life_left <= 0.0 or global_position.x < arena_min_x or global_position.x > arena_max_x or global_position.y < -80.0 or global_position.y > 500.0:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or _hit_players.has(body.get_instance_id()):
		return
	_hit_players[body.get_instance_id()] = true
	if body.has_method("take_damage"):
		body.take_damage(damage, global_position, 200.0)
	queue_free()
