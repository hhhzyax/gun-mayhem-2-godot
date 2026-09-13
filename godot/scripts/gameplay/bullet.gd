class_name ReconstructedBullet
extends Area2D

var travel_velocity := Vector2.ZERO
var power := 1.0
var shooter: Node
var team := 0
var lifetime := -1.0
var projectile_type := "normal"


func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func launch(
	origin: Vector2,
	direction: Vector2,
	next_power: float,
	next_shooter: Node,
	texture_path: String,
	next_projectile_type := "normal",
	next_speed := 875.0,
	next_lifetime := -1.0
) -> void:
	global_position = origin
	power = next_power
	shooter = next_shooter
	projectile_type = next_projectile_type
	travel_velocity = direction.normalized() * next_speed
	lifetime = next_lifetime
	rotation = direction.angle()
	if not texture_path.is_empty():
		var texture := load(texture_path) as Texture2D
		if texture != null:
			$Sprite2D.texture = texture


func _physics_process(delta: float) -> void:
	global_position += travel_velocity * delta
	if lifetime >= 0.0:
		lifetime -= delta
		if lifetime <= 0.0:
			queue_free()
	if global_position.x < -600.0 or global_position.x > 1500.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == shooter:
		return
	if body.has_method("can_receive_hit_from") and not body.can_receive_hit_from(shooter):
		return
	var registered_hit := false
	if projectile_type == "instagib" and body.has_method("apply_instagib"):
		body.apply_instagib(shooter, travel_velocity.normalized(), power)
		registered_hit = true
		AudioService.play_random("hit", 2)
	elif body.has_method("apply_hit"):
		var combo_count := int(body.apply_hit(
			travel_velocity.normalized(),
			power,
			shooter,
			0.3 if projectile_type == "minigun" else 0.33
		))
		registered_hit = projectile_type != "pellet" or combo_count == 1
		if projectile_type != "pellet" or combo_count == 1:
			AudioService.play_random("hit", 2)
	if registered_hit and is_instance_valid(shooter):
		shooter.register_hit()
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.has_method("can_receive_hit_from") and not area.can_receive_hit_from(shooter):
		return
	if area.has_method("apply_hit"):
		area.apply_hit(travel_velocity.normalized(), power, shooter)
		AudioService.play_random("hit", 2)
		queue_free()
