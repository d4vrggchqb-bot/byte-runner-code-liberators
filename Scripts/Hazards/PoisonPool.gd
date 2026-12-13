extends Area2D
class_name PoisonPool

@export var damage: int = 7
@export var damage_interval: float = 1.15

var _contacting_players: Dictionary = {}
var _tick_left: float = 0.0

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if _contacting_players.is_empty():
		_tick_left = 0.0
		return
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left = damage_interval
	for body in _contacting_players.values():
		if is_instance_valid(body) and body.has_method("take_damage"):
			body.call("take_damage", damage, global_position, 0.0, "poison_damage")

func _draw() -> void:
	draw_rect(Rect2(-39, -4, 78, 12), Color("171529"))
	draw_rect(Rect2(-36, -3, 72, 8), Color("164c43"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-34, -3), Vector2(-25, -8), Vector2(-12, -6), Vector2(-3, -10),
		Vector2(12, -7), Vector2(25, -9), Vector2(36, -3), Vector2(29, 3),
		Vector2(-27, 3)
	]), Color("39b76b"))
	draw_rect(Rect2(-23, -7, 8, 2), Color("a8f47b"))
	draw_rect(Rect2(5, -9, 7, 2), Color("a8f47b"))
	draw_rect(Rect2(23, -6, 5, 2), Color("68df81"))
	draw_rect(Rect2(-8, -2, 5, 2), Color("c4ff87"))

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	_contacting_players[body.get_instance_id()] = body
	if body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, 0.0, "poison_damage")
	_tick_left = damage_interval

func _on_body_exited(body: Node2D) -> void:
	_contacting_players.erase(body.get_instance_id())
