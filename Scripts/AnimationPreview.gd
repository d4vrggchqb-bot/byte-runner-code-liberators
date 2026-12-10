extends Node2D

const CHARACTER_NAMES := ["Byte", "Bug Drone", "Logic Drone", "Loop Spriter"]
const ANIMATION_ORDER := ["idle", "run", "jump", "attack", "hurt", "death", "overclock"]
const FRAME_RESOURCES := [
	preload("res://Resources/Animations/Byte_SpriteFrames.tres"),
	preload("res://Resources/Animations/BugDrone_SpriteFrames.tres"),
	preload("res://Resources/Animations/LogicDrone_SpriteFrames.tres"),
	preload("res://Resources/Animations/LoopSpriter_SpriteFrames.tres"),
]

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var info: Label = $CanvasLayer/Info

var character_index := 0
var animation_names: PackedStringArray = []
var animation_index := 0


func _ready() -> void:
	sprite.frame_changed.connect(update_info)
	select_character(0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("171923"), true)


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1: select_character(0)
		KEY_2: select_character(1)
		KEY_3: select_character(2)
		KEY_4: select_character(3)
		KEY_LEFT: select_animation(animation_index - 1)
		KEY_RIGHT: select_animation(animation_index + 1)
		KEY_SPACE:
			if sprite.is_playing():
				sprite.pause()
			else:
				sprite.play()
			update_info()
		KEY_R:
			sprite.play(animation_names[animation_index])
			update_info()


func select_character(index: int) -> void:
	character_index = posmod(index, FRAME_RESOURCES.size())
	sprite.sprite_frames = FRAME_RESOURCES[character_index]
	animation_names.clear()
	for animation_name in ANIMATION_ORDER:
		if sprite.sprite_frames.has_animation(animation_name):
			animation_names.append(animation_name)
	animation_index = animation_names.find("idle")
	if animation_index < 0:
		animation_index = 0
	select_animation(animation_index)


func select_animation(index: int) -> void:
	if animation_names.is_empty():
		return
	animation_index = posmod(index, animation_names.size())
	sprite.play(animation_names[animation_index])
	update_info()


func update_info() -> void:
	var animation_name := animation_names[animation_index]
	var frames := sprite.sprite_frames.get_frame_count(animation_name)
	var fps := sprite.sprite_frames.get_animation_speed(animation_name)
	var is_looping := sprite.sprite_frames.get_animation_loop(animation_name)
	var loop_text := "loop" if is_looping else "once"
	var play_text := "playing" if sprite.is_playing() else "paused"
	if not sprite.is_playing() and not is_looping and sprite.frame >= frames - 1:
		play_text = "finished"
	info.text = "%s  |  %s  |  frame %d/%d at %s FPS  |  %s, %s\n1-4: character    Left/Right: animation    Space: pause    R: restart" % [CHARACTER_NAMES[character_index], animation_name, sprite.frame + 1, frames, str(fps), loop_text, play_text]
