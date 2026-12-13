extends Node

var master_volume := 0.92
var music_volume := 0.62
var sfx_volume := 0.82


func _ready() -> void:
	set_volume("master", master_volume)
	set_volume("music", music_volume)
	set_volume("sfx", sfx_volume)


func get_volume_values() -> Dictionary:
	return {"master": master_volume, "music": music_volume, "sfx": sfx_volume}


func set_volume(bus_key: String, value: float) -> void:
	var clamped_value := clampf(value, 0.0, 1.0)
	match bus_key:
		"master": master_volume = clamped_value
		"music": music_volume = clamped_value
		"sfx": sfx_volume = clamped_value
	var bus_name := "Master" if bus_key == "master" else ("Music" if bus_key == "music" else "SFX")
	var bus_index := AudioServer.get_bus_index(bus_name)
	if bus_index >= 0:
		AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(clamped_value, 0.0001)))
		AudioServer.set_bus_mute(bus_index, is_zero_approx(clamped_value))
