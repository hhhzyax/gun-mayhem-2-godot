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
signal offhand_used(
	shooter: ReconstructedFighter,
	origin: Vector2,
	initial_velocity: Vector2,
	fuse: float,
	blast_power: float,
	offhand_kind: String
)

@export var player_number := 1
@export var weapon_id := 1
@export var lives := 5
@export var tint := Color.WHITE
@export var is_ai := false
@export var display_name := ""
@export var team_number := 0
@export var perk_id := 0
@export var shirt_id := 1
@export var hat_id := 1
@export var eyes_id := 1
@export var damage_multiplier := 1.0
@export var movement_speed_multiplier := 1.0

var spawn_point := Vector2.ZERO
var facing := 1.0
var ammo := 0
var fire_cooldown := 0.0
var invulnerability := 0.0
var weapon: Dictionary = {}
var default_weapon_id := 1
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
var offhand_ammo := 3
var remaining_air_jumps := 0
var speed_boost_time := 0.0
var mini_time := 0.0
var scale_before_mini := Vector2.ONE

@onready var body_layers: Node2D = $BodyLayers
@onready var skin_parts: Node2D = $BodyLayers/SkinParts
@onready var shirt_sprite: Sprite2D = $BodyLayers/Shirt
@onready var eyes_sprite: Sprite2D = $BodyLayers/Eyes
@onready var hat_sprite: Sprite2D = $BodyLayers/Hat
@onready var gun_sprite: Sprite2D = $GunPivot/GunSprite
@onready var name_label: Label = $NameLabel


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	spawn_point = global_position
	physics_config = AssetRegistry.physics_config()
	default_weapon_id = weapon_id
	equip_weapon(weapon_id)
	skin_parts.modulate = tint
	_apply_cosmetics()
	name_label.text = display_name if not display_name.is_empty() else "P%d" % player_number
	_apply_perk_loadout()


func configure(
	next_player_number: int,
	next_spawn: Vector2,
	next_tint: Color,
	next_weapon_id: int,
	next_is_ai := false,
	next_display_name := "",
	next_team_number := 0,
	next_perk_id := 0,
	next_shirt_id := 1,
	next_hat_id := 1,
	next_eyes_id := 1
) -> void:
	player_number = next_player_number
	spawn_point = next_spawn
	tint = next_tint
	weapon_id = next_weapon_id
	default_weapon_id = next_weapon_id
	is_ai = next_is_ai
	display_name = next_display_name
	team_number = next_team_number if next_team_number > 0 else next_player_number
	perk_id = next_perk_id
	shirt_id = next_shirt_id
	hat_id = next_hat_id
	eyes_id = next_eyes_id
	global_position = next_spawn
	if is_node_ready():
		skin_parts.modulate = tint
		_apply_cosmetics()
		name_label.text = display_name if not display_name.is_empty() else "P%d" % player_number
		equip_weapon(weapon_id)
		_apply_perk_loadout()


func equip_weapon(next_weapon_id: int) -> void:
	weapon_id = next_weapon_id
	weapon = AssetRegistry.weapon(weapon_id)
	if weapon.is_empty():
		push_error("Unknown weapon id: %d" % weapon_id)
		return
	ammo = int(weapon.get("magazineSize", 0))
	if perk_id == 11 and weapon_id < 10:
		ammo = 9999
	if perk_id == 7:
		ammo += ceili(float(ammo) * 0.333)
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 5:
		ammo *= 2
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
	speed_boost_time = maxf(0.0, speed_boost_time - delta)
	if mini_time > 0.0:
		mini_time = maxf(0.0, mini_time - delta)
		if mini_time <= 0.0:
			scale = scale_before_mini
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
	var wants_up_held := false
	if is_ai:
		_update_ai(delta)
		input_axis = ai_move_axis
		wants_jump = ai_wants_jump
		wants_fire = ai_wants_fire
		wants_special = ai_wants_jump
		wants_up_held = ai_wants_jump
	else:
		input_axis = Input.get_axis(left, right)
		wants_jump = Input.is_action_just_pressed(up)
		wants_fire = Input.is_action_pressed(fire)
		wants_special = Input.is_action_pressed(special)
		wants_up_held = Input.is_action_pressed(up)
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
		var weight := float(weapon.get("weight", 1.0))
		if perk_id == 2:
			weight = 1.0
		velocity.x = move_toward(
			velocity.x,
			facing * 315.0 * weight * movement_speed_multiplier * (1.5 if speed_boost_time > 0.0 else 1.0),
			acceleration * delta
		)
	else:
		velocity.x *= pow(friction, delta * 35.0)
	if wants_jump and is_on_floor():
		velocity.y = -jump_speed
		remaining_air_jumps = 2 if perk_id == 3 else 0
	elif wants_jump and remaining_air_jumps > 0:
		velocity.y = -jump_speed * 0.82
		remaining_air_jumps -= 1
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
		if wants_up_held and not is_on_floor() and jet_fuel > 0.0:
			velocity.y = minf(velocity.y, -330.0)
			jet_fuel = maxf(0.0, jet_fuel - 42.0 * delta)
		else:
			jet_fuel = minf(100.0, jet_fuel + 18.0 * delta)
	if wants_fire:
		try_fire()
	if not is_ai and Input.is_action_just_pressed(special):
		try_use_offhand()
	move_and_slide()
	body_layers.scale.x = 0.8 * facing
	$GunPivot.scale.x = facing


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
	var recoil := 0.0 if perk_id == 5 else float(weapon.get("recoil", 0.0))
	velocity.x -= facing * recoil * 35.0
	var muzzle := global_position + Vector2(34.0 * facing, -24.0)
	fired.emit(self, muzzle, Vector2(facing, 0.0), weapon)
	AudioService.play_weapon(weapon)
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


func apply_explosion(origin: Vector2, power: float, source: ReconstructedFighter) -> void:
	var difference := global_position - origin
	var distance := maxf(30.0, difference.length())
	var resistance := 0.35 if perk_id == 6 or invulnerability > 0.0 else 1.0
	velocity += difference.normalized() * power * (220.0 / distance) * resistance
	velocity.y -= power * (90.0 / distance) * resistance
	if source != self:
		last_hit_by = source
		last_hit_timer = 6.0


func apply_instagib(source: Node) -> bool:
	if invulnerability > 0.0 or source == self:
		return false
	if source is ReconstructedFighter:
		last_hit_by = source as ReconstructedFighter
		last_hit_timer = 6.0
	ring_out()
	return true


func try_use_offhand() -> bool:
	if offhand_ammo <= 0:
		return false
	if GameState.session_kind == GameState.SessionKind.CUSTOM:
		if GameState.game_mode == 2:
			return false
		if GameState.game_mode in [4, 10] and not perk_id in [10, 13]:
			return false
	var initial_velocity := Vector2(facing * 350.0, -300.0)
	var fuse := 1.6
	var power := 45.0
	var offhand_kind := "grenade"
	if perk_id == 10:
		offhand_kind = "duck"
		initial_velocity = Vector2(facing * (70.0 + absf(velocity.x) * 1.8), -175.0)
		fuse = 80.0 / 35.0
		power = 56.25
	elif perk_id == 13:
		offhand_kind = "self_explosion"
		initial_velocity = Vector2.ZERO
		fuse = 0.0
		power = 72.0
	if perk_id != 13 and offhand_ammo < 9999:
		offhand_ammo -= 1
	offhand_used.emit(
		self,
		global_position + Vector2(facing * 24.0, -32.0),
		initial_velocity,
		fuse,
		power,
		offhand_kind
	)
	life_changed.emit(self)
	return true


func _apply_perk_loadout() -> void:
	offhand_ammo = 5 if perk_id == 8 else 3
	remaining_air_jumps = 2 if perk_id == 3 else 0
	if perk_id == 9 and GameState.session_kind == GameState.SessionKind.CUSTOM and (
		GameState.game_mode != 2
		and GameState.game_mode != 4
		and GameState.game_mode != 10
	):
		equip_weapon(randi_range(10, 66))


func _apply_cosmetics() -> void:
	var cosmetics: Dictionary = AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {})
	var base: Dictionary = cosmetics.get("base", {})
	_set_sprite_texture($BodyLayers/SkinParts/Head, String(base.get("head", "")))
	_set_sprite_texture($BodyLayers/SkinParts/Body, String(base.get("body", "")))
	_set_sprite_texture($BodyLayers/SkinParts/LeftFoot, String(base.get("leftFoot", "")))
	_set_sprite_texture($BodyLayers/SkinParts/RightFoot, String(base.get("rightFoot", "")))
	_set_sprite_texture($BodyLayers/SkinParts/Hand, String(base.get("hand", "")))
	_set_cosmetic_frame(shirt_sprite, cosmetics.get("shirts", []), shirt_id)
	_set_cosmetic_frame(hat_sprite, cosmetics.get("hats", []), hat_id)
	_set_cosmetic_frame(eyes_sprite, cosmetics.get("eyes", []), eyes_id)


func _set_cosmetic_frame(sprite: Sprite2D, paths_value: Variant, frame_id: int) -> void:
	var paths: Array = paths_value if paths_value is Array else []
	if frame_id < 1 or frame_id > paths.size():
		return
	_set_sprite_texture(sprite, String(paths[frame_id - 1]))


func _set_sprite_texture(sprite: Sprite2D, resource_path: String) -> void:
	if resource_path.is_empty():
		return
	var texture := load(resource_path) as Texture2D
	if texture != null:
		sprite.texture = texture


func grant_powerup(powerup_id: int) -> void:
	match powerup_id:
		0:
			lives += 1
		1:
			invulnerability = maxf(invulnerability, 200.0 / 35.0)
		2:
			invulnerability = maxf(invulnerability, 300.0 / 35.0)
		3:
			jet_fuel = 100.0
		5:
			speed_boost_time = 300.0 / 35.0
		6:
			if mini_time <= 0.0:
				scale_before_mini = scale
				scale *= 0.5
			mini_time = 400.0 / 35.0
	life_changed.emit(self)


func ring_out() -> void:
	_ring_out(false)


func force_ring_out() -> void:
	_ring_out(true)


func _ring_out(force: bool) -> void:
	if (invulnerability > 0.0 and not force) or lives <= 0:
		return
	var killer := last_hit_by
	last_hit_by = null
	last_hit_timer = 0.0
	lives -= 1
	AudioService.play_random("die", 4)
	ringed_out.emit(self, killer)
	life_changed.emit(self)
	if lives <= 0:
		hide()
		set_physics_process(false)
		return
	_reset_for_respawn()


func _reset_for_respawn() -> void:
	global_position = spawn_point
	velocity = Vector2.ZERO
	invulnerability = 100.0 / 35.0
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		invulnerability = 0.0
	elif GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 5:
		invulnerability = 140.0 / 35.0
	offhand_ammo = 5 if perk_id == 8 else 3
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		offhand_ammo = 99999 if GameState.challenge_number in [6, 7] else 0
	elif GameState.session_kind == GameState.SessionKind.CAMPAIGN and GameState.mission_number == 8:
		offhand_ammo = 99999
	jet_fuel = 100.0 if (
		GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11
	) else 0.0
	speed_boost_time = 0.0
	if mini_time > 0.0:
		scale = scale_before_mini
	mini_time = 0.0
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 2:
		equip_weapon(9)
	elif GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode in [4, 10]:
		var sequence := GameState.gun_game_sequence()
		equip_weapon(sequence[clampi(current_level - 1, 0, sequence.size() - 1)])
	elif perk_id == 9:
		equip_weapon(randi_range(10, 66))
	else:
		equip_weapon(default_weapon_id)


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
	if offhand_ammo > 0:
		status += "  副手:%s" % ("∞" if offhand_ammo >= 9999 else str(offhand_ammo))
	return status
