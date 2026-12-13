extends Area2D

@export var coin_value: int = 1

var collected := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var float_tween := create_tween().set_loops()
	float_tween.tween_property($Visual, "position:y", -5.0, 0.55).set_trans(Tween.TRANS_SINE)
	float_tween.tween_property($Visual, "position:y", 0.0, 0.55).set_trans(Tween.TRANS_SINE)


func _on_body_entered(body: Node2D) -> void:
	if collected or not body.is_in_group("player") or not body.has_method("collect_data_coin"):
		return
	collected = true
	set_deferred("monitoring", false)
	$CollisionShape2D.set_deferred("disabled", true)
	body.collect_data_coin(coin_value)
	var tween := create_tween().set_parallel(true)
	tween.tween_property($Visual, "scale", Vector2(1.7, 1.7), 0.12)
	tween.tween_property($Visual, "modulate:a", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)
