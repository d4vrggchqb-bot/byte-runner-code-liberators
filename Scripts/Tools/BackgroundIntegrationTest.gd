extends Node

var checks := 0
var failures := PackedStringArray()

const LEVELS := [
	["res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn", "res://Assets/Backgrounds/Sector_0/bglevel1.jpg", "Sector 0"],
	["res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn", "res://Assets/Backgrounds/Sector_1/bglevel2.jpg", "Sector 1"],
	["res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn", "res://Assets/Backgrounds/Sector_2/bglevel3.jpg", "Sector 2"]
]

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for entry in LEVELS:
		var packed := load(entry[0]) as PackedScene
		_check(packed != null, "%s scene resource loads" % entry[2])
		if packed == null:
			continue
		var level := packed.instantiate()
		add_child(level)
		await get_tree().process_frame
		var background := level.get_node_or_null("SectorBackground") as CanvasLayer
		_check(background != null, "%s has its own background layer" % entry[2])
		if background != null:
			var texture := background.get("background_texture") as Texture2D
			_check(texture != null and texture.resource_path == entry[1], "%s references the matching sector artwork" % entry[2])
			_check(background.layer == -100, "%s background renders behind gameplay and HUD" % entry[2])
			var image := background.get_node_or_null("BackgroundTexture") as TextureRect
			_check(image != null, "%s background TextureRect is present" % entry[2])
			if image != null:
				_check(image.anchor_left == 0.0 and image.anchor_top == 0.0 and image.anchor_right == 1.0 and image.anchor_bottom == 1.0, "%s background covers the viewport" % entry[2])
				_check(image.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED and image.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s preserves aspect ratio with nearest filtering" % entry[2])
				_check(image.mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s background does not intercept input" % entry[2])
			if texture != null:
				_check(texture.get_width() == 1920 and texture.get_height() == 1080, "%s source is the expected 16:9 image" % entry[2])
				_check(texture.resource_path == entry[1], "%s has the distinct assigned artwork" % entry[2])

		if entry[2] == "Sector 0":
			var camera := level.get_node_or_null("Actors/Byte/Camera2D") as Camera2D
			_check(camera != null, "Sector 0 player camera is preserved")
			_check(level.get_node_or_null("Actors/BugDrone") != null and level.get_node_or_null("Actors/LogicDrone") != null and level.get_node_or_null("Actors/LoopSpriter") != null, "Sector 0 enemy instances are preserved")
			var building_layer := level.get_node("Environment/Buildings") as TileMapLayer
			_check(not building_layer.collision_enabled and building_layer.z_index < 0, "Sector 0 Buildings remain decorative and non-collidable")
			var ground := level.get_node("Environment/Ground") as TileMapLayer
			var used := ground.get_used_rect()
			var tile_size := ground.tile_set.tile_size
			print("SECTOR0_WORLD_BOUNDS: x=%d..%d y=%d..%d" % [used.position.x * tile_size.x, (used.end.x) * tile_size.x, used.position.y * tile_size.y, used.end.y * tile_size.y])
			if camera != null and background != null:
				var background_rect := (background.get_node("BackgroundTexture") as TextureRect).get_global_rect()
				camera.global_position += Vector2(720, 0)
				await get_tree().process_frame
				var moved_rect := (background.get_node("BackgroundTexture") as TextureRect).get_global_rect()
				_check(background_rect == moved_rect, "Sector 0 screen-space background stays gap-free as the camera moves")
		else:
			_check(level.get_node_or_null("Actors/Byte") != null, "%s includes its playable Byte instance" % entry[2])
			_check(level.get_node_or_null("Environment/Ground") is TileMapLayer, "%s creates its terrain from the existing ground tileset" % entry[2])
			var buildings := level.get_node_or_null("Environment/Buildings") as TileMapLayer
			_check(buildings != null and not buildings.collision_enabled, "%s Buildings remain decorative and non-collidable" % entry[2])

		level.queue_free()
		await get_tree().process_frame

	print("BACKGROUND_INTEGRATION_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("BACKGROUND_TEST_FAIL: " + failure)
	await get_tree().create_timer(5.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)

func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures.append(label)
