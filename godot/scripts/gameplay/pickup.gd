class_name ReconstructedPickup
extends CharacterBody2D

signal collected(pickup: ReconstructedPickup, fighter: ReconstructedFighter)

var pickup_kind := "crate"
var powerup_id := -1
var lifetime := 0.0
var collected_once := false
var crate_open_time := 0.0

const CRATE_OPEN_FRAMES := 73.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	$Collector.body_entered.connect(_on_body_entered)
	queue_redraw()


func configure(kind: String, spawn_position: Vector2, next_powerup_id := -1) -> void:
	pickup_kind = kind
	powerup_id = next_powerup_id
	global_position = spawn_position
	add_to_group("battle_pickups")
	if pickup_kind == "crate":
		add_to_group("weapon_crates")
	queue_redraw()


func _physics_process(delta: float) -> void:
	lifetime += delta
	if pickup_kind == "crate":
		velocity.y = minf(630.0, velocity.y + 1078.0 * delta)
		move_and_slide()
		_update_crate_interaction(delta)
	else:
		rotation += delta * 1.8
	if lifetime >= (10.0 if pickup_kind == "crate" else 400.0 / 35.0):
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if collected_once or not body is ReconstructedFighter:
		return
	var fighter := body as ReconstructedFighter
	if fighter.lives <= 0:
		return
	if pickup_kind == "crate":
		return
	_collect(fighter)


func _update_crate_interaction(delta: float) -> void:
	var eligible: Array[ReconstructedFighter] = []
	for body: Node2D in $Collector.get_overlapping_bodies():
		if body is ReconstructedFighter:
			var fighter := body as ReconstructedFighter
			if fighter.lives > 0 and fighter.wants_crate_pickup():
				eligible.append(fighter)
	if crate_open_time <= 0.0 and eligible.is_empty():
		return
	crate_open_time = minf(CRATE_OPEN_FRAMES / 35.0, crate_open_time + delta)
	queue_redraw()
	if crate_open_time >= CRATE_OPEN_FRAMES / 35.0 and not eligible.is_empty():
		_collect(eligible[0])


func _collect(fighter: ReconstructedFighter) -> void:
	if collected_once:
		return
	collected_once = true
	collected.emit(self, fighter)
	queue_free()


func _draw() -> void:
	if pickup_kind == "crate":
		draw_rect(Rect2(-20, -18, 40, 36), Color("9a6032"), true)
		draw_rect(Rect2(-20, -18, 40, 36), Color("f1c071"), false, 3.0)
		draw_line(Vector2(-18, -16), Vector2(18, 16), Color("6b3b20"), 3.0)
		if crate_open_time > 0.0:
			var open_ratio := crate_open_time / (CRATE_OPEN_FRAMES / 35.0)
			draw_line(Vector2(-20, -18), Vector2(20, -18 - 12 * open_ratio), Color("f1c071"), 4.0)
		draw_line(Vector2(18, -16), Vector2(-18, 16), Color("6b3b20"), 3.0)
	else:
		var colors := [
			Color("ff5b5b"), Color("e8e8e8"), Color("55b8ff"),
			Color("ffb938"), Color("7ff087"), Color("f765ff"), Color("63ffe8")
		]
		draw_circle(Vector2.ZERO, 16.0, colors[clampi(powerup_id, 0, 6)])
		draw_arc(Vector2.ZERO, 19.0, 0.0, TAU, 24, Color.WHITE, 3.0)
