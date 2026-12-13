extends Node

const MUSIC_PATHS := {
	0: "res://Assets/Audio/Music/Sector_0/Digital_Awakening.wav",
	1: "res://Assets/Audio/Music/Sector_1/System_Overload.wav",
	2: "res://Assets/Audio/Music/Sector_2/The_Final_Firewall.wav"
}
const SFX_CATEGORIES := {
	"player_": "Player", "overclock_": "Player", "shield_": "Player",
	"coin_": "Collectibles", "powerup_": "Collectibles", "power_": "Collectibles",
	"enemy_": "Enemies", "bug_": "Enemies", "logic_": "Enemies", "loop_": "Enemies",
	"spike_": "Hazards", "poison_": "Hazards", "blade_": "Hazards", "dart_": "Hazards", "boulder_": "Hazards", "crumble_": "Hazards",
	"quiz_": "Quiz", "boss_": "Boss", "ui_": "UI", "game_": "UI"
}
const SFX_POLYPHONY := 12

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _last_by_owner: Dictionary = {}
var _next_player := 0
var _music_sector := -1
var _last_pause_state := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	_ensure_audio_buses()
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "SectorMusicPlayer"
	_music_player.bus = "Music"
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player.volume_db = -2.0
	add_child(_music_player)
	for index in range(SFX_POLYPHONY):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer%02d" % index
		player.bus = "SFX"
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_sfx_players.append(player)


func _process(_delta: float) -> void:
	var paused := get_tree().paused
	if paused != _last_pause_state and is_instance_valid(_music_player):
		_music_player.stream_paused = paused
	_last_pause_state = paused


func play_sector_music(sector: int) -> void:
	if not MUSIC_PATHS.has(sector) or _music_sector == sector and _music_player.playing:
		return
	var stream := load(String(MUSIC_PATHS[sector])) as AudioStreamWAV
	if stream == null:
		push_error("Missing or unreadable music track for sector %d" % sector)
		return
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length() * float(stream.mix_rate))
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music_player.stop()
	_music_player.stream = stream
	_music_sector = sector
	_music_player.stream_paused = get_tree().paused
	_music_player.play()


func play_sfx(key: String, throttle_owner: Object = null, cooldown: float = 0.0) -> void:
	if key.is_empty():
		return
	var now := Time.get_ticks_msec()
	if throttle_owner != null and cooldown > 0.0:
		var owner_key := "%s:%d" % [key, throttle_owner.get_instance_id()]
		if now - int(_last_by_owner.get(owner_key, -1000000)) < int(cooldown * 1000.0):
			return
		_last_by_owner[owner_key] = now
	var stream: AudioStreamWAV = _sfx_streams.get(key)
	if stream == null:
		var path := "res://Assets/Audio/SFX/%s/%s.wav" % [_get_sfx_category(key), key]
		if not ResourceLoader.exists(path):
			push_warning("Unknown audio effect '%s'" % key)
			return
		stream = load(path) as AudioStreamWAV
		if stream == null:
			return
		_sfx_streams[key] = stream
	var player := _sfx_players[_next_player]
	_next_player = (_next_player + 1) % _sfx_players.size()
	player.stop()
	player.stream = stream
	player.play()


func stop_music() -> void:
	if is_instance_valid(_music_player):
		_music_player.stop()
	_music_sector = -1


func get_music_sector() -> int:
	return _music_sector


func _get_sfx_category(key: String) -> String:
	for prefix in SFX_CATEGORIES:
		if key.begins_with(prefix):
			return String(SFX_CATEGORIES[prefix])
	return "UI"


func is_music_playing() -> bool:
	return is_instance_valid(_music_player) and _music_player.playing


func _ensure_audio_buses() -> void:
	var master_index := AudioServer.get_bus_index("Master")
	if master_index < 0:
		return
	for bus_name in ["Music", "SFX"]:
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			AudioServer.add_bus()
			bus_index = AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(bus_index, bus_name)
		AudioServer.set_bus_send(bus_index, "Master")
		AudioServer.set_bus_volume_db(bus_index, 0.0)
