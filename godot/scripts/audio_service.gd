extends Node

var _music_player: AudioStreamPlayer
var _active_sfx: Array[AudioStreamPlayer] = []
var _audio_paths: Dictionary = {}
var _music_key := ""
var sound_enabled := true
var music_enabled := true


func _ready() -> void:
	var headless := DisplayServer.get_name() == "headless"
	sound_enabled = SaveService.sound_enabled and not headless
	music_enabled = SaveService.music_enabled and not headless
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Music"
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)
	_audio_paths = AssetRegistry.gameplay_config.get("assets", {}).get("audio", {})


func play_music(stream: AudioStream, volume_db := 0.0) -> void:
	if not music_enabled:
		return
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()


func stop_music() -> void:
	_music_player.stop()


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled and DisplayServer.get_name() != "headless"
	if not music_enabled:
		stop_music()
	elif not _music_key.is_empty():
		var restart_key := _music_key
		_music_key = ""
		play_music_key(restart_key)


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled and DisplayServer.get_name() != "headless"


func play_sfx(stream: AudioStream, volume_db := 0.0) -> void:
	if not sound_enabled:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.finished.connect(_release_sfx.bind(player))
	_active_sfx.append(player)
	add_child(player)
	player.play()


func sound_path(key: String) -> String:
	return String(_audio_paths.get(key, ""))


func play_key(key: String, volume_db := -6.0) -> bool:
	var path := sound_path(key)
	if path.is_empty():
		return false
	var stream := load(path) as AudioStream
	if stream == null:
		return false
	play_sfx(stream, volume_db)
	return true


func play_random(prefix: String, count: int, volume_db := 0.0) -> bool:
	return play_key("%s%d.wav" % [prefix, randi_range(1, count)], volume_db)


func play_weapon(weapon: Dictionary) -> bool:
	return play_key(String(weapon.get("fireSound", "")), -6.0)


func play_music_key(key: String, volume_db := -12.0) -> bool:
	if _music_key == key and _music_player.playing:
		return true
	var path := sound_path(key)
	if path.is_empty():
		return false
	var stream := load(path) as AudioStream
	if stream == null:
		return false
	_music_key = key
	play_music(stream, volume_db)
	return true


func _on_music_finished() -> void:
	if _music_player.stream != null:
		_music_player.play()


func _release_sfx(player: AudioStreamPlayer) -> void:
	_active_sfx.erase(player)
	player.queue_free()


func _exit_tree() -> void:
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	for player in _active_sfx:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	_active_sfx.clear()
