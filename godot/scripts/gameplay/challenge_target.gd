class_name ReconstructedChallengeTarget
extends Area2D

signal destroyed(target: ReconstructedChallengeTarget)

var health := 50.0
var maximum_health := 50.0
var touch_only := false
var was_destroyed := false


func _ready() -> void:
	collision_layer = 2
	body_entered.connect(_on_body_entered)
	queue_redraw()


func configure(target_position: Vector2, target_health: float, target_mode: String) -> void:
	global_position = target_position
	touch_only = target_mode == "touch"
	maximum_health = maxf(1.0, target_health)
	health = maximum_health
	collision_mask = 2 if touch_only else 0
	queue_redraw()


func can_receive_hit_from(_shooter: Node) -> bool:
	return not touch_only and not was_destroyed


func apply_hit(_direction: Vector2, power: float, _shooter: Node) -> void:
	if touch_only or was_destroyed:
		return
	health -= power
	queue_redraw()
	if health <= 0.0:
		_destroy()


func _on_body_entered(body: Node) -> void:
	if touch_only and body is ReconstructedFighter and not body.is_ai:
		_destroy()


func _destroy() -> void:
	if was_destroyed:
		return
	was_destroyed = true
	destroyed.emit(self)
	queue_free()


func _draw() -> void:
	var ratio := clampf(health / maximum_health, 0.0, 1.0)
	draw_circle(Vector2.ZERO, 24.0, Color(0.08, 0.09, 0.11, 0.96))
	draw_circle(Vector2.ZERO, 20.0, Color(0.92, 0.18, 0.12))
	draw_circle(Vector2.ZERO, 12.0, Color(0.96, 0.94, 0.82))
	draw_circle(Vector2.ZERO, 5.0, Color(0.95, 0.72, 0.08))
	if not touch_only:
		draw_rect(Rect2(-24.0, 28.0, 48.0, 5.0), Color(0.13, 0.13, 0.13))
		draw_rect(Rect2(-24.0, 28.0, 48.0 * ratio, 5.0), Color(0.2, 0.9, 0.3))
