extends Area2D
class_name StoneSpikes

@export var damage: int = 18

func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)
	queue_redraw()

func _draw() -> void:
	var outline := Color("171529")
	var stone := Color("55566f")
	var light := Color("aaa6c4")
	draw_rect(Rect2(-32, -5, 64, 7), outline)
	draw_rect(Rect2(-30, -4, 60, 4), stone)
	for center_x in [-24.0, -12.0, 0.0, 12.0, 24.0]:
		var spike := PackedVector2Array([
			Vector2(center_x - 7, -3), Vector2(center_x - 1, -23),
			Vector2(center_x + 1, -23), Vector2(center_x + 7, -3)
		])
		draw_colored_polygon(spike, outline)
		draw_colored_polygon(PackedVector2Array([
			Vector2(center_x - 4, -4), Vector2(center_x - 1, -18),
			Vector2(center_x + 1, -18), Vector2(center_x + 4, -4)
		]), stone)
		draw_rect(Rect2(center_x - 1, -20, 2, 4), light)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.call("take_damage", damage, global_position, 190.0, "spike_contact")
