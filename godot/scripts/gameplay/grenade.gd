class_name ReconstructedGrenade
extends CharacterBody2D

signal exploded(grenade: ReconstructedGrenade)

var shooter: ReconstructedFighter
var fuse := 1.6
var blast_power := 45.0
var was_exploded := false


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	queue_redraw()


func launch(
	origin: Vector2,
	initial_velocity: Vector2,
	next_shooter: ReconstructedFighter,
	next_fuse: float,
	next_blast_power: float
) -> void:
	global_position = origin
	velocity = initial_velocity
	shooter = next_shooter
	fuse = next_fuse
	blast_power = next_blast_power


func _physics_process(delta: float) -> void:
	fuse -= delta
	if fuse <= 0.0:
		_explode()
		return
	velocity.y += 1050.0 * delta
	var collision := move_and_collide(velocity * delta)
	if collision != null:
		velocity = velocity.bounce(collision.get_normal()) * 0.58
		if absf(velocity.y) < 35.0:
			velocity.y = 0.0


func _explode() -> void:
	if was_exploded:
		return
	was_exploded = true
	exploded.emit(self)
	queue_free()


func _draw() -> void:
	draw_circle(Vector2.ZERO, 9.0, Color(0.16, 0.18, 0.14))
	draw_circle(Vector2(-2.0, -2.0), 3.0, Color(0.45, 0.52, 0.25))
