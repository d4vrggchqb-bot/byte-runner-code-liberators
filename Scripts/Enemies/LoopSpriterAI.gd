extends "res://Scripts/Enemies/EnemyBase.gd"

@export var orbit_radius: Vector2 = Vector2(115.0, 62.0)
@export var orbit_speed: float = 82.0
@export var chase_speed: float = 105.0
@export var dash_speed: float = 250.0
@export var dash_interval: float = 2.4
@export var dash_duration: float = 0.28

var _phase: float = 0.0
var _dash_cooldown_left: float = 0.0
var _dash_left: float = 0.0
var _dash_velocity: Vector2 = Vector2.ZERO


func _ready() -> void:
	gravity_enabled = false
	super._ready()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_phase += delta * 1.8
	_dash_cooldown_left = maxf(0.0, _dash_cooldown_left - delta)
	_dash_left = maxf(0.0, _dash_left - delta)
	if can_act():
		var player := get_target()
		if player != null:
			var offset := player.global_position - global_position
			set_facing(offset.x)
			if offset.length() <= attack_range:
				velocity = Vector2.ZERO
				request_attack(player)
			elif _dash_left > 0.0:
				velocity = _dash_velocity
			else:
				velocity = offset.normalized() * chase_speed
				if _dash_cooldown_left <= 0.0:
					_dash_velocity = offset.normalized() * dash_speed
					_dash_left = dash_duration
					_dash_cooldown_left = dash_interval
		else:
			var desired := home_position + Vector2(cos(_phase) * orbit_radius.x, sin(_phase * 1.3) * orbit_radius.y)
			velocity = (desired - global_position).limit_length(orbit_speed)
			set_facing(velocity.x)
		update_state_animation(false)
	elif _attack_running:
		velocity = Vector2.ZERO
		update_state_animation(false)
	else:
		update_state_animation(false)
	super._physics_process(delta)
