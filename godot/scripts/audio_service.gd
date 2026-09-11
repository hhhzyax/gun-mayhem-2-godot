extends Node

var _music_player: AudioStreamPlayer
var _active_sfx: Array[AudioStreamPlayer] = []


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "Music"
	add_child(_music_player)
	_music_player.finished.connect(_on_music_finished)


func play_music(stream: AudioStream, volume_db := 0.0) -> void:
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()


func stop_music() -> void:
	_music_player.stop()


func play_sfx(stream: AudioStream, volume_db := 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.finished.connect(_release_sfx.bind(player))
	_active_sfx.append(player)
	add_child(player)
	player.play()


func _on_music_finished() -> void:
	if _music_player.stream != null:
		_music_player.play()


func _release_sfx(player: AudioStreamPlayer) -> void:
	_active_sfx.erase(player)
	player.queue_free()
