extends Node2D
class_name SectorLevel

@export_range(1, 2) var sector_number: int = 1

const TILE_SIZE := 16
const WORLD_BOTTOM := 720
const PLAYER_SCENE: PackedScene = preload("res://Scenes/Player/Byte.tscn")
const BUG_SCENE: PackedScene = preload("res://Scenes/Enemies/BugDrone.tscn")
const LOGIC_SCENE: PackedScene = preload("res://Scenes/Enemies/LogicDrone.tscn")
const LOOP_SCENE: PackedScene = preload("res://Scenes/Enemies/LoopSpriter.tscn")
const BOULDER_SCENE: PackedScene = preload("res://Scenes/Hazards/FallingBoulder.tscn")
const CRUMBLE_SCENE: PackedScene = preload("res://Scenes/Hazards/CrumblingPlatform.tscn")
const SPIKES_SCENE: PackedScene = preload("res://Scenes/Hazards/StoneSpikes.tscn")
const POOL_SCENE: PackedScene = preload("res://Scenes/Hazards/PoisonPool.tscn")
const BLADE_SCENE: PackedScene = preload("res://Scenes/Hazards/SwingingBlade.tscn")
const DART_SCENE: PackedScene = preload("res://Scenes/Hazards/PoisonDartTrap.tscn")

var world_width: int
var _floor_segments: Array
var _platforms: Array
var _enemies: Array
var _hazards: Array
var _ground_surface_y: int


func _ready() -> void:
	RunProgress.mark_sector_reached(sector_number)
	AudioManager.play_sector_music(sector_number)
	if sector_number == 1:
		_configure_sector_1()
	else:
		_configure_sector_2()
	_build_world()


func _configure_sector_1() -> void:
	world_width = 3072
	_ground_surface_y = 432
	_floor_segments = [[0, 800, 432], [896, 1584, 432], [1680, 2384, 416], [2480, 3072, 432]]
	_platforms = [[816, 896, 368], [1088, 1152, 352], [1184, 1248, 336], [1600, 1680, 352], [1792, 1856, 352], [2176, 2240, 352], [2288, 2352, 336], [2400, 2480, 352]]
	_enemies = [
		["BugDrone", 560, 410, 36.0],
		["BugDrone", 1376, 410, 42.0],
		["LogicDrone", 2024, 320, Vector2(52, 24)],
		["LoopSpriter", 2740, 340, Vector2(64, 28)]
	]
	_hazards = [
		["StoneSpikes", 1008, 440, Vector2.ZERO],
		["FallingBoulder", 1264, 220, Vector2.ZERO],
		["PoisonPool", 1728, 418, Vector2.ZERO],
		["CrumblingPlatform", 1984, 360, Vector2.ZERO],
		["PoisonDartTrap", 2232, 344, Vector2.LEFT],
		["SwingingBlade", 2584, 300, Vector2.ZERO]
	]


func _configure_sector_2() -> void:
	world_width = 4704
	_ground_surface_y = 432
	_floor_segments = [[0, 624, 432], [720, 1248, 432], [1360, 1904, 416], [2016, 2544, 432], [2656, 3216, 400], [3328, 4704, 432]]
	_platforms = [
		[640, 704, 368], [1264, 1328, 352], [1920, 1984, 368], [2560, 2640, 352], [3232, 3312, 368],
		[704, 752, 352], [768, 816, 320], [832, 880, 352],
		[1120, 1184, 352], [1216, 1248, 336],
		[1536, 1600, 336], [1632, 1696, 320], [1728, 1792, 336],
		[2176, 2240, 352], [2304, 2368, 320], [2432, 2496, 352],
		[2816, 2880, 320], [2944, 3008, 304]
	]
	_enemies = [
		["BugDrone", 448, 410, 48.0],
		["BugDrone", 1104, 410, 54.0],
		["LogicDrone", 1512, 320, Vector2(58, 28)],
		["LoopSpriter", 2112, 338, Vector2(70, 32)],
		["BugDrone", 2832, 378, 56.0],
		["LogicDrone", 3420, 320, Vector2(56, 24)]
	]
	_hazards = [
		["StoneSpikes", 848, 440, Vector2.ZERO],
		["PoisonPool", 1024, 434, Vector2.ZERO],
		["FallingBoulder", 1200, 204, Vector2.ZERO],
		["SwingingBlade", 1432, 284, Vector2.ZERO],
		["CrumblingPlatform", 1792, 344, Vector2.ZERO],
		["PoisonDartTrap", 2384, 344, Vector2.LEFT],
		["StoneSpikes", 2656, 408, Vector2.ZERO],
		["FallingBoulder", 3008, 184, Vector2.ZERO],
		["PoisonPool", 3376, 434, Vector2.ZERO],
		["SwingingBlade", 3568, 284, Vector2.ZERO]
	]


func _build_world() -> void:
	var environment := get_node_or_null("Environment") as Node2D
	var actors := get_node_or_null("Actors") as Node2D
	var spawn_points := get_node_or_null("SpawnPoints") as Node2D
	if environment == null or actors == null or spawn_points == null:
		push_error("SectorLevel is missing Environment, Actors, or SpawnPoints containers")
		return

	var reference_scene := load("res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn") as PackedScene
	if reference_scene == null:
		push_error("SectorLevel could not load Sector 0 terrain resources")
		return
	var reference_level := reference_scene.instantiate()
	var reference_ground := reference_level.get_node("Environment/Ground") as TileMapLayer
	var ground := TileMapLayer.new()
	ground.name = "Ground"
	ground.tile_set = reference_ground.tile_set
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	environment.add_child(ground)
	_build_terrain_cells(ground)
	reference_level.free()

	var props := TileMapLayer.new()
	props.name = "Props"
	props.collision_enabled = false
	props.z_index = 1
	environment.add_child(props)
	var buildings := TileMapLayer.new()
	buildings.name = "Buildings"
	buildings.collision_enabled = false
	buildings.z_index = -10
	environment.add_child(buildings)

	var spawn := Marker2D.new()
	spawn.name = "ByteSpawn"
	spawn.position = Vector2(96, _ground_surface_y - 22)
	spawn_points.add_child(spawn)
	var player := PLAYER_SCENE.instantiate() as CharacterBody2D
	player.name = "Byte"
	player.position = spawn.position
	actors.add_child(player)
	var camera := player.get_node("Camera2D") as Camera2D
	camera.limit_left = 0
	camera.limit_right = world_width
	camera.limit_top = 0
	camera.limit_bottom = WORLD_BOTTOM
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0

	_add_kill_zone()
	_add_enemies(actors, spawn_points)
	_add_hazards(environment)
	_add_exit(environment)
	var game_ui: Node = load("res://Scenes/UI/GameUI.tscn").instantiate()
	game_ui.name = "GameUI"
	add_child(game_ui)
	var pickup_placement := Node.new()
	pickup_placement.name = "PickupPlacement"
	pickup_placement.set_script(load("res://Scripts/Objects/PickupPlacement.gd"))
	pickup_placement.set("sector_number", sector_number)
	add_child(pickup_placement)
	if sector_number == 2:
		var boss_arena := Node.new()
		boss_arena.name = "BossArenaController"
		boss_arena.set_script(load("res://Scripts/Bosses/RootVirusArena.gd"))
		add_child(boss_arena)


func _build_terrain_cells(ground: TileMapLayer) -> void:
	for segment in _floor_segments:
		var first_x := floori(float(segment[0]) / float(TILE_SIZE))
		var last_x := floori(float(segment[1]) / float(TILE_SIZE))
		var surface_row := floori(float(segment[2]) / float(TILE_SIZE))
		for x in range(first_x, last_x):
			for depth in range(4):
				var atlas_row := 7 if depth == 0 else 8
				var atlas_column := 4 if posmod(x, 2) == 0 else 5
				ground.set_cell(Vector2i(x, surface_row + depth), 0, Vector2i(atlas_column, atlas_row))
	for platform in _platforms:
		var first_x := floori(float(platform[0]) / float(TILE_SIZE))
		var last_x := floori(float(platform[1]) / float(TILE_SIZE))
		var surface_row := floori(float(platform[2]) / float(TILE_SIZE))
		for x in range(first_x, last_x):
			var atlas_column := 4 if posmod(x, 2) == 0 else 5
			ground.set_cell(Vector2i(x, surface_row), 0, Vector2i(atlas_column, 7))


func _add_kill_zone() -> void:
	var zone := Area2D.new()
	zone.name = "BottomKillZone"
	zone.position = Vector2(world_width * 0.5, WORLD_BOTTOM + 64)
	zone.collision_layer = 0
	zone.collision_mask = 3
	zone.set_script(load("res://Scripts/Objects/BottomKillZone.gd"))
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(world_width + 256, 64)
	shape_node.shape = shape
	zone.add_child(shape_node)
	add_child(zone)


func _add_enemies(actors: Node2D, spawn_points: Node2D) -> void:
	for index in range(_enemies.size()):
		var entry: Array = _enemies[index]
		var enemy: CharacterBody2D
		match String(entry[0]):
			"BugDrone":
				enemy = BUG_SCENE.instantiate() as CharacterBody2D
				enemy.set("patrol_range", float(entry[3]))
				var ground_y := _ground_y_at(float(entry[1]))
				if ground_y >= 0:
					enemy.position = Vector2(float(entry[1]), ground_y - 14)
				else:
					enemy.position = Vector2(float(entry[1]), float(entry[2]))
			_:
				enemy = LOGIC_SCENE.instantiate() if String(entry[0]) == "LogicDrone" else LOOP_SCENE.instantiate()
				enemy.position = Vector2(float(entry[1]), float(entry[2]))
				if String(entry[0]) == "LogicDrone":
					enemy.set("patrol_radius", entry[3])
				else:
					enemy.set("orbit_radius", entry[3])
		enemy.name = "%s_%02d" % [String(entry[0]), index + 1]
		actors.add_child(enemy)
		var marker := Marker2D.new()
		marker.name = "EnemySpawn_%02d" % (index + 1)
		marker.position = enemy.position
		spawn_points.add_child(marker)


func _add_hazards(environment: Node2D) -> void:
	for entry in _hazards:
		var hazard: Node2D
		match String(entry[0]):
			"FallingBoulder":
				hazard = BOULDER_SCENE.instantiate() as Node2D
			"CrumblingPlatform":
				hazard = CRUMBLE_SCENE.instantiate() as Node2D
			"StoneSpikes":
				hazard = SPIKES_SCENE.instantiate() as Node2D
			"PoisonPool":
				hazard = POOL_SCENE.instantiate() as Node2D
			"SwingingBlade":
				hazard = BLADE_SCENE.instantiate() as Node2D
			_:
				hazard = DART_SCENE.instantiate() as Node2D
		if String(entry[0]) == "PoisonDartTrap":
			hazard.set("muzzle_direction", entry[3])
		hazard.name = "%s_%d" % [String(entry[0]), int(entry[1])]
		hazard.position = Vector2(float(entry[1]), float(entry[2]))
		environment.add_child(hazard)


func _add_exit(environment: Node2D) -> void:
	var exit_gate := Area2D.new()
	exit_gate.name = "LevelExit"
	exit_gate.set_script(load("res://Scripts/Levels/LevelExit.gd"))
	exit_gate.position = Vector2(world_width - 64, _ground_y_at(world_width - 64) - 32)
	exit_gate.set("level_title", "SECTOR %d COMPLETE" % sector_number)
	if sector_number == 1:
		exit_gate.set("next_scene_path", "res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn")
	elif sector_number == 2:
		exit_gate.set("level_title", "ROOT VIRUS DEFEATED")
		exit_gate.set("requires_boss_defeat", true)
	var exit_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(40, 64)
	exit_shape.shape = rectangle
	exit_gate.add_child(exit_shape)
	environment.add_child(exit_gate)


func _ground_y_at(world_x: float) -> float:
	for segment in _floor_segments:
		if world_x >= float(segment[0]) and world_x < float(segment[1]):
			return float(segment[2])
	return -1.0

