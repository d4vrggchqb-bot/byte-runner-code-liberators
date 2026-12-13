extends Node2D
class_name SwingingBlade

@export var swing_degrees: float = 42.0
@export var swing_rate: float = 1.25
@export var damage: int = 20
@export var contact_cooldown: float = 0.75

@onready var swing_arm: Node2D = $SwingArm
@onready var hit_area: Area2D = $SwingArm/HitArea

var _elapsed := 0.0
var _last_hit_msec: Dictionary = {}

func _ready() -> void:
	hit_area.collision_layer = 0
	hit_area.collision_mask = 1
	hit_area.body_entered.connect(_on_body_entered)
	queue_redraw()

func _physics_process(delta: float) -> void:
	_elapsed += delta
	swing_arm.rotation = sin(_elapsed * swing_rate * TAU) * deg_to_rad(swing_degrees)
	if fposmod(_elapsed, 0.9) < delta:
		AudioManager.play_sfx("blade_move", self, 0.7)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-8, -4, 16, 8), Color("171529"))
	draw_rect(Rect2(-5, -2, 10, 4), Color("b5a9ee"))
	draw_rect(Rect2(-2, 4, 4, 10), Color("28233f"))
	draw_rect(Rect2(-1, 5, 2, 8), Color("aaa6c4"))
	draw_set_transform(Vector2(0, 12), swing_arm.rotation)
	draw_rect(Rect2(-3, 0, 6, 27), Color("171529"))
	draw_rect(Rect2(-1, 2, 2, 22), Color("9c95bd"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-11, 25), Vector2(11, 25), Vector2(8, 39),
		Vector2(2, 46), Vector2(-2, 46), Vector2(-8, 39)
	]), Color("171529"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-8, 27), Vector2(8, 27), Vector2(6, 37),
		Vector2(1, 43), Vector2(-1, 43), Vector2(-6, 37)
	]), Color("d6d3e3"))
	draw_rect(Rect2(-1, 28, 2, 10), Color("f4f1ff"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") or not body.has_method("take_damage"):
		return
	var now := Time.get_ticks_msec()
	var previous := int(_last_hit_msec.get(body.get_instance_id(), -1000000))
	if float(now - previous) < contact_cooldown * 1000.0:
		return
	_last_hit_msec[body.get_instance_id()] = now
	body.call("take_damage", damage, global_position, 230.0, "blade_impact")
