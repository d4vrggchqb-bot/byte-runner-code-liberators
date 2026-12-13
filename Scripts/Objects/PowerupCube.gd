extends Area2D

enum PowerupType { HEALTH_RECOVERY, WEAPON_UPGRADE, CODE_OVERCLOCK, PLASMA_SHIELD }

const POWERUP_NAMES := ["Health Recovery", "Weapon Upgrade", "Code Overclock", "Plasma Shield"]
const POWERUP_COLORS := [Color(0.25, 1.0, 0.48), Color(1.0, 0.3, 0.28), Color(0.25, 0.85, 1.0), Color(0.75, 0.45, 1.0)]

@export var powerup_type: PowerupType = PowerupType.HEALTH_RECOVERY

var collected := false


func _ready() -> void:
	$Visual/Core.color = POWERUP_COLORS[powerup_type]
	$Visual/Icon.text = ["+", "↑", "»", "◇"][powerup_type]
	body_entered.connect(_on_body_entered)
	var float_tween := create_tween().set_loops()
	float_tween.tween_property($Visual, "position:y", -4.0, 0.45).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property($Visual, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if collected or not body.is_in_group("player") or not body.has_method("apply_powerup"):
		return
	collected = true
	set_deferred("monitoring", false)
	$CollisionShape2D.set_deferred("disabled", true)
	AudioManager.play_sfx("powerup_collect")
	AudioManager.play_sfx(["power_health", "power_weapon", "power_overclock", "power_shield"][powerup_type])
	body.apply_powerup(POWERUP_NAMES[powerup_type], false)
	var tween := create_tween().set_parallel(true)
	tween.tween_property($Visual, "scale", Vector2(1.6, 1.6), 0.12)
	tween.tween_property($Visual, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)
