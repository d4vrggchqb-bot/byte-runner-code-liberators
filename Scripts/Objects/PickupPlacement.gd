extends Node

@export_range(0, 2) var sector_number: int = 0

const COIN_SCENE: PackedScene = preload("res://Scenes/Pickups/DataCoin.tscn")
const POWERUP_SCENE: PackedScene = preload("res://Scenes/Pickups/PowerupCube.tscn")
const HUD_SCENE: PackedScene = preload("res://Scenes/UI/GameplayHUD.tscn")


func _ready() -> void:
	_spawn_pickups.call_deferred()


func _spawn_pickups() -> void:
	var level := get_parent()
	var environment := level.get_node_or_null("Environment") as Node2D
	var player := level.get_node_or_null("Actors/Byte")
	if environment == null or player == null:
		push_error("PickupPlacement requires Environment and Actors/Byte")
		return
	var pickup_layer := Node2D.new()
	pickup_layer.name = "Pickups"
	pickup_layer.z_index = 2
	environment.add_child(pickup_layer)
	for entry in _coin_placements():
		var coin := COIN_SCENE.instantiate() as Area2D
		coin.position = Vector2(float(entry[0]), _resolve_y(float(entry[0]), float(entry[1]), environment))
		pickup_layer.add_child(coin)
	for entry in _powerup_placements():
		var pickup := POWERUP_SCENE.instantiate() as Area2D
		pickup.set("powerup_type", int(entry[2]))
		pickup.position = Vector2(float(entry[0]), _resolve_y(float(entry[0]), float(entry[1]), environment))
		pickup_layer.add_child(pickup)
	var hud := HUD_SCENE.instantiate()
	level.add_child(hud)
	hud.call("bind_player", player)
	var quiz_placement := Node.new()
	quiz_placement.name = "QuizPlacement"
	quiz_placement.set_script(load("res://Scripts/Quiz/QuizPlacement.gd"))
	quiz_placement.set("sector_number", sector_number)
	level.add_child(quiz_placement)


func _coin_placements() -> Array:
	match sector_number:
		0:
			return [[300, -1], [500, -1], [900, -1], [1320, -1], [1740, -1], [2240, -1], [2580, -1]]
		1:
			return [[320, 410], [848, 346], [1136, 330], [1408, 410], [1824, 330], [2208, 330], [2320, 314], [2720, 410], [2976, 410]]
		_:
			return [[240, 410], [672, 346], [784, 298], [976, 410], [1152, 330], [1456, 394], [1664, 298], [1856, 394], [2208, 330], [2336, 298], [2480, 410], [2848, 298], [2992, 282], [3152, 378], [3408, 410], [3620, 410]]


func _powerup_placements() -> Array:
	match sector_number:
		0:
			return [[430, -1, 0], [1180, -1, 1], [1900, -1, 2], [2400, -1, 3]]
		1:
			return [[720, 410, 0], [1200, 314, 1], [1808, 330, 2], [2688, 410, 3]]
		_:
			return [[560, 410, 0], [800, 298, 1], [1568, 314, 2], [2080, 410, 3], [3072, 378, 2]]


func _resolve_y(world_x: float, authored_y: float, environment: Node2D) -> float:
	if authored_y >= 0.0:
		return authored_y
	var ground := environment.get_node_or_null("Ground") as TileMapLayer
	if ground == null:
		return 0.0
	var cell_x := floori(world_x / 16.0)
	for row in range(0, 46):
		if ground.get_cell_source_id(Vector2i(cell_x, row)) >= 0:
			return float(row * 16 - 20)
	return 0.0
