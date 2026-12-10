extends "res://Scripts/Enemies/EnemyBase.gd"

@export var patrol_radius: Vector2 = Vector2(90.0, 32.0)
@export var patrol_speed: float = 68.0
@export var chase_speed: float = 92.0
@export var hover_frequency: float = 2.4

var _phase: float = 0.0


func _ready() -> void:
	gravity_enabled = false
	super._ready()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_phase += delta * hover_frequency
	if can_act():
		var player := get_target()
		if player != null:
			var offset := player.global_position - global_position
			set_facing(offset.x)
			if offset.length() <= attack_range:
				velocity = Vector2.ZERO
				request_attack(player)
			else:
				var bob := Vector2(0.0, sin(_phase * 1.7) * 12.0)
				velocity = (offset.normalized() * chase_speed) + bob
		else:
			var desired := home_position + Vector2(cos(_phase) * patrol_radius.x, sin(_phase * 1.5) * patrol_radius.y)
			var displacement := desired - global_position
			velocity = displacement.limit_length(patrol_speed)
			set_facing(velocity.x)
		update_state_animation(velocity.length() > 8.0)
	elif _attack_running:
		velocity = Vector2.ZERO
		update_state_animation(false)
	else:
		update_state_animation(false)
	super._physics_process(delta)
