extends Node

const LEVEL_SCENE: PackedScene = preload("res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn")
const PLAYER_HALF_HEIGHT := 22.0
const LOWER_GROUND_ROW := 25

var _failures := 0
var _platform_landings := 0
var _platform_runs := 0
var _successful_walk_checks := 0
var _successful_jumps := 0
var _slope_landings := 0
var _death_events := 0
var _game_over_events := 0
var _game_over_overlay_checks := 0


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var level := LEVEL_SCENE.instantiate()
	add_child(level)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_disable_quiz_encounters(level)
	await _physics_frames(20)
	var ground := level.get_node("Environment/Ground") as TileMapLayer
	var byte := level.get_node("Actors/Byte") as CharacterBody2D
	var game_ui := level.get_node("GameUI") as GameUI
	process_mode = Node.PROCESS_MODE_ALWAYS
	game_ui.perform_scene_transitions = false
	game_ui.game_over_shown.connect(func(): _game_over_events += 1)
	byte.player_died.connect(func(): _death_events += 1)
	var tile_set := ground.tile_set
	var source := tile_set.get_source(0) as TileSetAtlasSource
	var used := ground.get_used_rect()
	_check(ground.collision_enabled, "Ground TileMapLayer collision is enabled")
	_check(tile_set.get_physics_layer_collision_layer(0) & byte.collision_mask != 0, "Byte collision mask includes terrain physics layer")
	var terrain_collision_gaps := 0
	for y in range(used.position.y, LOWER_GROUND_ROW):
		for x in range(used.position.x, used.end.x):
			var cell := Vector2i(x, y)
			if ground.get_cell_source_id(cell) < 0:
				continue
			var tile_data := source.get_tile_data(ground.get_cell_atlas_coords(cell), ground.get_cell_alternative_tile(cell))
			if tile_data.get_collision_polygons_count(0) == 0:
				terrain_collision_gaps += 1
	_check(terrain_collision_gaps == 0, "Every Ground tile above the lower kill surface has collision coverage")

	# Keep the real level geometry, but isolate Byte from enemy and hazard attacks
	# so each landing measurement tests terrain collision only.
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is CollisionObject2D:
			enemy.collision_layer = 0
			enemy.collision_mask = 0
			enemy.set_physics_process(false)
	for hazard in get_tree().get_nodes_in_group("hazards"):
		hazard.set_process(false)
		hazard.set_physics_process(false)

	var candidate_cells: Array[Vector2i] = []
	for y in range(used.position.y, mini(used.end.y, LOWER_GROUND_ROW)):
		for x in range(used.position.x, used.end.x):
			var cell := Vector2i(x, y)
			if ground.get_cell_source_id(cell) < 0:
				continue
			var atlas := ground.get_cell_atlas_coords(cell)
			var data := source.get_tile_data(atlas, ground.get_cell_alternative_tile(cell))
			if data.get_collision_polygons_count(0) == 0:
				continue
			var above := Vector2i(x, y - 1)
			var above_has_collision := false
			if ground.get_cell_source_id(above) >= 0:
				var above_atlas := ground.get_cell_atlas_coords(above)
				var above_data := source.get_tile_data(above_atlas, ground.get_cell_alternative_tile(above))
				above_has_collision = above_data.get_collision_polygons_count(0) > 0
			if not above_has_collision:
				if atlas == Vector2i(0, 7) or atlas == Vector2i(1, 7):
					continue # Existing sloped ramp polygons are tested by continuous coverage below.
				candidate_cells.append(cell)
	var candidates: Array[Vector2i] = []
	var run_index := 0
	while run_index < candidate_cells.size():
		var run_start := candidate_cells[run_index]
		var run_end := run_start
		run_index += 1
		while run_index < candidate_cells.size() and candidate_cells[run_index].y == run_start.y and candidate_cells[run_index].x == run_end.x + 1:
			run_end = candidate_cells[run_index]
			run_index += 1
		candidates.append(Vector2i(int((float(run_start.x) + float(run_end.x)) * 0.5), run_start.y))

	for cell in candidates:
		var cell_center := ground.to_global(ground.map_to_local(cell))
		var tile_top := cell_center.y - float(tile_set.tile_size.y) * 0.5
		byte.is_dead = false
		byte.current_health = byte.max_health
		byte.velocity = Vector2.ZERO
		byte.global_position = Vector2(cell_center.x, tile_top - PLAYER_HALF_HEIGHT - 5.0)
		await _physics_frames(10)
		var landed := byte.is_on_floor()
		_check(landed, "Byte lands on top surface at tile %s (pixel y=%d)" % [cell, int(tile_top)])
		if landed:
			_platform_landings += 1

	# The two existing ramp atlas tiles have diagonal top edges and are omitted
	# from the flat-run sampler above. Probe each placed ramp at its center.
	var slope_tiles := 0
	for cell in ground.get_used_cells():
		if cell.y >= LOWER_GROUND_ROW:
			continue
		var atlas := ground.get_cell_atlas_coords(cell)
		if atlas != Vector2i(0, 7) and atlas != Vector2i(1, 7):
			continue
		slope_tiles += 1
		var center := ground.to_global(ground.map_to_local(cell))
		var surface_offset := -4.0 if atlas == Vector2i(0, 7) else 4.0
		byte.is_dead = false
		byte.velocity = Vector2.ZERO
		byte.global_position = Vector2(center.x, center.y + surface_offset - PLAYER_HALF_HEIGHT - 1.0)
		await _physics_frames(10)
		var slope_landed: bool = byte.is_on_floor() and not byte.is_dead
		_check(slope_landed, "Byte lands on sloped tile %s facing %s" % [cell, atlas])
		if slope_landed:
			_slope_landings += 1
	_check(slope_tiles > 0, "Level 1 contains placed sloped ground tiles")

	# Check travel along each horizontal run of at least two adjacent, exposed
	# top tiles. Place Byte on the first tile and walk across the connected run.
	var walk_runs := 0
	for cell in candidates:
		var next := Vector2i(cell.x + 1, cell.y)
		if ground.get_cell_source_id(next) < 0:
			continue
		var center := ground.to_global(ground.map_to_local(cell))
		var top := center.y - float(tile_set.tile_size.y) * 0.5
		byte.is_dead = false
		byte.velocity = Vector2.ZERO
		byte.global_position = Vector2(center.x, top - PLAYER_HALF_HEIGHT - 1.0)
		await _physics_frames(5)
		Input.action_press("move_right")
		await _physics_frames(4)
		Input.action_release("move_right")
		var expected_right := ground.to_global(ground.map_to_local(next)).x
		_check(byte.is_on_floor() and byte.global_position.x >= expected_right - 4.0, "Byte walks across connected tiles %s to %s" % [cell, next])
		walk_runs += 1
		if byte.is_on_floor() and byte.global_position.x >= expected_right - 4.0:
			_successful_walk_checks += 1
	_platform_runs = candidates.size()
	if walk_runs == 0:
		_check(false, "At least one connected platform run is walkable")

	var jump_tested := false
	for source_cell in candidates:
		for target_cell in candidates:
			var horizontal_tiles := target_cell.x - source_cell.x
			var vertical_tiles := source_cell.y - target_cell.y
			if horizontal_tiles < 3 or horizontal_tiles > 10 or vertical_tiles < 0 or vertical_tiles > 4:
				continue
			var source_center := ground.to_global(ground.map_to_local(source_cell))
			var target_center := ground.to_global(ground.map_to_local(target_cell))
			var source_top := source_center.y - float(tile_set.tile_size.y) * 0.5
			byte.velocity = Vector2.ZERO
			byte.global_position = Vector2(source_center.x, source_top - PLAYER_HALF_HEIGHT - 1.0)
			await _physics_frames(4)
			if not byte.is_on_floor():
				continue
			Input.action_press("move_right")
			Input.action_press("jump")
			var travel_frames := clampi(horizontal_tiles * 3, 8, 24)
			await _physics_frames(8)
			await _physics_frames(maxi(0, travel_frames - 8))
			Input.action_release("move_right")
			Input.action_release("jump")
			await _physics_frames(42)
			var jumped_and_landed: bool = byte.is_on_floor() and not byte.is_dead and absf(byte.global_position.x - target_center.x) <= 28.0
			_check(jumped_and_landed, "Byte jumps from platform %s to platform %s" % [source_cell, target_cell])
			if jumped_and_landed:
				_successful_jumps += 1
			jump_tested = true
			break
		if jump_tested:
			break
	_check(jump_tested, "Found a reachable inter-platform jump to exercise")

	# The actual kill area spans beyond the lower terrain. Probe several fall
	# shafts from left to right, away from elevated surfaces, and count death.
	var kill_zone := level.get_node("BottomKillZone") as Area2D
	var kill_shape := kill_zone.get_node("CollisionShape2D") as CollisionShape2D
	var kill_rect := (kill_shape.shape as RectangleShape2D).size
	var left_edge := kill_zone.global_position.x - kill_rect.x * 0.5
	var right_edge := kill_zone.global_position.x + kill_rect.x * 0.5
	_check(left_edge <= 0.0 and right_edge >= 2592.0, "Kill zone covers full lower ground width")
	var fall_columns: Array[int] = []
	for x in range(used.position.x, used.end.x):
		var clear_shaft := true
		for shaft_x in range(x - 1, x + 2):
			for y in range(18, LOWER_GROUND_ROW):
				if ground.get_cell_source_id(Vector2i(shaft_x, y)) >= 0:
					clear_shaft = false
					break
			if not clear_shaft:
				break
		if clear_shaft:
			fall_columns.append(x)
	var fall_probes: Array[float] = []
	for index in 5:
		if fall_columns.is_empty():
			break
		var sample_index := int(round(float(index) * float(fall_columns.size() - 1) / 4.0))
		var column := fall_columns[sample_index]
		fall_probes.append(ground.to_global(ground.map_to_local(Vector2i(column, LOWER_GROUND_ROW))).x)
	_check(fall_probes.size() == 5, "Found clear fall shafts spanning the level")
	for x_pos in fall_probes:
		get_tree().paused = false
		game_ui.game_over_visible = false
		_revive_for_test(byte)
		byte.global_position = Vector2(x_pos, 350.0)
		await _physics_frames(24)
		_check(byte.is_dead and byte.current_health == 0, "Lower-ground fall kills Byte at x=%d" % int(x_pos))
		if _game_over_overlay_checks == 0:
			await get_tree().process_frame
			var overlay_visible: bool = game_ui.game_over_visible and game_ui.get_node_or_null("MenuOverlay") != null
			_check(overlay_visible, "Existing Game Over overlay is displayed after lower-ground death")
			if overlay_visible:
				_game_over_overlay_checks = 1
				get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://Screenshots/Level1_GameOver_Runtime.png"))
		get_tree().paused = false
		game_ui.game_over_visible = false

	# A valid raised surface above the kill plane must not trigger death.
	if not candidates.is_empty():
		var safe_cell: Vector2i = candidates[0]
		var safe_center := ground.to_global(ground.map_to_local(safe_cell))
		var safe_top := safe_center.y - float(tile_set.tile_size.y) * 0.5
		get_tree().paused = false
		_revive_for_test(byte)
		byte.global_position = Vector2(safe_center.x, safe_top - PLAYER_HALF_HEIGHT - 1.0)
		await _physics_frames(6)
		_check(byte.is_on_floor() and not byte.is_dead, "Standing on an elevated platform does not trigger kill zone")

	_check(_death_events == fall_probes.size(), "Player death is emitted only once per lethal contact")
	_check(_game_over_events == fall_probes.size(), "Existing Game Over behavior opens once for each test run")
	_check(_game_over_overlay_checks == 1, "Game Over overlay was visually instantiated")
	print("LEVEL1_PLATFORM_COLLISION_RESULT: %d elevated runs, %d/%d successful landings, %d/%d slope landings, %d/%d connected-tile walking checks, %d successful platform jumps, %d instant-death probes at x=%s; Game Over events=%d/%d, visible overlay=%d; failures=%d" % [_platform_runs, _platform_landings, candidates.size(), _slope_landings, slope_tiles, _successful_walk_checks, walk_runs, _successful_jumps, fall_probes.size(), str(fall_probes), _game_over_events, fall_probes.size(), _game_over_overlay_checks, _failures])
	print("LEVEL1_PLATFORM_COLLISION_TEST: %s" % ("PASS" if _failures == 0 else "FAIL"))
	await get_tree().create_timer(3.0).timeout
	get_tree().quit(1 if _failures > 0 else 0)


func _physics_frames(count: int) -> void:
	for _frame in count:
		await get_tree().physics_frame


func _revive_for_test(byte: CharacterBody2D) -> void:
	byte.is_dead = false
	byte.current_health = byte.max_health
	byte.velocity = Vector2.ZERO
	byte.collision_layer = 1
	byte.collision_mask = 3
	byte.body_shape.disabled = false
	byte.add_to_group("player")


func _disable_quiz_encounters(level: Node) -> void:
	var encounter_parent := level.get_node_or_null("Environment/QuizEncounters")
	if encounter_parent != null:
		for encounter in encounter_parent.get_children():
			if encounter is Area2D:
				(encounter as Area2D).monitoring = false
				(encounter as Area2D).collision_mask = 0


func _check(condition: bool, description: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("Level 1 platform test failed: " + description)
