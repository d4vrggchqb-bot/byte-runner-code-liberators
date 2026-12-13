extends Control
class_name MainMenu

const UIFactory = preload("res://Scripts/UI/CyberUIFactory.gd")

const SECTOR_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]
const SECTOR_NAMES := ["SECTOR 0  //  THE OUTSKIRTS", "SECTOR 1  //  NEON DISTRICT", "SECTOR 2  //  CORE NETWORK"]
const SECTOR_DETAILS := ["ENTRY LEVEL  ·  Learn the combat basics", "INTERMEDIATE  ·  Platforming and enemy pressure", "ADVANCED  ·  Hazards, quizzes, and Root Virus"]

@export var launch_on_selection := true

var current_view := ""
var selected_sector_path := ""
var selected_sector_index := -1
var buttons_by_id: Dictionary = {}
var setting_values: Dictionary = {}
var _content: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioManager.stop_music()
	_build_backdrop()
	_content = Control.new()
	_content.name = "MenuContent"
	_content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_content)
	_ensure_audio_buses()
	setting_values = GameSettings.get_volume_values()
	_apply_all_volumes()
	show_main()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if current_view != "main":
			show_main()
			get_viewport().set_input_as_handled()


func show_main() -> void:
	_show_panel("main", "BYTE RUNNER:", "CODE LIBERATORS", [
		["play", "PLAY", _open_sector_select],
		["instructions", "INSTRUCTIONS", _open_instructions],
		["settings", "SETTINGS", _open_settings],
		["exit", "EXIT GAME", _exit_game]
	], "A CYBERPUNK PLATFORMER ABOUT CODE, COURAGE, AND LIBERATION")


func _open_sector_select() -> void:
	_show_sector_select()


func _show_sector_select() -> void:
	_clear_content()
	current_view = "sectors"
	var shell := _make_shell()
	var column := _column(shell)
	column.add_child(UIFactory.make_label("CHOOSE YOUR SECTOR", 30, UIFactory.CYAN))
	column.add_child(UIFactory.make_label("Select a starting point. Each selection begins a fresh run.", 16, UIFactory.MUTED))
	for index in range(3):
		var button := UIFactory.make_button(SECTOR_NAMES[index] + "\n" + SECTOR_DETAILS[index])
		button.custom_minimum_size = Vector2(520, 76)
		button.add_theme_font_size_override("font_size", 17)
		button.pressed.connect(_select_sector.bind(index))
		_register_button("sector_%d" % index, button, column)
	var back := UIFactory.make_button("BACK")
	back.custom_minimum_size.x = 180
	back.pressed.connect(show_main)
	_register_button("back", back, column)
	_focus_first()


func _select_sector(index: int) -> void:
	if index < 0 or index >= SECTOR_PATHS.size():
		return
	selected_sector_index = index
	AudioManager.play_sfx("ui_play")
	selected_sector_path = SECTOR_PATHS[index]
	if not launch_on_selection:
		return
	RunProgress.reset_run()
	var error := get_tree().change_scene_to_file(selected_sector_path)
	if error != OK:
		push_error("Could not load selected sector %s (error %d)" % [selected_sector_path, error])


func _open_instructions() -> void:
	_show_instructions()


func _show_instructions() -> void:
	_clear_content()
	current_view = "instructions"
	var shell := _make_shell(Vector2(900, 620))
	var column := _column(shell)
	column.add_child(UIFactory.make_label("FIELD GUIDE", 30, UIFactory.CYAN))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(760, 450)
	var guide_text := "MOVE  A / D\nJUMP  SPACE\nATTACK  J\nPAUSE  ESC\n\nBYTE'S ABILITIES\nRun, jump between platforms, and strike enemies with Byte's close-range attack. Damage triggers brief invulnerability. Power-ups can restore health, improve weapon damage, overclock movement and attacks, or shield Byte temporarily.\n\nDATA COINS & POWER-UPS\nCollect glowing Data Coins throughout each sector. Health Recovery restores health, Weapon Upgrade strengthens attacks, Code Overclock boosts movement and attack speed, and Plasma Shield blocks damage for a limited time.\n\nENEMIES & HAZARDS\nBug Drones rush Byte, Logic Drones attack from range, and Loop Spriters patrol in arcs. Watch for spikes, falling boulders, poison, dart traps, swinging blades, and unstable platforms.\n\nQUIZ ENCOUNTERS\nAnswer four-choice programming and IT questions. Correct answers grant a run reward; incorrect answers show an explanation and let the run continue.\n\nROOT VIRUS\nReach the Sector 2 arena and watch the telegraphs. Root Virus changes attack patterns as its health falls. Dodge projectiles and dash attacks, then finish the fight to complete the run."
	var guide := UIFactory.make_label(guide_text, 17, Color.WHITE)
	guide.custom_minimum_size.x = 760
	scroll.add_child(guide)
	column.add_child(scroll)
	var back := UIFactory.make_button("BACK")
	back.custom_minimum_size.x = 180
	back.pressed.connect(show_main)
	_register_button("back", back, column)
	_focus_first()


func _open_settings() -> void:
	_show_settings()


func _show_settings() -> void:
	_clear_content()
	current_view = "settings"
	var shell := _make_shell(Vector2(760, 610))
	var column := _column(shell)
	column.add_child(UIFactory.make_label("SYSTEM SETTINGS", 30, UIFactory.CYAN))
	_add_volume_slider(column, "master", "MASTER VOLUME")
	_add_volume_slider(column, "music", "MUSIC VOLUME")
	_add_volume_slider(column, "sfx", "SOUND EFFECTS")
	var fullscreen := CheckButton.new()
	fullscreen.text = "FULLSCREEN"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(_set_fullscreen)
	column.add_child(fullscreen)
	column.add_child(UIFactory.make_label("CONTROLS   A/D move  ·  SPACE jump  ·  J attack  ·  ESC pause/back", 16, UIFactory.MUTED))
	var back := UIFactory.make_button("BACK")
	back.custom_minimum_size.x = 180
	back.pressed.connect(show_main)
	_register_button("back", back, column)
	_focus_first()


func _add_volume_slider(parent: VBoxContainer, key: String, title: String) -> void:
	var row := HBoxContainer.new()
	var label := UIFactory.make_label(title, 17, Color.WHITE)
	label.custom_minimum_size.x = 210
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = key.capitalize() + "Volume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = float(setting_values[key])
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(_set_volume.bind(key))
	row.add_child(slider)
	parent.add_child(row)


func _set_volume(value: float, key: String) -> void:
	setting_values[key] = value
	GameSettings.set_volume(key, value)


func _apply_all_volumes() -> void:
	for key in setting_values:
		GameSettings.set_volume(String(key), float(setting_values[key]))


func _set_fullscreen(enabled: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)


func _ensure_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var index := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(index, bus_name)
			AudioServer.set_bus_send(index, "Master")


func _exit_game() -> void:
	get_tree().quit()


func _show_panel(view_name: String, heading: String, subheading: String, entries: Array, tagline: String) -> void:
	_clear_content()
	current_view = view_name
	var shell := _make_shell()
	var column := _column(shell)
	column.add_child(UIFactory.make_label(heading, 44, UIFactory.CYAN))
	column.add_child(UIFactory.make_label(subheading, 28, UIFactory.MAGENTA))
	column.add_child(UIFactory.make_label(tagline, 15, UIFactory.MUTED))
	for entry in entries:
		var button := UIFactory.make_button(String(entry[1]))
		button.pressed.connect(entry[2])
		_register_button(String(entry[0]), button, column)
	_focus_first()


func _make_shell(minimum_size: Vector2 = Vector2(620, 0)) -> PanelContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_content.add_child(center)
	var panel := UIFactory.make_panel()
	panel.custom_minimum_size = minimum_size
	center.add_child(panel)
	return panel


func _column(panel: PanelContainer) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	return column


func _register_button(id: String, button: Button, parent: Control) -> void:
	buttons_by_id[id] = button
	parent.add_child(button)


func _focus_first() -> void:
	for key in buttons_by_id:
		var button := buttons_by_id[key] as Button
		if is_instance_valid(button) and button.is_visible_in_tree():
			button.grab_focus()
			return


func _clear_content() -> void:
	buttons_by_id.clear()
	for child in _content.get_children():
		child.queue_free()


func _build_backdrop() -> void:
	var background := TextureRect.new()
	background.name = "CyberpunkBackdrop"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.texture = load("res://Assets/Backgrounds/Sector_0/bglevel1.jpg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.015, 0.025, 0.08, 0.73)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)
