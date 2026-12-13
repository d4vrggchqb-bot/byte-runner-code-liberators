extends Area2D

signal quiz_requested(encounter: Area2D)

var triggered := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if triggered or not body.is_in_group("player") or body.get("is_dead") == true:
		return
	triggered = true
	quiz_requested.emit(self)
