extends StaticBody2D
class_name CrumblingPlatform

signal collapsed
signal restored

@export var warning_time: float = 0.85
@export var reset_delay: float = 7.0

@onready var sensor: Area2D = $StandSensor
@onready var solid_shape: CollisionShape2D = $CollisionShape2D
@onready var visuals: Node2D = $Visuals

var _triggered := false
var _saved_modulate := Color.WHITE

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	sensor.collision_layer = 0
	sensor.collision_mask = 1
	sensor.body_entered.connect(_on_stand_sensor_body_entered)
	_saved_modulate = visuals.modulate

func _on_stand_sensor_body_entered(body: Node2D) -> void:
	if _triggered or not body.is_in_group("player"):
		return
	_triggered = true
	_warn_then_collapse()

func _warn_then_collapse() -> void:
	var elapsed := 0.0
	while elapsed < warning_time and is_inside_tree():
		visuals.modulate = Color(1.0, 0.58, 0.58, 1.0) if int(elapsed * 12.0) % 2 == 0 else _saved_modulate
		await get_tree().create_timer(0.08).timeout
		elapsed += 0.08
	if not is_inside_tree():
		return
	visuals.visible = false
	AudioManager.play_sfx("crumble_collapse", self, reset_delay)
	solid_shape.set_deferred("disabled", true)
	collapsed.emit()
	await get_tree().create_timer(reset_delay).timeout
	if not is_inside_tree():
		return
	visuals.visible = true
	visuals.modulate = _saved_modulate
	solid_shape.set_deferred("disabled", false)
	_triggered = false
	restored.emit()
