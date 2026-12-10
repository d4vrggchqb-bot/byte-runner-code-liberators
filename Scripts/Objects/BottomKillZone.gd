extends Area2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player") and not body.is_in_group("enemies"):
		return
	var current_health: Variant = body.get("current_health")
	if current_health != null and int(current_health) > 0:
		body.set("current_health", 0)
		if body.has_signal("health_changed"):
			body.emit_signal("health_changed", 0, int(body.get("max_health")))
	if body.has_method("_die"):
		body.call("_die")
	elif body.has_method("take_damage"):
		body.call("take_damage", 999999, global_position, 0.0)
