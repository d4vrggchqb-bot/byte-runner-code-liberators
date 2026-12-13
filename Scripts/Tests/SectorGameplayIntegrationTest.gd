extends Node

var checks := 0
var failures := PackedStringArray()

const LEVEL_PATHS := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	for index in range(LEVEL_PATHS.size()):
		var scene := load(LEVEL_PATHS[index]) as PackedScene
		_check(scene != null, "Sector %d scene resource loads" % index)
		if scene == null:
			continue
		var level := scene.instantiate()
		add_child(level)
		await get_tree().process_frame
		if index == 0:
			_check(level.get_node_or_null("Actors/Byte") != null, "Sector 0 keeps its existing player")
			_check(level.get_node_or_null("Environment/Ground") != null, "Sector 0 keeps its existing ground TileMap")
			_check(level.get_node_or_null("Environment/Buildings") != null, "Sector 0 keeps its decorative buildings layer")
			_check(level.get_node_or_null("Environment/FallingBoulder") != null and level.get_node_or_null("Environment/PoisonDartTrap") != null, "Sector 0 keeps its existing hazards")
		else:
			await _wait_physics_frames(5)
			var player := level.get_node_or_null("Actors/Byte") as CharacterBody2D
			var ground := level.get_node_or_null("Environment/Ground") as TileMapLayer
			var camera := level.get_node_or_null("Actors/Byte/Camera2D") as Camera2D
			var background := level.get_node_or_null("SectorBackground") as CanvasLayer
			_check(player != null, "Sector %d spawns Byte" % index)
			_check(ground != null and ground.get_used_cells().size() > 100, "Sector %d builds collidable terrain from the project tileset" % index)
			_check(camera != null and camera.limit_right > 2500, "Sector %d follows Byte across the level bounds" % index)
			_check(player != null and player.is_on_floor(), "Sector %d spawn lands on solid terrain" % index)
			_check(level.get_node_or_null("SpawnPoints/ByteSpawn") != null, "Sector %d has a player spawn marker" % index)
			var expected_background := "res://Assets/Backgrounds/Sector_%d/bglevel%d.jpg" % [index, index + 1]
			_check(background != null and background.layer == -100, "Sector %d draws its background behind gameplay" % index)
			if background != null:
				var background_image := background.get_node_or_null("BackgroundTexture") as TextureRect
				var background_texture := background.get("background_texture") as Texture2D
				_check(background_texture != null and background_texture.resource_path == expected_background, "Sector %d uses its own background artwork" % index)
				_check(background_image != null and background_image.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and background_image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED, "Sector %d background covers the viewport with nearest filtering" % index)
				if background_image != null and camera != null:
					var initial_rect := background_image.get_global_rect()
					camera.global_position += Vector2(480, 0)
					await get_tree().process_frame
					_check(background_image.get_global_rect() == initial_rect, "Sector %d background remains gap-free as the camera moves" % index)
					camera.global_position -= Vector2(480, 0)
			var enemies := get_tree().get_nodes_in_group("enemies")
			_check(enemies.size() >= (4 if index == 1 else 6), "Sector %d contains its planned enemy group" % index)
			var exit_gate := level.get_node_or_null("Environment/LevelExit") as Area2D
			_check(exit_gate != null, "Sector %d has an exit trigger" % index)
			if exit_gate != null and player != null:
				if index == 1:
					_check(ResourceLoader.exists(String(exit_gate.get("next_scene_path"))), "Sector 1 exit links to a loadable Sector 2 scene")
				exit_gate.set("auto_advance", false)
				var completed := [false]
				exit_gate.connect("level_completed", func(_title: String) -> void: completed[0] = true)
				exit_gate.call("_on_body_entered", player)
				if index == 2:
					_check(exit_gate.get("requires_boss_defeat") and not completed[0] and not exit_gate.get("activated"), "Sector 2 final exit remains locked until the Root Virus fight is won")
					_check(exit_gate.get("completion_overlay") == null, "Locked Sector 2 exit does not show a premature completion screen")
				else:
					_check(completed[0] and exit_gate.get("activated"), "Sector %d exit activates for Byte" % index)
			var buildings := level.get_node_or_null("Environment/Buildings") as TileMapLayer
			_check(buildings != null and not buildings.collision_enabled, "Sector %d buildings remain decorative" % index)
			var hazards := 0
			for child in (level.get_node("Environment") as Node2D).get_children():
				if child.name.begins_with("FallingBoulder") or child.name.begins_with("CrumblingPlatform") or child.name.begins_with("StoneSpikes") or child.name.begins_with("PoisonPool") or child.name.begins_with("SwingingBlade") or child.name.begins_with("PoisonDartTrap"):
					hazards += 1
			_check(hazards >= (6 if index == 1 else 10), "Sector %d contains its planned hazard set" % index)
		level.queue_free()
		await get_tree().process_frame

	print("SECTOR_GAMEPLAY_INTEGRATION_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("SECTOR_GAMEPLAY_TEST_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _wait_physics_frames(count: int) -> void:
	for _index in range(count):
		await get_tree().physics_frame


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
		push_error("FAIL: " + label)
	else:
		print("PASS: " + label)

