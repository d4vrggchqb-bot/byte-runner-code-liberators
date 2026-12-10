extends CanvasLayer
class_name SectorBackground

@export var background_texture: Texture2D

func _ready() -> void:
	layer = -100
	if background_texture == null:
		push_error("SectorBackground requires a background texture")
		return

	var image := TextureRect.new()
	image.name = "BackgroundTexture"
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	image.texture = background_texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(image)
