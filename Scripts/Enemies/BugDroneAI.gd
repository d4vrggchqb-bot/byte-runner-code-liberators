extends "res://Scripts/Enemies/EnemyBase.gd"

@export var patrol_range: float = 150.0
@export var patrol_speed: float = 48.0
@export var chase_speed: float = 112.0

var _patrol_direction: float = 1.0


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if can_act():
		var player := get_target()
		if player != null:
			var distance := global_position.distance_to(player.global_position)
			var horizontal := player.global_position.x - global_position.x
			set_facing(horizontal)
			if distance <= attack_range:
				velocity.x = 0.0
				request_attack(player)
			else:
				velocity.x = signf(horizontal) * chase_speed
		else:
			var left_edge := home_position.x - patrol_range
			var right_edge := home_position.x + patrol_range
			if global_position.x <= left_edge:
				_patrol_direction = 1.0
			elif global_position.x >= right_edge:
				_patrol_direction = -1.0
			velocity.x = _patrol_direction * patrol_speed
			set_facing(_patrol_direction)
		update_state_animation(not is_zero_approx(velocity.x))
	elif _attack_running:
		velocity.x = 0.0
		update_state_animation(false)
	else:
		update_state_animation(false)
	super._physics_process(delta)
