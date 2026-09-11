class_name FlashTimelinePlayer
extends Node

signal frame_changed(frame: int)
signal playback_finished

@export_range(1.0, 120.0, 1.0) var frames_per_second := 35.0
@export_range(1, 10000, 1) var frame_count := 1
@export var loop := false

var current_frame := 1
var playing := false
var _accumulator := 0.0


func _process(delta: float) -> void:
	if not playing:
		return
	_accumulator += delta
	var frame_duration := 1.0 / frames_per_second
	while _accumulator >= frame_duration and playing:
		_accumulator -= frame_duration
		advance()


func play(from_frame := 1) -> void:
	seek(from_frame)
	playing = true


func stop() -> void:
	playing = false
	_accumulator = 0.0


func seek(frame: int) -> void:
	current_frame = clampi(frame, 1, frame_count)
	frame_changed.emit(current_frame)


func advance() -> void:
	if current_frame < frame_count:
		current_frame += 1
		frame_changed.emit(current_frame)
	elif loop:
		current_frame = 1
		frame_changed.emit(current_frame)
	else:
		playing = false
		playback_finished.emit()
