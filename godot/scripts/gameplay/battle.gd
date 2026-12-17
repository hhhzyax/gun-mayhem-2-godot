class_name ReconstructedBattle
extends Node2D

const FIGHTER_SCENE := preload("res://scenes/gameplay/fighter.tscn")
const BULLET_SCENE := preload("res://scenes/gameplay/bullet.tscn")
const CHALLENGE_TARGET_SCENE := preload(
	"res://scenes/gameplay/challenge_target.tscn"
)
const GRENADE_SCENE := preload("res://scenes/gameplay/grenade.tscn")
const PICKUP_SCENE := preload("res://scenes/gameplay/pickup.tscn")
const SPAWN_POINTS: Array[Vector2] = [
	Vector2(310, 420),
	Vector2(590, 420),
	Vector2(230, 315),
	Vector2(670, 315)
]
const FIGHTER_COLORS: Array[Color] = [
	Color(0.35, 0.7, 1.0),
	Color(1.0, 0.42, 0.32),
	Color(0.45, 0.92, 0.4),
	Color(0.95, 0.78, 0.25),
	Color(0.72, 0.46, 0.95),
	Color(0.3, 0.9, 0.9),
	Color(1.0, 0.55, 0.82),
	Color(0.72, 0.9, 1.0),
	Color(0.95, 0.95, 0.95),
	Color(0.48, 0.48, 0.52),
	Color(0.62, 0.35, 0.2),
	Color(0.18, 0.62, 0.34),
	Color(0.9, 0.24, 0.32),
	Color(0.2, 0.34, 0.82),
	Color(1.0, 0.64, 0.2),
	Color(0.62, 0.22, 0.75),
	Color(0.12, 0.74, 0.75),
	Color(0.75, 0.82, 0.28)
]
const CAMERA_START := Vector2(450.0, 300.0)
const CAMERA_X_BOUNDS := Vector2(-100.0, 1000.0)
const CAMERA_Y_BOUNDS := Vector2(50.0, 500.0)
const END_COUNTDOWN_FRAMES := 72.0

var fighters: Array[ReconstructedFighter] = []
var round_finished := false
var map_number := 1
var challenge_definition: Dictionary = {}
var challenge_waves: Array = []
var challenge_wave_index := -1
var challenge_targets: Array[ReconstructedChallengeTarget] = []
var challenge_elapsed := 0.0
var challenge_finished := false
var survival_players: Array[ReconstructedFighter] = []
var survival_enemies: Array[ReconstructedFighter] = []
var survival_wave := 0
var survival_rest_time := 0.0
var survival_resting := false
var platform_nodes: Array[StaticBody2D] = []
var pickups: Array[ReconstructedPickup] = []
var crate_time := 200.0 / 35.0
var powerup_time := 0.0
var powerup_friend_count := 0
var battle_paused := false
var offscreen_indicators: Dictionary[int, ReconstructedOffscreenIndicator] = {}
var kill_feed_entries: Array[Dictionary] = []
var hud_cards: Array[Dictionary] = []
var round_finish_age_frames := 0.0
var results_shown := false
var end_countdown_age_frames := 0.0
var countdown_textures: Array[Texture2D] = []

@onready var map_scene1: Sprite2D = $MapScene1
@onready var map_scene2: Sprite2D = $MapScene2
@onready var map_foreground: Sprite2D = $MapForeground
@onready var map_visual: Sprite2D = $MapVisual
@onready var battle_camera: Camera2D = $BattleCamera
@onready var hud_cards_layer: Control = $Interface/HudCards
@onready var hud: Label = $Interface/Hud
@onready var announcement: Label = $Interface/Announcement
@onready var countdown_sprite: Sprite2D = $Interface/Countdown
@onready var offscreen_indicator_layer: Node2D = $Interface/OffscreenIndicators
@onready var kill_feed: VBoxContainer = $Interface/KillFeed
@onready var results_overlay: CanvasLayer = $ResultsOverlay
@onready var results_grid: GridContainer = $ResultsOverlay/ResultsPanel/ResultsLayout/ResultsGrid
@onready var pause_overlay: CanvasLayer = $PauseOverlay
@onready var pause_resume_button: Button = $PauseOverlay/PausePanel/PauseButtons/Resume
@onready var pause_exit_button: Button = $PauseOverlay/PausePanel/PauseButtons/Exit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	battle_camera.position = CAMERA_START
	results_overlay.visible = false
	pause_overlay.visible = false
	_load_countdown_textures()
	pause_resume_button.pressed.connect(_resume_battle)
	pause_exit_button.pressed.connect(_exit_battle)
	map_number = GameState.map_number
	_set_map(map_number)
	for entry: Dictionary in GameState.battle_roster_entries():
		var player_number := int(entry.get("playerNumber", fighters.size() + 1))
		var color_index := int(entry.get("color", player_number - 1))
		_spawn_fighter(
			player_number,
			_random_spawn_point(),
			FIGHTER_COLORS[wrapi(color_index, 0, FIGHTER_COLORS.size())],
			int(entry.get("weaponId", 1)),
			bool(entry.get("isAi", false)),
			String(entry.get("name", "P%d" % player_number)),
			int(entry.get("team", player_number)),
			int(entry.get("perk", 0)),
			int(entry.get("shirt", 1)),
			int(entry.get("hat", 1)),
			int(entry.get("eyes", 1))
		)
		fighters[-1].lives = int(entry.get("lives", GameState.total_lives))
	for fighter in fighters:
		fighter.set_ai_targets(fighters)
	if GameState.session_kind == GameState.SessionKind.CAMPAIGN:
		_apply_campaign_modifiers()
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		var challenge := AssetRegistry.challenge(GameState.challenge_number)
		fighters[0].offhand_ammo = 99999 if challenge.get("infiniteOffhand", false) else 0
		_initialize_challenge()
	elif _is_survival_mode():
		_initialize_survival()
	_build_hud_cards()
	_update_hud()


func _physics_process(_delta: float) -> void:
	if battle_paused:
		return
	_update_hud_cards()
	_update_kill_feed(_delta)
	if round_finished:
		_hide_offscreen_indicators()
		_update_results(_delta)
		return
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		challenge_elapsed += _delta
		_update_hud()
	_update_pickups(_delta)
	_update_battle_camera()
	_update_offscreen_indicators()
	for fighter in fighters:
		if fighter.lives > 0 and _is_ring_out_position(fighter.global_position):
			fighter.ring_out()
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		return
	if _is_survival_mode():
		_update_survival(_delta)
		return
	var surviving_teams: Array[int] = []
	for fighter in fighters:
		if fighter.lives > 0 and not surviving_teams.has(fighter.team_number):
			surviving_teams.append(fighter.team_number)
	var living_fighters := fighters.filter(
		func(fighter: ReconstructedFighter) -> bool:
			return fighter.lives > 0
	)
	var countdown_mode := _uses_end_countdown()
	if fighters.size() > 1 and (
		(living_fighters.size() == 1 if countdown_mode else surviving_teams.size() == 1)
	):
		var winner := living_fighters[0] as ReconstructedFighter
		if countdown_mode and not _advance_end_countdown(_delta):
			return
		_finish_winner(winner)
	elif living_fighters.size() > 1:
		_reset_end_countdown()
	elif fighters.size() > 1 and living_fighters.is_empty():
		_reset_end_countdown()
		round_finished = true
		announcement.text = "平局！按 Esc 返回"


func _uses_end_countdown() -> bool:
	return (
		GameState.session_kind == GameState.SessionKind.CUSTOM
		and GameState.game_mode != 3
		and not _is_survival_mode()
	)


func _load_countdown_textures() -> void:
	for frame in range(1, 73):
		var path := "res://assets/generated/gameplay/countdown/%02d.png" % frame
		var texture := load(path) as Texture2D
		if texture == null:
			push_error("Missing original end countdown frame: %s" % path)
			continue
		countdown_textures.append(texture)


func _advance_end_countdown(delta: float) -> bool:
	end_countdown_age_frames += delta * 35.0
	if end_countdown_age_frames >= END_COUNTDOWN_FRAMES:
		countdown_sprite.visible = false
		return true
	if countdown_textures.size() == int(END_COUNTDOWN_FRAMES):
		var frame_index := clampi(int(end_countdown_age_frames), 0, countdown_textures.size() - 1)
		countdown_sprite.texture = countdown_textures[frame_index]
		countdown_sprite.visible = true
	return false


func _reset_end_countdown() -> void:
	end_countdown_age_frames = 0.0
	countdown_sprite.visible = false


func _finish_winner(winner: ReconstructedFighter) -> void:
	round_finished = true
	countdown_sprite.visible = false
	announcement.text = "%s 胜利！按 Esc 返回" % winner.display_name
	if GameState.session_kind == GameState.SessionKind.CAMPAIGN and winner.team_number == fighters[0].team_number:
		SaveService.record_campaign_win(GameState.mission_number)
		AudioService.play_key("fanfare.wav", 0.0)


func _create_platform(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	shape_node.shape = shape
	shape_node.one_way_collision = true
	shape_node.one_way_collision_margin = 6.0
	body.add_child(shape_node)
	add_child(body)
	platform_nodes.append(body)


func _rebuild_map_platforms() -> void:
	for body in platform_nodes:
		body.queue_free()
	platform_nodes.clear()
	for rectangle_value: Variant in AssetRegistry.map_platforms(map_number):
		var rectangle: Dictionary = rectangle_value
		_create_platform(
			Vector2(float(rectangle.get("x", 0.0)), float(rectangle.get("y", 0.0))),
			Vector2(
				float(rectangle.get("width", 1.0)),
				float(rectangle.get("height", 1.0))
			)
		)


func _spawn_fighter(
	player_number: int,
	spawn: Vector2,
	color: Color,
	weapon_id: int,
	is_ai: bool,
	display_name := "",
	team_number := 0,
	perk_id := 0,
	shirt_id := 1,
	hat_id := 1,
	eyes_id := 1
) -> void:
	var fighter := FIGHTER_SCENE.instantiate() as ReconstructedFighter
	fighter.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fighter)
	fighter.configure(
		player_number,
		spawn,
		color,
		weapon_id,
		is_ai,
		display_name,
		team_number,
		perk_id,
		shirt_id,
		hat_id,
		eyes_id
	)
	fighter.fired.connect(_on_fighter_fired)
	fighter.life_changed.connect(_on_life_changed)
	fighter.ringed_out.connect(_on_fighter_ringed_out)
	fighter.offhand_used.connect(_on_fighter_offhand_used)
	fighters.append(fighter)
	_create_offscreen_indicator(fighter)


func _on_fighter_fired(
	shooter: ReconstructedFighter,
	origin: Vector2,
	direction: Vector2,
	weapon: Dictionary
) -> void:
	var pellet_count := int(weapon.get("pelletCount", 1))
	var projectile_type := String(weapon.get("projectileType", "normal"))
	for pellet in pellet_count:
		var angle := 0.0
		if pellet_count > 1:
			angle = deg_to_rad(-float(pellet_count) / 1.9 + float(pellet) * 2.0)
		var bullet := BULLET_SCENE.instantiate() as ReconstructedBullet
		bullet.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(bullet)
		var texture_key := projectile_type
		if texture_key == "pellet":
			texture_key = "pellet"
		elif not texture_key in ["instagib", "minigun"]:
			texture_key = "normal"
		var texture_path := String(
			AssetRegistry.gameplay_config.get("assets", {})
				.get("bullets", {})
				.get(texture_key, "")
		)
		var shot_power := float(weapon.get("firepower", 1.0))
		if pellet_count == 1:
			shot_power += float(randi_range(-4, 3))
		var shot_origin := origin
		if pellet_count == 1:
			shot_origin.y += randf_range(
				-7.0 if projectile_type == "minigun" else -3.0,
				7.0 if projectile_type == "minigun" else 3.0
			)
		var projectile_speed := 875.0
		var projectile_lifetime := -1.0
		if projectile_type == "pellet":
			projectile_speed = float(randi_range(22, 27)) * 35.0
			projectile_lifetime = (10.0 if shot_power >= 7.0 else 12.0) / 35.0
		bullet.launch(
			shot_origin,
			direction.rotated(angle),
			shot_power,
			shooter,
			texture_path,
			projectile_type,
			projectile_speed,
			projectile_lifetime
		)


func _on_fighter_offhand_used(
	shooter: ReconstructedFighter,
	origin: Vector2,
	initial_velocity: Vector2,
	fuse: float,
	offhand_kind: String
) -> void:
	if offhand_kind == "self_explosion":
		AudioService.play_random("explosion", 4)
		_apply_explosion(origin, shooter, "grenade")
		shooter.force_ring_out()
		return
	var grenade := GRENADE_SCENE.instantiate() as ReconstructedGrenade
	grenade.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(grenade)
	grenade.launch(origin, initial_velocity, shooter, fuse, offhand_kind)
	grenade.exploded.connect(_on_grenade_exploded)
	AudioService.play_random("drop", 3)


func _on_grenade_exploded(grenade: ReconstructedGrenade) -> void:
	AudioService.play_random("explosion", 4)
	_apply_explosion(
		grenade.global_position,
		grenade.shooter,
		grenade.grenade_kind
	)


func _apply_explosion(
	origin: Vector2,
	shooter: ReconstructedFighter,
	explosion_kind: String
) -> void:
	for fighter in fighters:
		if fighter.lives > 0:
			fighter.apply_explosion(origin, shooter, explosion_kind)


func _update_pickups(delta: float) -> void:
	for index in range(pickups.size() - 1, -1, -1):
		if not is_instance_valid(pickups[index]):
			pickups.remove_at(index)
	if GameState.crates_enabled():
		crate_time += delta
		if crate_time >= 350.0 / 35.0:
			spawn_crate()
			crate_time = 0.0
	if GameState.powerups_enabled():
		powerup_time += delta
		if powerup_time >= 550.0 / 35.0:
			spawn_powerup()
			powerup_time = 0.0


func spawn_crate(at_position := Vector2.INF) -> ReconstructedPickup:
	var spawn_position := at_position
	if not spawn_position.is_finite():
		var area := AssetRegistry.map_drop_area(map_number)
		spawn_position = Vector2(
			float(area.get("x", 80.0)) + randf() * float(area.get("width", 740.0)),
			-300.0
		)
	return _spawn_pickup("crate", spawn_position, -1)


func spawn_powerup(at_position := Vector2.INF, forced_id := -1) -> ReconstructedPickup:
	var powerup_id := forced_id
	if powerup_id < 0:
		powerup_id = randi_range(0, 6)
		while powerup_id == 1 or (GameState.game_mode == 11 and powerup_id == 3):
			powerup_id = randi_range(0, 6)
		if powerup_id == 4 and powerup_friend_count > 0:
			powerup_id = 2
	var spawn_position := at_position
	if not spawn_position.is_finite():
		var rectangles := AssetRegistry.map_platforms(map_number)
		var platform: Dictionary = rectangles.pick_random()
		var half_width := float(platform.get("width", 100.0)) * 0.5
		spawn_position = Vector2(
			float(platform.get("x", 450.0)) + randf_range(-half_width + 20.0, half_width - 20.0),
			float(platform.get("y", 300.0)) - float(platform.get("height", 20.0)) * 0.5 - 28.0
		)
	return _spawn_pickup("powerup", spawn_position, powerup_id)


func _spawn_pickup(kind: String, spawn_position: Vector2, powerup_id: int) -> ReconstructedPickup:
	var pickup := PICKUP_SCENE.instantiate() as ReconstructedPickup
	pickup.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(pickup)
	pickup.configure(kind, spawn_position, powerup_id)
	pickup.collected.connect(_on_pickup_collected)
	pickups.append(pickup)
	return pickup


func _on_pickup_collected(pickup: ReconstructedPickup, fighter: ReconstructedFighter) -> void:
	if pickup.pickup_kind == "crate":
		fighter.register_crate()
		AudioService.play_key("bolt2.wav", 0.0)
		var weapon_id := randi_range(10, 86)
		if GameState.game_mode == 2:
			weapon_id = 9
		elif fighter.perk_id == 12:
			weapon_id = 44
		elif fighter.perk_id == 4 and randi_range(0, 2) == 0:
			weapon_id = 55
		fighter.equip_weapon(weapon_id)
	else:
		fighter.register_powerup()
		AudioService.play_key("ding.wav", 0.0)
		if pickup.powerup_id == 4:
			call_deferred("_spawn_powerup_friend", fighter)
		else:
			fighter.grant_powerup(pickup.powerup_id)
	_update_hud()


func _spawn_powerup_friend(owner: ReconstructedFighter) -> void:
	if not is_instance_valid(owner):
		return
	powerup_friend_count += 1
	_spawn_fighter(
		20 + powerup_friend_count,
		owner.global_position + Vector2(45.0, -20.0),
		owner.tint.lightened(0.18),
		owner.weapon_id,
		true,
		"Clone %d" % powerup_friend_count,
		owner.team_number,
		owner.perk_id,
		owner.shirt_id,
		owner.hat_id,
		owner.eyes_id
	)
	fighters[-1].lives = 1
	fighters[-1].seeks_pickups = false
	for candidate in fighters:
		candidate.set_ai_targets(fighters)


func _on_life_changed(_fighter: ReconstructedFighter) -> void:
	for fighter in fighters:
		fighter.set_ai_targets(fighters)
	_update_hud()


func _apply_campaign_modifiers() -> void:
	var mission := AssetRegistry.campaign_mission(GameState.mission_number)
	for fighter in fighters:
		fighter.damage_multiplier = float(mission.get(
			"missionMultiplier" if fighter.is_ai else "playerMultiplier",
			1.0
		))
		if fighter.is_ai and GameState.mission_number == 6:
			fighter.set_campaign_stealth(true)
		if fighter.is_ai and GameState.mission_number == 11:
			fighter.set_campaign_permanent_mini(true)
		if fighter.is_ai and GameState.mission_number == 14:
			fighter.movement_speed_multiplier = 2.0
	if GameState.mission_number == 8 and not fighters.is_empty():
		fighters[0].offhand_ammo = 99999


func _on_fighter_ringed_out(
	victim: ReconstructedFighter,
	killer: ReconstructedFighter
) -> void:
	_reset_end_countdown()
	victim.spawn_point = _random_spawn_point()
	if killer != null:
		killer.award_score(kill_score(victim, killer))
	if (
		GameState.session_kind == GameState.SessionKind.CUSTOM
		and (GameState.game_mode == 4 or GameState.game_mode == 10)
		and killer != null
	):
		if killer.advance_gun_game(GameState.gun_game_sequence()):
			round_finished = true
			announcement.text = "%s 完成全部武器！按 Esc 返回" % killer.display_name
	_push_kill_feed(kill_feed_text(victim, killer))


func kill_score(
	victim: ReconstructedFighter,
	killer: ReconstructedFighter
) -> int:
	if killer == null:
		return 0
	if (
		GameState.session_kind == GameState.SessionKind.CUSTOM
		and GameState.game_mode in [4, 10]
	):
		return 0
	if victim.respawn_age_frames < 120.0:
		return 200
	if victim.greedy_kill_window:
		return 300
	if victim.last_hit_was_grenade:
		return 500
	return 100


func kill_feed_text(
	victim: ReconstructedFighter,
	killer: ReconstructedFighter
) -> String:
	if killer == null:
		return victim.display_name
	if victim.respawn_age_frames < 120.0:
		return "%s CHEAPSHOT'd %s" % [killer.display_name, victim.display_name]
	if victim.greedy_kill_window:
		return "%s GREEDYKILLED %s" % [killer.display_name, victim.display_name]
	if victim.last_hit_was_grenade:
		return "%s EXPLODED %s" % [killer.display_name, victim.display_name]
	return "%s KILLED %s" % [killer.display_name, victim.display_name]


func _kill_feed_enabled() -> bool:
	return (
		GameState.session_kind != GameState.SessionKind.CHALLENGE
		and not _is_survival_mode()
	)


func _push_kill_feed(message: String) -> void:
	if not _kill_feed_enabled():
		return
	var label := Label.new()
	label.text = message
	label.modulate.a = 0.0
	label.add_theme_color_override("font_color", Color.WHITE)
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", 16)
	kill_feed.add_child(label)
	kill_feed_entries.append({"label": label, "ageFrames": 0.0})


func _update_kill_feed(delta: float) -> void:
	for index in range(kill_feed_entries.size() - 1, -1, -1):
		var entry := kill_feed_entries[index]
		var label := entry.get("label") as Label
		if not is_instance_valid(label):
			kill_feed_entries.remove_at(index)
			continue
		var age_frames := float(entry.get("ageFrames", 0.0)) + delta * 35.0
		entry["ageFrames"] = age_frames
		if age_frames <= 10.0:
			label.modulate.a = clampf(age_frames / 10.0, 0.0, 1.0)
		elif age_frames > 110.0:
			label.modulate.a = clampf((120.0 - age_frames) / 10.0, 0.0, 1.0)
		else:
			label.modulate.a = 1.0
		if age_frames >= 120.0:
			label.queue_free()
			kill_feed_entries.remove_at(index)


func result_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for fighter in fighters:
		if fighter.player_number >= 1 and fighter.player_number <= 4:
			rows.append(fighter.statistics_row())
	return rows


func _update_results(delta: float) -> void:
	if GameState.session_kind != GameState.SessionKind.CUSTOM or results_shown:
		return
	round_finish_age_frames += delta * 35.0
	if round_finish_age_frames >= 120.0:
		_show_results()


func _show_results() -> void:
	if results_shown:
		return
	results_shown = true
	results_overlay.visible = true
	hud.visible = false
	hud_cards_layer.visible = false
	announcement.visible = false
	kill_feed.visible = false
	for child in results_grid.get_children():
		child.queue_free()
	var headers: PackedStringArray = [
		"玩家", "击杀", "死亡", "K/D", "开火", "命中",
		"命中率", "武器箱", "强化", "拾取", "得分",
	]
	for header in headers:
		_add_result_cell(header, true)
	for row in result_rows():
		var values: PackedStringArray = [
			String(row.get("name", "")),
			str(row.get("kills", 0)),
			str(row.get("deaths", 0)),
			String(row.get("ratio", "0")),
			str(row.get("shots", 0)),
			str(row.get("hits", 0)),
			"%d%%" % int(row.get("accuracy", 0)),
			str(row.get("crates", 0)),
			str(row.get("powerups", 0)),
			str(row.get("pickups", 0)),
			str(row.get("score", 0)),
		]
		for value in values:
			_add_result_cell(value, false)


func _add_result_cell(text: String, is_header: bool) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(66.0, 30.0)
	label.add_theme_font_size_override("font_size", 15 if is_header else 14)
	label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.82, 0.12) if is_header else Color.WHITE
	)
	results_grid.add_child(label)


func _is_survival_mode() -> bool:
	return (
		GameState.session_kind == GameState.SessionKind.CUSTOM
		and (GameState.game_mode == 5 or GameState.game_mode == 12)
	)


func _initialize_survival() -> void:
	survival_players.assign(fighters)
	survival_enemies.clear()
	survival_wave = 0
	survival_rest_time = 8.0
	survival_resting = true
	announcement.text = "准备第 1 波"


func _update_survival(delta: float) -> void:
	if survival_players.all(
		func(fighter: ReconstructedFighter) -> bool: return fighter.lives <= 0
	):
		round_finished = true
		announcement.text = "生存结束　坚持到第 %d 波　按 Esc 返回" % survival_wave
		return
	var living_enemies := survival_enemies.filter(
		func(fighter: ReconstructedFighter) -> bool: return fighter.lives > 0
	)
	if not survival_resting and living_enemies.is_empty():
		if survival_wave >= 70:
			round_finished = true
			announcement.text = "完成全部 70 波！按 Esc 返回"
			return
		survival_resting = true
		survival_rest_time = 8.0
		announcement.text = "第 %d 波完成" % survival_wave
	if survival_resting:
		survival_rest_time -= delta
		if survival_rest_time <= 0.0:
			_spawn_survival_wave()
	_update_hud()


func _spawn_survival_wave() -> void:
	survival_wave += 1
	var wave := AssetRegistry.survival_wave(survival_wave)
	if wave.is_empty():
		round_finished = true
		announcement.text = "完成全部生存波次！按 Esc 返回"
		return
	survival_enemies.clear()
	var enemies: Array = wave.get("enemies", [])
	for survivor in survival_players:
		survivor.damage_multiplier = float(wave.get("playerMultiplier", 1.0))
	for index in enemies.size():
		var enemy: Dictionary = enemies[index]
		_spawn_fighter(
			10 + index,
			_random_spawn_point(),
			Color(0.92, 0.2, 0.2),
			int(enemy.get("weaponId", 1)),
			true,
			String(enemy.get("name", "Robot")),
			2,
			0
		)
		var spawned := fighters[-1]
		spawned.lives = 1
		spawned.seeks_pickups = false
		spawned.damage_multiplier = float(enemy.get("damageMultiplier", 1.0))
		survival_enemies.append(spawned)
	for fighter in fighters:
		fighter.set_ai_targets(fighters)
	survival_resting = false
	announcement.text = "第 %d 波" % survival_wave


func _initialize_challenge() -> void:
	challenge_definition = AssetRegistry.challenge(GameState.challenge_number)
	challenge_waves = challenge_definition.get("waves", [])
	challenge_wave_index = -1
	challenge_elapsed = 0.0
	challenge_finished = false
	_spawn_next_challenge_wave()


func _spawn_next_challenge_wave() -> void:
	challenge_wave_index += 1
	challenge_targets.clear()
	if challenge_wave_index >= challenge_waves.size():
		_finish_challenge()
		return
	var points: Array = challenge_waves[challenge_wave_index]
	for point_value: Variant in points:
		var point: Dictionary = point_value
		var target := CHALLENGE_TARGET_SCENE.instantiate() as ReconstructedChallengeTarget
		target.process_mode = Node.PROCESS_MODE_PAUSABLE
		add_child(target)
		target.configure(
			Vector2(float(point.get("x", 450.0)), float(point.get("y", 300.0))),
			float(challenge_definition.get("targetHealth", 50)),
			String(challenge_definition.get("targetMode", "shoot"))
		)
		target.destroyed.connect(_on_challenge_target_destroyed)
		challenge_targets.append(target)
	announcement.text = "第 %d/%d 波" % [
		challenge_wave_index + 1,
		challenge_waves.size()
	]


func _on_challenge_target_destroyed(target: ReconstructedChallengeTarget) -> void:
	challenge_targets.erase(target)
	if challenge_targets.is_empty():
		_spawn_next_challenge_wave()
	_update_hud()


func _finish_challenge() -> void:
	challenge_finished = true
	round_finished = true
	var stars := 0
	var thresholds: Array = challenge_definition.get("starThresholdSeconds", [])
	for threshold: Variant in thresholds:
		if challenge_elapsed <= float(threshold):
			stars += 1
	SaveService.record_challenge_result(GameState.challenge_number, challenge_elapsed, stars)
	AudioService.play_key("fanfare.wav", 0.0)
	announcement.text = "挑战完成 %.2f 秒　%d 星　按 Esc 返回" % [
		challenge_elapsed,
		stars
	]


func _update_hud() -> void:
	hud.text = ""
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		hud.text = "用时 %.2f 秒　波次 %d/%d　剩余目标 %d" % [
			challenge_elapsed,
			mini(challenge_wave_index + 1, challenge_waves.size()),
			challenge_waves.size(),
			challenge_targets.size()
		]
	elif _is_survival_mode():
		var survival_detail := "下一波 %.1f 秒" % maxf(0.0, survival_rest_time)
		if not survival_resting:
			survival_detail = "敌人 %d" % survival_enemies.filter(
			func(fighter: ReconstructedFighter) -> bool: return fighter.lives > 0
		).size()
		hud.text = "生存波次 %d/70　%s" % [survival_wave, survival_detail]
	hud.visible = not hud.text.is_empty()


func _build_hud_cards() -> void:
	var card_path := String(AssetRegistry.gameplay_config.get("assets", {}).get("hudCard", ""))
	var card_texture := load(card_path) as Texture2D if not card_path.is_empty() else null
	if card_texture == null:
		push_error("Missing original HUD card template")
		return
	for fighter in fighters:
		if fighter.player_number < 1 or fighter.player_number > 4:
			continue
		var holder := Control.new()
		holder.position = Vector2(-20 + (fighter.player_number - 1) * 220, 465)
		holder.size = Vector2(240, 179)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud_cards_layer.add_child(holder)
		var artwork := TextureRect.new()
		artwork.texture = card_texture
		artwork.size = Vector2(240, 179)
		artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(artwork)
		var player_name := _hud_card_label(holder, Vector2(111, 51), Vector2(112, 20), 13, Color.BLACK)
		var lives := _hud_card_label(holder, Vector2(111, 94), Vector2(38, 26), 23, Color(0.78, 0.0, 0.0))
		var ammo := _hud_card_label(holder, Vector2(153, 75), Vector2(40, 27), 21, Color(0.88, 0.5, 0.0))
		var weapon_name := _hud_card_label(holder, Vector2(154, 100), Vector2(69, 24), 10, Color.BLACK)
		hud_cards.append({
			"fighter": fighter,
			"name": player_name,
			"lives": lives,
			"ammo": ammo,
			"weapon": weapon_name
		})
	_update_hud_cards()


func _hud_card_label(parent: Control, position: Vector2, size: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.position = position
	label.size = size
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _update_hud_cards() -> void:
	for card in hud_cards:
		var fighter := card.get("fighter") as ReconstructedFighter
		if not is_instance_valid(fighter):
			continue
		(card.get("name") as Label).text = fighter.display_name
		(card.get("lives") as Label).text = str(maxi(0, fighter.lives))
		(card.get("ammo") as Label).text = "∞" if fighter.ammo >= 9999 else str(fighter.ammo)
		(card.get("weapon") as Label).text = String(fighter.weapon.get("displayName", ""))



func _set_map(next_map: int) -> void:
	map_number = wrapi(next_map - 1, 0, 21) + 1
	GameState.map_number = map_number
	for definition in [
		[map_scene1, "scene1"],
		[map_scene2, "scene2"],
		[map_foreground, "foreground"]
	]:
		var layer := definition[0] as Sprite2D
		var path := AssetRegistry.map_layer_path(map_number, String(definition[1]))
		layer.texture = load(path) as Texture2D if not path.is_empty() else null
		if layer.texture == null:
			push_error("Unable to load map layer %d/%s" % [map_number, definition[1]])
	var maps: Array = AssetRegistry.gameplay_config.get("assets", {}).get(
		"maps",
		[]
	)
	if map_number <= maps.size():
		map_visual.texture = load(String(maps[map_number - 1])) as Texture2D
	_rebuild_map_platforms()


func camera_target() -> Vector2:
	var active_fighters := fighters.filter(
		func(fighter: ReconstructedFighter) -> bool: return fighter.lives > 0
	)
	if active_fighters.is_empty():
		return battle_camera.position
	var left := (active_fighters[0] as ReconstructedFighter).global_position.x
	var right := left
	var high := (active_fighters[0] as ReconstructedFighter).global_position.y
	var low := high
	for fighter_value: Variant in active_fighters:
		var fighter := fighter_value as ReconstructedFighter
		left = minf(left, fighter.global_position.x)
		right = maxf(right, fighter.global_position.x)
		high = minf(high, fighter.global_position.y)
		low = maxf(low, fighter.global_position.y)
	left = maxf(left, CAMERA_X_BOUNDS.x)
	right = minf(right, CAMERA_X_BOUNDS.y)
	high = clampf(high, CAMERA_Y_BOUNDS.x, CAMERA_Y_BOUNDS.y)
	low = clampf(low, CAMERA_Y_BOUNDS.x, CAMERA_Y_BOUNDS.y)
	return Vector2((left + right) * 0.5, (high + low) * 0.5 + 20.0)


func _update_battle_camera() -> void:
	var target := camera_target()
	battle_camera.position = Vector2(
		roundf(battle_camera.position.x + (target.x - battle_camera.position.x) / 8.0),
		roundf(battle_camera.position.y + (target.y - battle_camera.position.y) / 8.0)
	)
	var camera_delta := battle_camera.position - CAMERA_START
	map_scene1.position = CAMERA_START + camera_delta * 0.9
	map_scene2.position = CAMERA_START + camera_delta * 0.5


func _create_offscreen_indicator(fighter: ReconstructedFighter) -> void:
	if fighter.player_number < 1 or fighter.player_number > 4:
		return
	if offscreen_indicators.has(fighter.player_number):
		return
	var indicator := ReconstructedOffscreenIndicator.new()
	offscreen_indicator_layer.add_child(indicator)
	indicator.configure(fighter, fighter.tint)
	offscreen_indicators[fighter.player_number] = indicator


func _update_offscreen_indicators() -> void:
	for indicator: ReconstructedOffscreenIndicator in offscreen_indicators.values():
		indicator.update_indicator(battle_camera.position)


func _hide_offscreen_indicators() -> void:
	for indicator: ReconstructedOffscreenIndicator in offscreen_indicators.values():
		indicator.visible = false


func _is_ring_out_position(test_position: Vector2) -> bool:
	return (
		test_position.y > 1000.0
		or test_position.x < -600.0
		or test_position.x > 1500.0
	)


func set_battle_paused(next_paused: bool) -> void:
	if battle_paused == next_paused:
		return
	battle_paused = next_paused
	pause_overlay.visible = battle_paused
	get_tree().paused = battle_paused
	if battle_paused:
		pause_resume_button.grab_focus()


func _resume_battle() -> void:
	set_battle_paused(false)


func _return_screen() -> GameState.Screen:
	match GameState.session_kind:
		GameState.SessionKind.CAMPAIGN:
			return GameState.Screen.CAMPAIGN
		GameState.SessionKind.CHALLENGE:
			return GameState.Screen.CHALLENGES
		GameState.SessionKind.WEAPON_TEST:
			return GameState.Screen.ARMORY
		_:
			return GameState.Screen.CUSTOM_GAME


func _exit_battle() -> void:
	set_battle_paused(false)
	GameState.set_screen(_return_screen())


func _exit_tree() -> void:
	if battle_paused:
		get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not event.keycode in [KEY_ESCAPE, KEY_SPACE]:
		return
	if GameState.session_kind == GameState.SessionKind.CHALLENGE or round_finished:
		_exit_battle()
	else:
		set_battle_paused(not battle_paused)
	get_viewport().set_input_as_handled()


func _random_spawn_point() -> Vector2:
	var area := AssetRegistry.map_spawn_area(map_number)
	return Vector2(
		float(area.get("x", 80.0)) + randf() * float(area.get("width", 740.0)),
		-500.0
	)
