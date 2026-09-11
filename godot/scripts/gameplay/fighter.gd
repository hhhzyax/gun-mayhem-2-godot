class_name ReconstructedFighter
extends CharacterBody2D

signal fired(
	shooter: ReconstructedFighter,
	origin: Vector2,
	direction: Vector2,
	weapon: Dictionary
)
signal life_changed(fighter: ReconstructedFighter)
signal ringed_out(
	victim: ReconstructedFighter,
	killer: ReconstructedFighter
)

@export var player_number := 1
@export var weapon_id := 1
@export var lives := 5
@export var tint := Color.WHITE
@export var is_ai := false
@export var display_name := ""
@export var team_number := 0
@export var perk_id := 0
@export var damage_multiplier := 1.0

var spawn_point := Vector2.ZERO
var facing := 1.0
var ammo := 0
var fire_cooldown := 0.0
var invulnerability := 0.0
var weapon: Dictionary = {}
var physics_config: Dictionary = {}
var ai_target: ReconstructedFighter
var ai_move_axis := 0.0
var ai_wants_jump := false
var ai_wants_fire := false
var ai_think_time := 0.0
var ai_candidates: Array[ReconstructedFighter] = []
var last_hit_by: ReconstructedFighter
var last_hit_timer := 0.0
var current_level := 1
var jet_fuel := 100.0

@onready var body_sprite: Sprite2D = $BodySprite
@onready var gun_sprite: Sprite2D = $GunPivot/GunSprite
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	spawn_point = global_position
	physics_config = AssetRegistry.physics_config()
	equip_weapon(weapon_id)
	body_sprite.modulate = tint
	name_label.text = display_name if not display_name.is_empty() else "P%d" % player_number


func configure(
	next_player_number: int,
	next_spawn: Vector2,
	next_tint: Color,
	next_weapon_id: int,
	next_is_ai := false,
	next_display_name := "",
	next_team_number := 0,
	next_perk_id := 0
) -> void:
	player_number = next_player_number
	spawn_point = next_spawn
	tint = next_tint
	weapon_id = next_weapon_id
	is_ai = next_is_ai
	display_name = next_display_name
	team_number = next_team_number if next_team_number > 0 else next_player_number
	perk_id = next_perk_id
	global_position = next_spawn
	if is_node_ready():
		body_sprite.modulate = tint
		name_label.text = display_name if not display_name.is_empty() else "P%d" % player_number
		equip_weapon(weapon_id)


func equip_weapon(next_weapon_id: int) -> void:
	weapon_id = next_weapon_id
	weapon = AssetRegistry.weapon(weapon_id)
	if weapon.is_empty():
		push_error("Unknown weapon id: %d" % weapon_id)
		return
	ammo = int(weapon.get("magazineSize", 0))
	var asset_path := String(weapon.get("assetPath", ""))
	var texture := load(asset_path) as Texture2D
	if texture != null:
		gun_sprite.texture = texture
	gun_sprite.scale = Vector2(0.38, 0.38)
	life_changed.emit(self)


func _physics_process(delta: float) -> void:
	if lives <= 0:
		return
	fire_cooldown = maxf(0.0, fire_cooldown - delta)
	invulnerability = maxf(0.0, invulnerability - delta)
	last_hit_timer = maxf(0.0, last_hit_timer - delta)
	if last_hit_timer <= 0.0:
		last_hit_by = null
	var left := "p%d_left" % player_number
	var right := "p%d_right" % player_number
	var up := "p%d_up" % player_number
	var fire := "p%d_fire" % player_number
	var special := "p%d_special" % player_number
	var input_axis := 0.0
	var wants_jump := false
	var wants_fire := false
	var wants_special := false
	if is_ai:
		_update_ai(delta)
		input_axis = ai_move_axis
		wants_jump = ai_wants_jump
		wants_fire = ai_wants_fire
		wants_special = ai_wants_jump
	else:
		input_axis = Input.get_axis(left, right)
		wants_jump = Input.is_action_just_pressed(up)
		wants_fire = Input.is_action_pressed(fire)
		wants_special = Input.is_action_pressed(special)
	var gravity := float(physics_config.get("gravity", 0.88)) * 1225.0
	var acceleration := float(physics_config.get("acceleration", 0.7)) * 1225.0
	var jump_speed := float(physics_config.get("jumpPower", 13.5)) * 35.0
	var friction := float(
		physics_config.get(
			"groundFriction" if is_on_floor() else "airFriction",
			0.9
		)
	)
	velocity.y += gravity * delta
	if not is_zero_approx(input_axis):
		facing = signf(input_axis)
		velocity.x = move_toward(velocity.x, facing * 315.0, acceleration * delta)
	else:
		velocity.x *= pow(friction, delta * 35.0)
	if wants_jump and is_on_floor():
		velocity.y = -jump_speed
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
		if wants_special and jet_fuel > 0.0:
			velocity.y = minf(velocity.y, -330.0)
			jet_fuel = maxf(0.0, jet_fuel - 42.0 * delta)
		else:
			jet_fuel = minf(100.0, jet_fuel + 18.0 * delta)
	if wants_fire:
		try_fire()
	body_sprite.flip_h = facing < 0.0
	$GunPivot.scale.x = facing
	move_and_slide()


func set_ai_targets(candidates: Array[ReconstructedFighter]) -> void:
	ai_candidates = candidates
	_choose_ai_target()


func _choose_ai_target() -> void:
	var closest: ReconstructedFighter
	var closest_distance := INF
	for candidate in ai_candidates:
		if (
			candidate == self
			or candidate.lives <= 0
			or candidate.team_number == team_number
		):
			continue
		var distance := global_position.distance_squared_to(
			candidate.global_position
		)
		if distance < closest_distance:
			closest = candidate
			closest_distance = distance
	ai_target = closest


func _update_ai(delta: float) -> void:
	ai_think_time -= delta
	if ai_think_time > 0.0:
		return
	ai_think_time = 0.12
	ai_wants_jump = false
	ai_wants_fire = false
	if ai_target == null or ai_target.lives <= 0:
		_choose_ai_target()
		if ai_target == null:
			ai_move_axis = 0.0
			return
	var difference := ai_target.global_position - global_position
	facing = signf(difference.x) if absf(difference.x) > 8.0 else facing
	ai_move_axis = facing if absf(difference.x) > 105.0 else 0.0
	ai_wants_jump = (
		difference.y < -45.0
		or global_position.x < 90.0
		or global_position.x > 810.0
	)
	ai_wants_fire = absf(difference.y) < 95.0 and absf(difference.x) < 620.0


func try_fire() -> bool:
	if fire_cooldown > 0.0 or weapon.is_empty():
		return false
	if ammo <= 0:
		ammo = int(weapon.get("magazineSize", 0))
		fire_cooldown = 0.45
		life_changed.emit(self)
		return false
	ammo -= 1
	fire_cooldown = float(weapon.get("rateOfFireFrames", 10)) / 35.0
	var recoil := float(weapon.get("recoil", 0.0))
	velocity.x -= facing * recoil * 35.0
	var muzzle := global_position + Vector2(34.0 * facing, -24.0)
	fired.emit(self, muzzle, Vector2(facing, 0.0), weapon)
	life_changed.emit(self)
	return true


func apply_hit(direction: Vector2, power: float, shooter: Node) -> void:
	if invulnerability > 0.0 or shooter == self:
		return
	if shooter is ReconstructedFighter:
		last_hit_by = shooter as ReconstructedFighter
		last_hit_timer = 6.0
	velocity += direction.normalized() * power * 14.0 * damage_multiplier
	velocity.y -= power * 2.5 * damage_multiplier


func can_receive_hit_from(shooter_node: Node) -> bool:
	if shooter_node == self:
		return false
	if shooter_node is ReconstructedFighter:
		return (shooter_node as ReconstructedFighter).team_number != team_number
	return true


func ring_out() -> void:
	if invulnerability > 0.0 or lives <= 0:
		return
	var killer := last_hit_by
	last_hit_by = null
	last_hit_timer = 0.0
	lives -= 1
	ringed_out.emit(self, killer)
	life_changed.emit(self)
	if lives <= 0:
		hide()
		set_physics_process(false)
		return
	global_position = spawn_point
	velocity = Vector2.ZERO
	invulnerability = 1.25


func advance_gun_game(sequence: Array[int]) -> bool:
	current_level += 1
	if current_level > sequence.size():
		return true
	equip_weapon(sequence[current_level - 1])
	return false


func status_text() -> String:
	var weapon_name := String(weapon.get("displayName", "?"))
	var status := "%s 生命:%d  %s  %d/%d" % [
		display_name if not display_name.is_empty() else "P%d" % player_number,
		lives,
		weapon_name,
		ammo,
		int(weapon.get("magazineSize", 0))
	]
	if GameState.session_kind == GameState.SessionKind.CUSTOM and (
		GameState.game_mode == 4 or GameState.game_mode == 10
	):
		status += "  等级:%d" % current_level
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
		status += "  燃料:%d%%" % roundi(jet_fuel)
	return status
