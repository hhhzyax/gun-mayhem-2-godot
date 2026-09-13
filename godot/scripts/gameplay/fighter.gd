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
var reload_time := 0.0
var shield_time := 0.0
var invisibility_time := 0.0
var stealth_reveal_time := 0.0
var campaign_stealth := false
var weapon: Dictionary = {}
var default_weapon_id := 1
var physics_config: Dictionary = {}
var ai_target: ReconstructedFighter
var ai_navigation_target: Node2D
var ai_move_axis := 0.0
var ai_wants_jump := false
var ai_wants_fire := false
var ai_wants_down := false
var ai_think_time := 0.0
var ai_target_refresh_time := 0.0
var ai_candidates: Array[ReconstructedFighter] = []
var seeks_pickups := true
var last_hit_by: ReconstructedFighter
var last_hit_was_grenade := false
var greedy_kill_window := false
var respawn_age_frames := 0.0
var hit_combo_count := 0
var hit_combo_age_frames := 41.0
var kills := 0
var deaths := 0
var shots_fired := 0
var shots_hit := 0
var crates_collected := 0
var powerups_collected := 0
var score_points := 0
var current_level := 1
var jet_fuel := 0.0
var offhand_ammo := 3
var remaining_air_jumps := 0
var jump_latched := false
var grenade_charging := false
var grenade_charge_frames := 1.0
var drop_through_time := 0.0
var foot_animation_frame := 0.0
var speed_boost_time := 0.0
var mini_time := 0.0
var scale_before_mini := Vector2.ONE
var mini_multiplier := 1.0
var campaign_permanent_mini := false

@onready var body_layers: Node2D = $BodyLayers
@onready var skin_parts: Node2D = $BodyLayers/SkinParts
@onready var left_foot_sprite: Sprite2D = $BodyLayers/SkinParts/LeftFoot
@onready var right_foot_sprite: Sprite2D = $BodyLayers/SkinParts/RightFoot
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
	if weapon_id >= 9:
		greedy_kill_window = true
	weapon = AssetRegistry.weapon(weapon_id)
	if weapon.is_empty():
		push_error("Unknown weapon id: %d" % weapon_id)
		return
	ammo = int(weapon.get("magazineSize", 0))
	reload_time = 0.0
	if perk_id == 7:
		ammo += ceili(float(ammo) * 0.333)
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 5:
		ammo *= 2
	if perk_id == 11 and weapon_id < 10:
		ammo = 9999
	if GameState.session_kind == GameState.SessionKind.CHALLENGE and weapon_id >= 10:
		ammo = 9999
	var initial_wait_frames := 2.0
	if weapon_id < 10 or (
		GameState.session_kind == GameState.SessionKind.CUSTOM
		and GameState.game_mode in [4, 10]
	):
		initial_wait_frames = float(weapon.get("rateOfFireFrames", 10)) + 10.0
	fire_cooldown = initial_wait_frames / 35.0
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
	var was_reloading := reload_time > 0.0
	reload_time = maxf(0.0, reload_time - delta)
	if was_reloading and reload_time <= 0.0:
		_finish_reload()
	if drop_through_time > 0.0:
		drop_through_time = maxf(0.0, drop_through_time - delta)
		if drop_through_time <= 0.0:
			set_collision_mask_value(1, true)
	shield_time = maxf(0.0, shield_time - delta)
	invisibility_time = maxf(0.0, invisibility_time - delta)
	stealth_reveal_time = maxf(0.0, stealth_reveal_time - delta)
	_update_effect_visuals(delta)
	respawn_age_frames = minf(120.0, respawn_age_frames + delta * 35.0)
	_update_hit_combo(delta)
	speed_boost_time = maxf(0.0, speed_boost_time - delta)
	_update_mini_state(delta)
	var left := "p%d_left" % player_number
	var right := "p%d_right" % player_number
	var up := "p%d_up" % player_number
	var fire := "p%d_fire" % player_number
	var special := "p%d_special" % player_number
	var down := "p%d_down" % player_number
	var input_axis := 0.0
	var wants_jump := false
	var wants_fire := false
	var wants_up_held := false
	var wants_down := false
	if is_ai:
		_update_ai(delta)
		input_axis = ai_move_axis
		wants_jump = ai_wants_jump
		wants_fire = ai_wants_fire
		wants_up_held = ai_wants_jump
		wants_down = ai_wants_down
	else:
		input_axis = Input.get_axis(left, right)
		wants_jump = Input.is_action_just_pressed(up)
		wants_fire = Input.is_action_pressed(fire)
		wants_up_held = Input.is_action_pressed(up)
		wants_down = Input.is_action_just_pressed(down)
		if Input.is_action_just_pressed(special):
			begin_offhand_charge()
		if Input.is_action_just_released(special):
			release_offhand_charge()
	if grenade_charging:
		grenade_charge_frames = minf(14.0, grenade_charge_frames + 17.5 * delta)
	var grounded := is_on_floor()
	if grounded:
		remaining_air_jumps = _maximum_air_jumps()
	if wants_down and grounded and _can_drop_through():
		drop_through_time = 0.18
		set_collision_mask_value(1, false)
		global_position.y += 5.0
	_apply_horizontal_input(input_axis, grounded, delta)
	if wants_jump:
		_perform_jump(grounded)
	if not wants_up_held:
		jump_latched = false
	_update_jetpack(delta, wants_up_held and not grounded and remaining_air_jumps <= 0 and not jump_latched)
	if wants_fire:
		try_fire()
	_apply_frame_physics(delta)
	move_and_slide()
	if is_on_floor() and absf(velocity.x) < 105.0:
		_clear_hit_attribution()
	body_layers.scale.x = 0.8 * facing
	$GunPivot.scale.x = facing
	_update_character_animation(delta)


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
	ai_navigation_target = ai_target
	if not seeks_pickups:
		return
	for node: Node in get_tree().get_nodes_in_group("battle_pickups"):
		if not is_instance_valid(node) or not (node is ReconstructedPickup):
			continue
		var pickup := node as ReconstructedPickup
		if pickup.collected_once:
			continue
		var pickup_distance := global_position.distance_squared_to(pickup.global_position)
		var priority_pickup := (
			player_number < 20
			and pickup.pickup_kind == "powerup"
			and pickup.powerup_id in [0, 3]
		)
		if priority_pickup:
			ai_navigation_target = pickup
			return
		if pickup_distance < closest_distance:
			closest_distance = pickup_distance
			ai_navigation_target = pickup


func _update_ai(delta: float) -> void:
	ai_target_refresh_time -= delta
	if ai_target_refresh_time <= 0.0:
		_choose_ai_target()
		ai_target_refresh_time = 40.0 / 35.0
	ai_think_time -= delta
	if ai_think_time > 0.0:
		return
	ai_think_time = 0.12
	ai_wants_jump = false
	ai_wants_fire = false
	ai_wants_down = false
	if ai_target == null or ai_target.lives <= 0:
		_choose_ai_target()
	var movement_target: Node2D = ai_navigation_target
	if not is_instance_valid(movement_target):
		movement_target = ai_target
	if movement_target == null:
		ai_move_axis = 0.0
		return
	var difference := movement_target.global_position - global_position
	facing = signf(difference.x) if absf(difference.x) > 8.0 else facing
	var desired_distance := 105.0 if movement_target == ai_target else 18.0
	ai_move_axis = facing if absf(difference.x) > desired_distance else 0.0
	ai_wants_jump = (
		difference.y < -45.0
		or global_position.x < 90.0
		or global_position.x > 810.0
	)
	ai_wants_down = movement_target != ai_target and difference.y > 10.0 and is_on_floor()
	if ai_target != null and movement_target == ai_target:
		var enemy_difference := ai_target.global_position - global_position
		ai_wants_fire = (
			absf(enemy_difference.y) < 95.0
			and absf(enemy_difference.x) < 620.0
			and signf(enemy_difference.x) == facing
		)


func try_fire() -> bool:
	if fire_cooldown > 0.0 or reload_time > 0.0 or weapon.is_empty() or weapon_id == 8:
		return false
	if ammo <= 0:
		return false
	var fired_weapon := weapon.duplicate(true)
	if player_number >= 1 and player_number <= 4:
		shots_fired += 1
	if ammo != 9999:
		ammo -= 1
	fire_cooldown = float(weapon.get("rateOfFireFrames", 10)) / 35.0
	var recoil := 0.0 if perk_id == 5 else float(weapon.get("recoil", 0.0))
	velocity.x -= facing * recoil * 35.0
	var projectile_type := String(fired_weapon.get("projectileType", "normal"))
	var muzzle := _projectile_origin(projectile_type)
	fired.emit(self, muzzle, Vector2(facing, 0.0), fired_weapon)
	AudioService.play_weapon(fired_weapon)
	if ammo <= 0:
		_handle_depleted_weapon()
	life_changed.emit(self)
	return true


func _projectile_origin(projectile_type: String) -> Vector2:
	var height := 25.0 if projectile_type == "minigun" else 38.0
	return global_position + Vector2(
		23.0 * facing * mini_multiplier,
		-height * mini_multiplier
	)


func apply_hit(
	direction: Vector2,
	power: float,
	shooter: Node,
	shield_push_multiplier := 0.33
) -> int:
	if shooter == self:
		return 0
	reveal_from_hit()
	var combo_count := _register_hit_combo()
	if shooter is ReconstructedFighter:
		last_hit_by = shooter as ReconstructedFighter
		last_hit_was_grenade = false
	var horizontal_direction := signf(direction.x)
	var impulse_multiplier := damage_multiplier
	if shield_time > 0.0:
		impulse_multiplier = shield_push_multiplier
	velocity.x += horizontal_direction * power * 35.0 * impulse_multiplier
	return combo_count


func can_receive_hit_from(shooter_node: Node) -> bool:
	if shooter_node == self:
		return false
	if shooter_node is ReconstructedFighter:
		return (shooter_node as ReconstructedFighter).team_number != team_number
	return true


func apply_explosion(
	origin: Vector2,
	source: ReconstructedFighter,
	explosion_kind := "grenade"
) -> void:
	var center := global_position + Vector2(0.0, -30.0)
	var difference := center - origin
	var distance := roundf(difference.length())
	if distance > 200.0:
		return
	var direction := difference.normalized() if distance > 0.0 else Vector2.RIGHT
	var horizontal_divisor := 4.0 if explosion_kind == "duck" else 5.0
	var vertical_divisor := 8.0 if explosion_kind == "duck" else 10.0
	var resistance := 0.2 if perk_id == 6 or shield_time > 0.0 else 1.0
	velocity.x += direction.x * (350.0 - distance) / horizontal_divisor * resistance * 35.0
	velocity.y += direction.y * (350.0 - distance) / vertical_divisor * resistance * 35.0
	if explosion_kind != "duck":
		if source != null and source.player_number >= 1 and source.player_number <= 4:
			last_hit_by = source
		last_hit_was_grenade = true


func apply_instagib(
	source: Node,
	direction := Vector2.ZERO,
	power := 0.0
) -> bool:
	if source == self:
		return false
	reveal_from_hit()
	_register_hit_combo()
	if source is ReconstructedFighter:
		last_hit_by = source as ReconstructedFighter
		last_hit_was_grenade = false
	velocity.x += signf(direction.x) * power * 35.0 * damage_multiplier
	if shield_time > 0.0:
		return false
	ring_out()
	return true


func _offhand_is_available() -> bool:
	if offhand_ammo <= 0:
		return false
	if GameState.session_kind == GameState.SessionKind.CUSTOM:
		if GameState.game_mode == 2:
			return false
		if GameState.game_mode in [4, 10] and not perk_id in [10, 13]:
			return false
	return true


func begin_offhand_charge() -> bool:
	if grenade_charging or not _offhand_is_available():
		return false
	if perk_id == 10:
		var duck_speed := facing * (
			70.0 + absf(velocity.x + facing * 35.0) * 1.8
		)
		_emit_offhand(Vector2(duck_speed, -175.0), 81.0 / 35.0, "duck", true)
		return true
	if perk_id == 13:
		_emit_offhand(Vector2.ZERO, 0.0, "self_explosion", false)
		return true
	grenade_charging = true
	grenade_charge_frames = 1.0
	life_changed.emit(self)
	return true


func release_offhand_charge() -> bool:
	if not grenade_charging:
		return false
	grenade_charging = false
	var launch_power := clampf(grenade_charge_frames, 1.0, 14.0)
	_emit_offhand(
		Vector2(facing * launch_power * 35.0, -launch_power * 35.0),
		51.0 / 35.0,
		"grenade",
		true
	)
	return true


func try_use_offhand() -> bool:
	if not begin_offhand_charge():
		return false
	if grenade_charging:
		return release_offhand_charge()
	return true


func _emit_offhand(
	initial_velocity: Vector2,
	fuse: float,
	offhand_kind: String,
	consume_ammo: bool
) -> void:
	if consume_ammo and offhand_ammo < 9999:
		offhand_ammo -= 1
	offhand_used.emit(
		self,
		global_position + Vector2(facing * 24.0, -32.0),
		initial_velocity,
		fuse,
		offhand_kind
	)
	life_changed.emit(self)


func _apply_perk_loadout() -> void:
	offhand_ammo = 5 if perk_id == 8 else 3
	remaining_air_jumps = _maximum_air_jumps()
	jet_fuel = 100.0 if (
		GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11
	) else 0.0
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


func _update_character_animation(delta: float) -> void:
	var walking := is_on_floor() and absf(velocity.x) > 105.0
	if walking:
		foot_animation_frame += delta * 35.0
	else:
		foot_animation_frame = 0.0
	_set_foot_animation_frame(floori(foot_animation_frame))
	var target_rotation := 0.0
	var response := 1.5
	if velocity.y <= -70.0:
		target_rotation = deg_to_rad(80.0)
		response = 3.0
	elif velocity.y >= 70.0:
		target_rotation = deg_to_rad(-10.0)
		response = 3.0
	var blend := 1.0 - pow(1.0 - 1.0 / response, delta * 35.0)
	left_foot_sprite.rotation = lerp_angle(left_foot_sprite.rotation, target_rotation, blend)
	right_foot_sprite.rotation = lerp_angle(right_foot_sprite.rotation, target_rotation, blend)


func _set_foot_animation_frame(frame_index: int) -> void:
	var animations: Dictionary = AssetRegistry.gameplay_config.get("assets", {}).get(
		"cosmetics", {}
	).get("animations", {})
	_set_animation_frame(left_foot_sprite, animations.get("leftFoot", []), frame_index)
	_set_animation_frame(right_foot_sprite, animations.get("rightFoot", []), frame_index)


func _set_animation_frame(sprite: Sprite2D, paths_value: Variant, frame_index: int) -> void:
	var paths: Array = paths_value if paths_value is Array else []
	if paths.is_empty():
		return
	_set_sprite_texture(sprite, String(paths[wrapi(frame_index, 0, paths.size())]))


func grant_powerup(powerup_id: int) -> void:
	match powerup_id:
		0:
			lives += 1
		1:
			invisibility_time = maxf(invisibility_time, 200.0 / 35.0)
		2:
			shield_time = maxf(shield_time, 300.0 / 35.0)
		3:
			jet_fuel = 100.0
		5:
			speed_boost_time = 300.0 / 35.0
		6:
			if mini_time <= 0.0:
				scale_before_mini = scale
			mini_time = 400.0 / 35.0
	life_changed.emit(self)
	queue_redraw()


func set_campaign_stealth(enabled: bool) -> void:
	campaign_stealth = enabled
	stealth_reveal_time = 0.0
	if not enabled and invisibility_time <= 0.0:
		modulate.a = 1.0


func reveal_from_hit() -> void:
	if campaign_stealth:
		stealth_reveal_time = 30.0 / 35.0


func _update_effect_visuals(delta: float) -> void:
	var target_alpha := 1.0
	if invisibility_time > 0.0 or (campaign_stealth and stealth_reveal_time <= 0.0):
		target_alpha = 0.0
	modulate.a = move_toward(modulate.a, target_alpha, 3.5 * delta)
	queue_redraw()


func set_campaign_permanent_mini(enabled: bool) -> void:
	if enabled and not campaign_permanent_mini:
		scale_before_mini = scale
	campaign_permanent_mini = enabled
	mini_time = 500.0 / 35.0 if enabled else 0.0
	if not enabled:
		mini_multiplier = 1.0
		scale = scale_before_mini


func _update_mini_state(delta: float) -> void:
	var active_this_frame := campaign_permanent_mini or mini_time > 0.0
	if campaign_permanent_mini:
		mini_time = 499.0 / 35.0
	elif active_this_frame:
		mini_time = maxf(0.0, mini_time - delta)
	if not active_this_frame:
		mini_multiplier = 1.0
		scale = scale_before_mini
		return
	var remaining_frames := roundf(mini_time * 35.0)
	var mini_scale := scale_before_mini * 0.625
	if remaining_frames > 260.0:
		mini_multiplier += (0.6 - mini_multiplier) / 6.0
		scale += (mini_scale - scale) / 3.0
	elif remaining_frames <= 40.0:
		mini_multiplier += (1.0 - mini_multiplier) / 6.0
		scale += (scale_before_mini - scale) / 3.0
	else:
		mini_multiplier = 0.6
		scale = mini_scale


func _draw() -> void:
	if shield_time <= 0.0:
		return
	var center := Vector2(0.0, -29.0)
	draw_circle(center, 32.0, Color(0.2, 0.72, 1.0, 0.12))
	draw_arc(center, 34.0, 0.0, TAU, 40, Color(0.45, 0.9, 1.0, 0.9), 3.0)


func _maximum_air_jumps() -> int:
	return 2 if perk_id == 3 else 1


func _perform_jump(grounded: bool) -> bool:
	var jump_speed := float(physics_config.get("jumpPower", 13.5)) * 35.0
	if grounded:
		velocity.y = -jump_speed
		jump_latched = true
		return true
	if remaining_air_jumps <= 0:
		return false
	if perk_id == 3 and remaining_air_jumps == 1:
		if velocity.y < -140.0:
			velocity.y -= jump_speed * 0.2
		else:
			velocity.y = -jump_speed * 0.55
	else:
		velocity.y = -jump_speed * 0.83
	remaining_air_jumps -= 1
	jump_latched = true
	return true


func _apply_horizontal_input(input_axis: float, grounded: bool, delta: float) -> void:
	if is_zero_approx(input_axis):
		return
	facing = signf(input_axis)
	var weight := float(weapon.get("weight", 1.0))
	if perk_id == 2:
		weight = 1.0
	var acceleration_per_frame := float(physics_config.get("acceleration", 0.7))
	if not grounded:
		acceleration_per_frame /= 1.1
	var speed_multiplier := 2.0 if speed_boost_time > 0.0 else 1.0
	velocity.x += (
		input_axis
		* acceleration_per_frame
		* weight
		* movement_speed_multiplier
		* speed_multiplier
		* 1225.0
		* delta
	)


func _apply_frame_physics(delta: float) -> void:
	var frame_delta := delta * 35.0
	var friction := float(physics_config.get("groundFriction", 0.93))
	velocity.x *= pow(friction, frame_delta)
	if absf(velocity.x) <= 3.5:
		velocity.x = 0.0
	velocity.y = clampf(velocity.y, -1050.0, 1050.0)
	if velocity.y < 840.0:
		velocity.y += float(physics_config.get("gravity", 0.88)) * 35.0 * frame_delta


func _update_jetpack(delta: float, active: bool) -> void:
	if jet_fuel <= 0.0 and not (
		GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11
	):
		return
	var frame_delta := delta * 35.0
	if active and jet_fuel > 0.0:
		velocity.y += (-525.0 - velocity.y) * (1.0 - pow(0.75, frame_delta))
		jet_fuel -= 1.5 * frame_delta
		if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
			jet_fuel -= 0.5 * frame_delta
	if jet_fuel > 0.0:
		jet_fuel -= 0.12 * frame_delta
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
		jet_fuel += 0.24 * frame_delta
	jet_fuel = clampf(jet_fuel, 0.0, 100.0)


func _can_drop_through() -> bool:
	for crate: Node in get_tree().get_nodes_in_group("weapon_crates"):
		if is_instance_valid(crate) and global_position.distance_to(
			(crate as Node2D).global_position
		) <= 48.0:
			return false
	var lowest_y := -INF
	for platform_value: Variant in AssetRegistry.map_platforms(GameState.map_number):
		var platform: Dictionary = platform_value
		lowest_y = maxf(lowest_y, float(platform.get("y", -INF)))
	return global_position.y < lowest_y - 10.0


func wants_crate_pickup() -> bool:
	return is_ai or Input.is_action_pressed("p%d_down" % player_number)


func _handle_depleted_weapon() -> void:
	if weapon_id < 9:
		var reload_frames := int(weapon.get("reloadFrames", 0))
		if reload_frames > 0:
			reload_time = float(reload_frames) / 35.0
		return
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode in [4, 10]:
		return
	equip_weapon(8 if (
		GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 2
	) else default_weapon_id)


func _finish_reload() -> void:
	if ammo > 0 or weapon_id >= 9:
		return
	ammo = int(weapon.get("reloadMagazineSize", weapon.get("magazineSize", 0)))
	if perk_id == 7:
		ammo += ceili(float(ammo) * 0.333)
	AudioService.play_key("pistol_slide.wav", -3.0)
	life_changed.emit(self)


func ring_out() -> void:
	_ring_out(false)


func force_ring_out() -> void:
	_ring_out(true)


func _ring_out(_force: bool) -> void:
	if lives <= 0:
		return
	var killer := last_hit_by
	if player_number >= 1 and player_number <= 4:
		deaths += 1
	if killer != null and killer.player_number >= 1 and killer.player_number <= 4:
		killer.kills += 1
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
	respawn_age_frames = 0.0
	_clear_hit_attribution()
	shield_time = 100.0 / 35.0
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		shield_time = 0.0
	elif GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 5:
		shield_time = 140.0 / 35.0
	invisibility_time = 0.0
	stealth_reveal_time = 0.0
	offhand_ammo = 5 if perk_id == 8 else 3
	grenade_charging = false
	grenade_charge_frames = 1.0
	jump_latched = false
	remaining_air_jumps = _maximum_air_jumps()
	reload_time = 0.0
	drop_through_time = 0.0
	set_collision_mask_value(1, true)
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		offhand_ammo = 99999 if GameState.challenge_number in [6, 7] else 0
	elif GameState.session_kind == GameState.SessionKind.CAMPAIGN and GameState.mission_number == 8:
		offhand_ammo = 99999
	jet_fuel = 100.0 if (
		GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11
	) else 0.0
	speed_boost_time = 0.0
	scale = scale_before_mini
	mini_multiplier = 1.0
	mini_time = 500.0 / 35.0 if campaign_permanent_mini else 0.0
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 2:
		equip_weapon(9)
	elif GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode in [4, 10]:
		var sequence := GameState.gun_game_sequence()
		equip_weapon(sequence[clampi(current_level - 1, 0, sequence.size() - 1)])
	elif perk_id == 9:
		equip_weapon(randi_range(10, 66))
	else:
		equip_weapon(default_weapon_id)


func register_hit() -> void:
	if player_number >= 1 and player_number <= 4:
		shots_hit += 1


func register_crate() -> void:
	if player_number >= 1 and player_number <= 4:
		crates_collected += 1


func register_powerup() -> void:
	if player_number >= 1 and player_number <= 4:
		powerups_collected += 1


func award_score(points: int) -> void:
	if player_number >= 1 and player_number <= 4:
		score_points += points


func accuracy_percent() -> int:
	if shots_fired <= 0:
		return 0
	return roundi(float(shots_hit) / float(shots_fired) * 100.0)


func kill_death_ratio_text() -> String:
	if deaths <= 0:
		return str(kills if kills > 0 else 0)
	return String.num(roundf(float(kills) / float(deaths) * 100.0) / 100.0, 2)


func final_score() -> int:
	return roundi(float(score_points) * float(accuracy_percent()) / 100.0)


func statistics_row() -> Dictionary:
	return {
		"name": display_name,
		"kills": kills,
		"deaths": deaths,
		"ratio": kill_death_ratio_text(),
		"shots": shots_fired,
		"hits": shots_hit,
		"accuracy": accuracy_percent(),
		"crates": crates_collected,
		"powerups": powerups_collected,
		"pickups": crates_collected + powerups_collected,
		"score": final_score(),
	}


func _clear_hit_attribution() -> void:
	last_hit_by = null
	last_hit_was_grenade = false
	greedy_kill_window = false


func _register_hit_combo() -> int:
	hit_combo_count += 1
	hit_combo_age_frames = 0.0
	return hit_combo_count


func _update_hit_combo(delta: float) -> void:
	hit_combo_age_frames = minf(41.0, hit_combo_age_frames + delta * 35.0)
	if hit_combo_age_frames > 40.0:
		hit_combo_count = 0


func advance_gun_game(sequence: Array[int]) -> bool:
	current_level += 1
	if current_level > sequence.size():
		return true
	equip_weapon(sequence[current_level - 1])
	return false


func status_text() -> String:
	var weapon_name := String(weapon.get("displayName", "?"))
	var status := "%s 生命:%d  %s  %s/%d" % [
		display_name if not display_name.is_empty() else "P%d" % player_number,
		lives,
		weapon_name,
		"∞" if ammo == 9999 else str(ammo),
		int(weapon.get("magazineSize", 0))
	]
	if reload_time > 0.0:
		status += "  换弹 %.1fs" % reload_time
	if grenade_charging:
		status += "  手雷蓄力:%d" % roundi(grenade_charge_frames)
	if shield_time > 0.0:
		status += "  护盾:%.1fs" % shield_time
	if invisibility_time > 0.0:
		status += "  隐身:%.1fs" % invisibility_time
	if GameState.session_kind == GameState.SessionKind.CUSTOM and (
		GameState.game_mode == 4 or GameState.game_mode == 10
	):
		status += "  等级:%d" % current_level
	if GameState.session_kind == GameState.SessionKind.CUSTOM and GameState.game_mode == 11:
		status += "  燃料:%d%%" % roundi(jet_fuel)
	if offhand_ammo > 0:
		status += "  副手:%s" % ("∞" if offhand_ammo >= 9999 else str(offhand_ammo))
	return status
