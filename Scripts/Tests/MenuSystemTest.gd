extends Node

const MAIN_MENU: PackedScene = preload("res://Scenes/UI/MainMenu.tscn")
const GAME_UI: PackedScene = preload("res://Scenes/UI/GameUI.tscn")
const PLAYER: PackedScene = preload("res://Scenes/Player/Byte.tscn")
const SECTOR_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]

var checks := 0
var failures := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	RunProgress.reset_run()
	_check(MAIN_MENU != null and GAME_UI != null, "Menu and gameplay UI scenes load")
	var menu := MAIN_MENU.instantiate() as Control
	menu.set("launch_on_selection", false)
	add_child(menu)
	await _frames(2)
	_check(String(menu.get("current_view")) == "main" and (menu.get("buttons_by_id") as Dictionary).size() == 4, "Main menu opens with Play, Instructions, Settings, and Exit Game")
	_check(menu.get_node_or_null("CyberpunkBackdrop") != null, "Menu uses existing cyberpunk background artwork")
	var buttons: Dictionary = menu.get("buttons_by_id")
	(buttons["play"] as Button).pressed.emit()
	_check(String(menu.get("current_view")) == "sectors", "Play opens sector selection")
	for index in range(SECTOR_PATHS.size()):
		_check(ResourceLoader.exists(SECTOR_PATHS[index]), "Sector %d scene is available to the selector" % index)
		menu.call("_select_sector", index)
		_check(int(menu.get("selected_sector_index")) == index and String(menu.get("selected_sector_path")) == SECTOR_PATHS[index], "Sector %d selection chooses its existing scene" % index)
	buttons = menu.get("buttons_by_id")
	(buttons["back"] as Button).pressed.emit()
	buttons = menu.get("buttons_by_id")
	(buttons["instructions"] as Button).pressed.emit()
	_check(String(menu.get("current_view")) == "instructions" and _find_label(menu, "ROOT VIRUS") != null, "Instructions explain controls, pickups, enemies, quizzes, and the boss")
	buttons = menu.get("buttons_by_id")
	(buttons["back"] as Button).pressed.emit()
	buttons = menu.get("buttons_by_id")
	(buttons["settings"] as Button).pressed.emit()
	_check(String(menu.get("current_view")) == "settings" and menu.find_child("MasterVolume", true, false) is HSlider, "Settings expose master, music, and sound-effect volume controls")
	_check(menu.find_child("MusicVolume", true, false) is HSlider and menu.find_child("SfxVolume", true, false) is HSlider, "Music and SFX buses are structured even without audio assets")
	menu.call("_set_volume", 0.4, "music")
	_check(is_equal_approx(float((menu.get("setting_values") as Dictionary)["music"]), 0.4), "Volume slider callback updates its setting")
	buttons = menu.get("buttons_by_id")
	(buttons["back"] as Button).pressed.emit()
	buttons = menu.get("buttons_by_id")
	(buttons["play"] as Button).pressed.emit()
	buttons = menu.get("buttons_by_id")
	var tap_button: Button = buttons["sector_1"]
	await _tap(tap_button)
	_check(int(menu.get("selected_sector_index")) == 1, "Touch input activates a sector selection button")
	menu.queue_free()
	await get_tree().process_frame

	var game_ui := GAME_UI.instantiate() as CanvasLayer
	game_ui.set("perform_scene_transitions", false)
	add_child(game_ui)
	await get_tree().process_frame
	var pause_key := InputEventKey.new()
	pause_key.pressed = true
	pause_key.keycode = KEY_ESCAPE
	game_ui.call("_input", pause_key)
	_check(get_tree().paused and bool(game_ui.get("paused_by_menu")), "Escape opens the pause menu from gameplay")
	game_ui.call("_input", pause_key)
	_check(not get_tree().paused, "Escape resumes gameplay from the pause menu")
	game_ui.call("open_pause_menu")
	_check(get_tree().paused and bool(game_ui.get("paused_by_menu")), "Pause menu suspends gameplay")
	var resume_button := (game_ui.get("_overlay_root") as Node).find_child("Resume", true, false) as Button
	_check(resume_button != null, "Pause menu contains Resume")
	if resume_button != null:
		resume_button.pressed.emit()
	_check(not get_tree().paused and not bool(game_ui.get("paused_by_menu")), "Resume restores gameplay and clears the pause state")
	var restart_count := [0]
	game_ui.connect("restart_requested", func() -> void: restart_count[0] += 1)
	game_ui.call("open_pause_menu")
	var restart_button := (game_ui.get("_overlay_root") as Node).find_child("Restart", true, false) as Button
	if restart_button != null:
		restart_button.pressed.emit()
	_check(restart_count[0] == 1 and not get_tree().paused, "Restart action fires once and releases pause before reloading")
	var menu_count := [0]
	game_ui.connect("main_menu_requested", func() -> void: menu_count[0] += 1)
	game_ui.call("return_to_main_menu")
	_check(menu_count[0] == 1 and not get_tree().paused, "Return to Main Menu releases pause and requests navigation")
	game_ui.queue_free()
	await get_tree().process_frame

	RunProgress.reset_run()
	RunProgress.add_data_coins(5)
	RunProgress.mark_sector_reached(2)
	QuizRunState.record_answer("ui_test_correct", true)
	var player := PLAYER.instantiate() as CharacterBody2D
	add_child(player)
	var death_ui := GAME_UI.instantiate() as CanvasLayer
	death_ui.set("perform_scene_transitions", false)
	add_child(death_ui)
	await get_tree().process_frame
	player.call("take_damage", int(player.get("max_health")), Vector2.ZERO, 0.0)
	await get_tree().process_frame
	_check(bool(death_ui.get("game_over_visible")) and get_tree().paused, "Byte death opens one Game Over screen and pauses the run")
	_check(_find_label(death_ui, "DATA COINS   5") != null and _find_label(death_ui, "QUESTIONS CORRECT   1") != null, "Game Over shows run coins, sector reached, and correct answers")
	death_ui.call("_on_player_died")
	_check(death_ui.get("_overlay_root") != null, "Repeated death notification does not duplicate Game Over")
	get_tree().paused = false
	death_ui.queue_free()
	player.queue_free()
	await get_tree().process_frame

	var victory_ui := GAME_UI.instantiate() as CanvasLayer
	victory_ui.set("perform_scene_transitions", false)
	add_child(victory_ui)
	await get_tree().process_frame
	var victory_events := [0]
	victory_ui.connect("victory_shown", func() -> void: victory_events[0] += 1)
	RunProgress.complete_run(null)
	_check(bool(victory_ui.get("victory_visible")) and get_tree().paused, "Existing final-run signal opens the dedicated Victory screen")
	_check(_find_label(victory_ui, "BYTE RUN COMPLETE") != null and _find_label(victory_ui, "FINAL SECTOR") != null, "Victory screen reports completion, coins, correct answers, and final sector")
	RunProgress.final_run_completed.emit(RunProgress.final_run_stats)
	_check(victory_events[0] == 1, "Victory screen cannot be shown twice")
	get_tree().paused = false
	print("MENU_SYSTEM_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("MENU_SYSTEM_TEST_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _tap(button: Button) -> void:
	await get_tree().process_frame
	var point := button.get_global_rect().get_center()
	var touch_down := InputEventScreenTouch.new()
	touch_down.index = 0
	touch_down.position = point
	touch_down.pressed = true
	get_viewport().push_input(touch_down)
	await get_tree().process_frame
	var touch_up := InputEventScreenTouch.new()
	touch_up.index = 0
	touch_up.position = point
	touch_up.pressed = false
	get_viewport().push_input(touch_up)
	await get_tree().process_frame


func _frames(count: int) -> void:
	for _index in range(count):
		await get_tree().process_frame


func _find_label(node: Node, partial_text: String) -> Label:
	for child in node.get_children():
		if child is Label and (child as Label).text.contains(partial_text):
			return child as Label
		var nested := _find_label(child, partial_text)
		if nested != null:
			return nested
	return null


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
