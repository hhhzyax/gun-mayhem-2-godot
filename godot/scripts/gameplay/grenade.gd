class_name ReconstructedGrenade
extends CharacterBody2D

signal exploded(grenade: ReconstructedGrenade)

var shooter: ReconstructedFighter
var fuse := 1.6
var was_exploded := false
var grenade_kind := "grenade"


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	queue_redraw()


func launch(
	origin: Vector2,
	initial_velocity: Vector2,
	next_shooter: ReconstructedFighter,
	next_fuse: float,
	next_kind := "grenade"
) -> void:
	global_position = origin
	velocity = initial_velocity
	shooter = next_shooter
	fuse = next_fuse
	grenade_kind = next_kind
	queue_redraw()


func _physics_process(delta: float) -> void:
	fuse -= delta
	if grenade_kind == "duck" and fuse <= 0.0:
		_explode()
		return
	if grenade_kind == "duck":
		if velocity.x > 70.0:
			velocity.x += (70.0 - velocity.x) / 10.0
		elif velocity.x < -70.0:
			velocity.x += (-70.0 - velocity.x) / 10.0
	velocity.y += (1078.0 if grenade_kind == "duck" else 1225.0) * delta
	var collision := move_and_collide(velocity * delta)
	if collision != null:
		if grenade_kind == "duck":
			velocity.y *= -0.4
		else:
			velocity = velocity.bounce(collision.get_normal()) * 0.4
		if absf(velocity.y) < 35.0:
			velocity.y = 0.0
	if (
		grenade_kind == "grenade"
		and fuse <= 0.0
		and absf(velocity.x) < 35.0
		and absf(velocity.y) < 35.0
	):
		_explode()
	elif not Rect2(-500, -500, 1900, 1400).has_point(global_position):
		queue_free()


func _explode() -> void:
	if was_exploded:
		return
	was_exploded = true
	exploded.emit(self)
	queue_free()


func _draw() -> void:
	if grenade_kind == "duck":
		draw_circle(Vector2.ZERO, 10.0, Color(1.0, 0.83, 0.08))
		draw_circle(Vector2(8.0, -4.0), 6.0, Color(1.0, 0.88, 0.16))
		draw_polygon(
			PackedVector2Array([Vector2(13, -4), Vector2(21, -1), Vector2(13, 1)]),
			PackedColorArray([Color(1.0, 0.42, 0.08)])
		)
		draw_circle(Vector2(10.0, -6.0), 1.2, Color.BLACK)
	else:
		draw_circle(Vector2.ZERO, 9.0, Color(0.16, 0.18, 0.14))
		draw_circle(Vector2(-2.0, -2.0), 3.0, Color(0.45, 0.52, 0.25))
