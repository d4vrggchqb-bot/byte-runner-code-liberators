extends Area2D
class_name PoisonDart

@export var speed: float = 310.0
@export var damage: int = 12
@export var lifetime: float = 3.0

var direction := Vector2.LEFT
var _age := 0.0
var _spent := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)

func launch(fire_direction: Vector2) -> void:
	direction = fire_direction.normalized()
	if not direction.is_zero_approx():
		rotation = direction.angle()

func _physics_process(delta: float) -> void:
	if _spent:
		return
	_age += delta
	global_position += direction * speed * delta
	if _age >= lifetime:
		queue_free()

func _draw() -> void:
	draw_rect(Rect2(-9, -3, 15, 6), Color("17211d"))
	draw_rect(Rect2(-7, -2, 11, 4), Color("8de36b"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(5, -5), Vector2(12, 0), Vector2(5, 5)
	]), Color("d3ff8f"))
	draw_rect(Rect2(-7, -1, 7, 2), Color("e8ffbc"))

func _on_body_entered(body: Node2D) -> void:
	if _spent:
		return
	_spent = true
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, 150.0, "dart_impact")
	queue_free()
