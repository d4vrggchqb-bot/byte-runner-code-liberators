extends Node

const SECTOR_SCENES := [
	"res://Scenes/Levels/Sector_0/Level1_Sector_0.tscn",
	"res://Scenes/Levels/Sector_1/Level1_Sector_1.tscn",
	"res://Scenes/Levels/Sector_2/Level1_Sector_2.tscn"
]

var checks := 0
var failures := PackedStringArray()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	await _frames(3)
	_check(AudioServer.get_bus_index("Master") >= 0 and AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "Audio manager creates independent Master, Music, and SFX buses")
	var music := AudioManager.get_node("SectorMusicPlayer") as AudioStreamPlayer
	var effect_files: Array[String] = []
	for category in DirAccess.get_directories_at("res://Assets/Audio/SFX"):
		for file_name in DirAccess.get_files_at("res://Assets/Audio/SFX/" + category):
			if file_name.ends_with(".wav"):
				effect_files.append(category + "/" + file_name)
	var valid_effects := 0
	for file_name in effect_files:
		if load("res://Assets/Audio/SFX/" + file_name) is AudioStreamWAV:
			valid_effects += 1
	_check(valid_effects == 43, "All 43 shared original sound effects load as Godot audio streams")
	var track_paths := ["res://Assets/Audio/Music/Sector_0/Digital_Awakening.wav", "res://Assets/Audio/Music/Sector_1/System_Overload.wav", "res://Assets/Audio/Music/Sector_2/The_Final_Firewall.wav"]
	var valid_tracks := true
	for track_path in track_paths:
		var track := load(track_path) as AudioStreamWAV
		valid_tracks = valid_tracks and track != null and track.get_length() >= 90.0
	_check(valid_tracks, "Each sector has a distinct 90-second-or-longer PCM soundtrack")
	AudioManager.play_sector_music(0)
	await get_tree().create_timer(0.5, true).timeout
	_check(AudioManager.is_music_playing() and AudioManager.get_music_sector() == 0, "Sector 0 starts its original background track")
	_check(AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Music"), 0) > -60.0, "Sector 0 produces a live audio signal on the Music bus")
	_check(music.stream is AudioStreamWAV and (music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Sector music uses a looping PCM stream")
	var sector_0_position := music.get_playback_position()
	AudioManager.play_sector_music(0)
	await _frames(1)
	_check(music.get_playback_position() >= sector_0_position, "Re-entering the same sector does not restart its music")
	AudioManager.play_sector_music(1)
	await _frames(1)
	_check(AudioManager.get_music_sector() == 1 and music.playing, "Sector 1 replaces Sector 0 music on transition")
	AudioManager.play_sector_music(2)
	await _frames(1)
	_check(AudioManager.get_music_sector() == 2 and music.playing, "Sector 2 replaces Sector 1 music on transition")
	AudioManager.play_sfx("coin_collect")
	await get_tree().create_timer(0.12, true).timeout
	var effect_active := false
	for player in AudioManager.get("_sfx_players"):
		if (player as AudioStreamPlayer).playing:
			effect_active = true
	_check(effect_active, "Shared gameplay sound effects play through the SFX player pool")
	_check(AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("SFX"), 0) > -60.0, "Sound effect produces a live audio signal on the SFX bus")
	get_tree().paused = true
	await _frames(2)
	_check(music.stream_paused, "Background music pauses while the scene tree is paused")
	get_tree().paused = false
	await _frames(2)
	_check(not music.stream_paused and music.playing, "Background music resumes from its paused position")
	var master_before := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master"))
	GameSettings.set_volume("music", 0.4)
	GameSettings.set_volume("sfx", 0.7)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), master_before), "Music and SFX sliders do not change Master gain")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), linear_to_db(0.4)) and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), linear_to_db(0.7)), "Music and SFX sliders control their own buses")
	var music_independent_gain := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	var sfx_independent_gain := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))
	GameSettings.set_volume("master", 0.5)
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), linear_to_db(0.5)) and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")), music_independent_gain) and is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")), sfx_independent_gain), "Master slider changes the parent mix while Music and SFX retain independent gains")
	GameSettings.set_volume("master", 0.92)
	GameSettings.set_volume("music", 0.62)
	GameSettings.set_volume("sfx", 0.82)
	AudioManager.stop_music()
	for sector in range(SECTOR_SCENES.size()):
		var packed := load(SECTOR_SCENES[sector]) as PackedScene
		_check(packed != null, "Sector %d scene is available for audio startup" % sector)
		if packed == null:
			continue
		var level := packed.instantiate()
		add_child(level)
		await get_tree().create_timer(0.16, true).timeout
		_check(AudioManager.get_music_sector() == sector and AudioManager.is_music_playing(), "Sector %d scene automatically starts its assigned music" % sector)
		level.queue_free()
		await _frames(2)
	_finish()


func _frames(count: int) -> void:
	for _index in range(count):
		await get_tree().process_frame


func _finish() -> void:
	print("AUDIO_SYSTEM_TEST: %d checks, %d failures" % [checks, failures.size()])
	for failure in failures:
		push_error("AUDIO_SYSTEM_FAIL: " + failure)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if failures.is_empty() else 1)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + label)
	else:
		failures.append(label)
		push_error("FAIL: " + label)
