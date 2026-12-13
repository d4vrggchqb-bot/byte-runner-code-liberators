extends Node

const BOSS_SCENE: PackedScene = preload("res://Scenes/Bosses/RootVirusBoss.tscn")
const BOSS_HUD_SCENE: PackedScene = preload("res://Scenes/UI/BossHUD.tscn")

const ARENA_LEFT := 3940.0
const BOSS_LEFT := 4005.0
const BOSS_RIGHT := 4440.0
const ARENA_RIGHT := 4520.0
const ARENA_FLOOR_Y := 432.0

var encounter_started := false
var boss: CharacterBody2D
var boss_hud: CanvasLayer
var left_barrier: StaticBody2D
var right_gate: StaticBody2D


func _ready() -> void:
	_setup_arena.call_deferred()


func _setup_arena() -> void:
	var level := get_parent()
	var environment := level.get_node("Environment") as Node2D
	right_gate = _make_barrier("BossArenaRightGate", ARENA_RIGHT, environment)
	var trigger := Area2D.new()
	trigger.name = "RootVirusEncounter"
	trigger.collision_layer = 0
	trigger.collision_mask = 1
	trigger.position = Vector2(3984.0, ARENA_FLOOR_Y - 28.0)
	var trigger_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(64.0, 84.0)
	trigger_shape.shape = rectangle
	trigger.add_child(trigger_shape)
	trigger.body_entered.connect(_on_encounter_body_entered)
	environment.add_child(trigger)
	var exit_gate := level.get_node_or_null("Environment/LevelExit") as LevelExit
	if exit_gate != null:
		exit_gate.set("requires_boss_defeat", true)


func _on_encounter_body_entered(body: Node2D) -> void:
	if encounter_started or not body.is_in_group("player") or body.get("is_dead") == true:
		return
	_start_encounter()


func _start_encounter() -> void:
	if encounter_started:
		return
	encounter_started = true
	var environment := get_parent().get_node("Environment") as Node2D
	var actors := get_parent().get_node("Actors") as Node2D
	left_barrier = _make_barrier("BossArenaLeftBarrier", ARENA_LEFT, environment)
	boss = BOSS_SCENE.instantiate() as CharacterBody2D
	boss.name = "RootVirus"
	boss.position = Vector2(4270.0, ARENA_FLOOR_Y - 46.0)
	actors.add_child(boss)
	AudioManager.play_sfx("boss_intro")
	boss.call("set_arena_bounds", BOSS_LEFT, BOSS_RIGHT)
	boss.connect("boss_defeated", _on_boss_defeated)
	boss_hud = BOSS_HUD_SCENE.instantiate() as CanvasLayer
	get_parent().add_child(boss_hud)
	boss_hud.call("bind_boss", boss)


func _make_barrier(barrier_name: String, x_position: float, parent: Node2D) -> StaticBody2D:
	var barrier := StaticBody2D.new()
	barrier.name = barrier_name
	barrier.collision_layer = 1
	barrier.collision_mask = 0
	barrier.position = Vector2(x_position, 270.0)
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(22.0, 300.0)
	shape_node.shape = shape
	barrier.add_child(shape_node)
	var visual := Polygon2D.new()
	visual.color = Color(0.0, 0.9, 0.82, 0.85)
	visual.polygon = PackedVector2Array([-8, -150, 8, -150, 8, 150, -8, 150])
	barrier.add_child(visual)
	parent.add_child(barrier)
	return barrier


func _on_boss_defeated() -> void:
	RunProgress.root_virus_defeated = true
	if is_instance_valid(right_gate):
		right_gate.queue_free()
	if is_instance_valid(boss_hud):
		boss_hud.call("show_victory")
