extends Area2D
class_name LevelExit

signal level_completed(level_title: String)

@export var level_title: String = "SECTOR COMPLETE"
@export_file("*.tscn") var next_scene_path: String = ""
@export var auto_advance: bool = true
@export var requires_boss_defeat: bool = false

var activated := false
var completion_overlay: CanvasLayer


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if activated or not body.is_in_group("player"):
		return
	if requires_boss_defeat and not RunProgress.root_virus_defeated:
		return
	activated = true
	level_completed.emit(level_title)
	body.set_physics_process(false)
	if auto_advance and not next_scene_path.is_empty() and ResourceLoader.exists(next_scene_path):
		call_deferred("_advance_to_next_sector")
	else:
		_show_completion_overlay(body)


func _advance_to_next_sector() -> void:
	if not activated or not is_inside_tree():
		return
	var error := get_tree().change_scene_to_file(next_scene_path)
	if error != OK:
		push_error("Could not load next sector '%s' (error %d)" % [next_scene_path, error])
		activated = false
		var player := get_tree().get_first_node_in_group("player")
		if player != null:
			player.set_physics_process(true)


func _show_completion_overlay(player: Node2D) -> void:
	var is_final_victory := requires_boss_defeat
	if is_final_victory:
		RunProgress.complete_run(player)
		set_physics_process(false)
		return
	completion_overlay = CanvasLayer.new()
	completion_overlay.name = "SectorCompletionOverlay"
	completion_overlay.layer = 20
	get_tree().root.add_child(completion_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	completion_overlay.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)
	var label := Label.new()
	label.text = "BYTE RUN COMPLETE" if is_final_victory else level_title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	column.add_child(label)
	var retry := Button.new()
	retry.text = "RETRY SECTOR"
	retry.pressed.connect(get_tree().reload_current_scene)
	column.add_child(retry)
	set_physics_process(false)

