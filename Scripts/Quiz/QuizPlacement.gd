extends Node

@export_range(0, 2) var sector_number: int = 0


func _ready() -> void:
	_setup_quizzes.call_deferred()


func _setup_quizzes() -> void:
	var level := get_parent()
	var manager := Node.new()
	manager.name = "QuizManager"
	manager.set_script(load("res://Scripts/Quiz/QuizManager.gd"))
	level.add_child(manager)
	manager.call("setup", level, sector_number, _trigger_positions(level))


func _trigger_positions(level: Node) -> Array[Vector2]:
	match sector_number:
		0:
			var environment := level.get_node("Environment") as Node2D
			return [Vector2(780, _ground_y(780, environment)), Vector2(1480, _ground_y(1480, environment)), Vector2(2300, _ground_y(2300, environment))]
		1:
			return [Vector2(400, 410), Vector2(1450, 410), Vector2(2700, 410)]
		_:
			return [Vector2(400, 410), Vector2(1500, 394), Vector2(2800, 378)]


func _ground_y(world_x: float, environment: Node2D) -> float:
	var ground := environment.get_node_or_null("Ground") as TileMapLayer
	if ground == null:
		return 0.0
	var cell_x := floori(world_x / 16.0)
	for row in range(0, 46):
		if ground.get_cell_source_id(Vector2i(cell_x, row)) >= 0:
			return float(row * 16 - 20)
	return 0.0
