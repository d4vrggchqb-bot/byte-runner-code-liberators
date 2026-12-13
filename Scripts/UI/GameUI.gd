extends CanvasLayer
class_name GameUI

const UIFactory = preload("res://Scripts/UI/CyberUIFactory.gd")

signal pause_changed(is_paused: bool)
signal game_over_shown
signal victory_shown
signal restart_requested
signal main_menu_requested

const MAIN_MENU_PATH := "res://Scenes/UI/MainMenu.tscn"
const MAIN_CYAN := Color("48f4e5")

@export var perform_scene_transitions := true

var player: Node
var paused_by_menu := false
var game_over_visible := false
var victory_visible := false
var current_sector := 0
var _overlay_root: Control
var _pause_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	var level_root := get_parent()
	if level_root is SectorLevel:
		current_sector = (level_root as SectorLevel).sector_number
	elif get_tree().current_scene != null:
		var scene_path := get_tree().current_scene.scene_file_path
		if scene_path.contains("Sector_2"):
			current_sector = 2
		elif scene_path.contains("Sector_1"):
			current_sector = 1
	AudioManager.play_sector_music(current_sector)
	RunProgress.mark_sector_reached(current_sector)
	RunProgress.final_run_completed.connect(_on_final_run_completed)
	_add_pause_button()
	_bind_player.call_deferred()


func _process(_delta: float) -> void:
	if is_instance_valid(_pause_button):
		_pause_button.visible = not get_tree().paused and not game_over_visible and not victory_visible


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if game_over_visible or victory_visible:
			get_viewport().set_input_as_handled()
			return
		if get_tree().paused and not paused_by_menu:
			return
		toggle_pause()
		get_viewport().set_input_as_handled()


func _bind_player() -> void:
	var local_player: Node = get_parent().get_node_or_null("Actors/Byte") if get_parent() != null else null
	if local_player != null and local_player.has_signal("player_died"):
		player = local_player
		if not player.player_died.is_connected(_on_player_died):
			player.player_died.connect(_on_player_died)
		return
	for node in get_tree().get_nodes_in_group("player"):
		if node.has_signal("player_died"):
			player = node
			if not player.player_died.is_connected(_on_player_died):
				player.player_died.connect(_on_player_died)
			return


func toggle_pause() -> void:
	if game_over_visible or victory_visible:
		return
	if paused_by_menu:
		resume_game()
	else:
		open_pause_menu()


func open_pause_menu() -> void:
	if get_tree().paused or game_over_visible or victory_visible:
		return
	paused_by_menu = true
	AudioManager.play_sfx("game_pause")
	get_tree().paused = true
	pause_changed.emit(true)
	_show_overlay("RUN PAUSED", "SYSTEMS ON HOLD", [
		["resume", "RESUME", resume_game],
		["restart", "RESTART CURRENT SECTOR", restart_current_sector],
		["main_menu", "RETURN TO MAIN MENU", return_to_main_menu]
	])


func resume_game() -> void:
	if not paused_by_menu:
		return
	paused_by_menu = false
	AudioManager.play_sfx("game_resume")
	get_tree().paused = false
	_clear_overlay()
	pause_changed.emit(false)
	Input.flush_buffered_events()


func restart_current_sector() -> void:
	restart_requested.emit()
	get_tree().paused = false
	paused_by_menu = false
	if perform_scene_transitions:
		get_tree().reload_current_scene()


func return_to_main_menu() -> void:
	main_menu_requested.emit()
	get_tree().paused = false
	paused_by_menu = false
	if perform_scene_transitions:
		get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _on_player_died() -> void:
	if game_over_visible or victory_visible:
		return
	game_over_visible = true
	AudioManager.play_sfx("game_over")
	game_over_shown.emit()
	get_tree().paused = true
	var correct := QuizRunState.correct_count()
	var details := "DATA COINS   %d\nSECTOR REACHED   %d\nQUESTIONS CORRECT   %d" % [RunProgress.data_coins, RunProgress.sector_reached, correct]
	_show_overlay("GAME OVER", details, [
		["restart", "RESTART SECTOR", restart_current_sector],
		["main_menu", "RETURN TO MAIN MENU", return_to_main_menu]
	])


func _on_final_run_completed(stats: Dictionary) -> void:
	if victory_visible:
		return
	victory_visible = true
	AudioManager.play_sfx("victory")
	victory_shown.emit()
	get_tree().paused = true
	var details := "TOTAL DATA COINS   %d\nQUESTIONS CORRECT   %d\nFINAL SECTOR   2  //  CORE NETWORK\n\nTHE ROOT VIRUS IS PURGED.\nTHE NETWORK IS FREE." % [int(stats.get("data_coins", 0)), int(stats.get("questions_correct", QuizRunState.correct_count()))]
	_show_overlay("BYTE RUN COMPLETE", details, [
		["main_menu", "RETURN TO MAIN MENU", return_to_main_menu]
	])


func _show_overlay(title: String, details: String, actions: Array) -> void:
	_clear_overlay()
	_overlay_root = Control.new()
	_overlay_root.name = "MenuOverlay"
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay_root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.005, 0.015, 0.04, 0.84)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay_root.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.add_child(center)
	var panel := UIFactory.make_panel()
	panel.custom_minimum_size = Vector2(620, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var heading := UIFactory.make_label(title, 34, MAIN_CYAN)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var summary := UIFactory.make_label(details, 19, Color.WHITE)
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(summary)
	for action in actions:
		var button := UIFactory.make_button(String(action[1]))
		button.name = String(action[0]).capitalize()
		button.pressed.connect(action[2])
		column.add_child(button)
		if column.get_child_count() == 3:
			button.grab_focus()


func _clear_overlay() -> void:
	if is_instance_valid(_overlay_root):
		_overlay_root.queue_free()
	_overlay_root = null


func _add_pause_button() -> void:
	_pause_button = UIFactory.make_button("Ⅱ  PAUSE")
	_pause_button.name = "PauseButton"
	_pause_button.custom_minimum_size = Vector2(150, 46)
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -170.0
	_pause_button.offset_right = -20.0
	_pause_button.offset_top = 20.0
	_pause_button.offset_bottom = 66.0
	_pause_button.pressed.connect(open_pause_menu)
	add_child(_pause_button)
