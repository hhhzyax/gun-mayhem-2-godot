class_name ReconstructedBattle
extends Node2D

const FIGHTER_SCENE := preload("res://scenes/gameplay/fighter.tscn")
const BULLET_SCENE := preload("res://scenes/gameplay/bullet.tscn")
const CHALLENGE_TARGET_SCENE := preload(
	"res://scenes/gameplay/challenge_target.tscn"
)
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
	Color(0.3, 0.9, 0.9)
]

var fighters: Array[ReconstructedFighter] = []
var round_finished := false
var map_number := 1
var challenge_definition: Dictionary = {}
var challenge_waves: Array = []
var challenge_wave_index := -1
var challenge_targets: Array[ReconstructedChallengeTarget] = []
var challenge_elapsed := 0.0
var challenge_finished := false

@onready var map_visual: Sprite2D = $MapVisual
@onready var hud: Label = $Interface/Hud
@onready var announcement: Label = $Interface/Announcement


func _ready() -> void:
	map_number = GameState.map_number
	_set_map(map_number)
	_create_platform(Vector2(450, 472), Vector2(500, 24))
	_create_platform(Vector2(250, 365), Vector2(180, 18))
	_create_platform(Vector2(650, 365), Vector2(180, 18))
	_create_platform(Vector2(450, 270), Vector2(180, 18))
	for entry: Dictionary in GameState.battle_roster_entries():
		var player_number := int(entry.get("playerNumber", fighters.size() + 1))
		var color_index := int(entry.get("color", player_number - 1))
		_spawn_fighter(
			player_number,
			SPAWN_POINTS[clampi(player_number - 1, 0, SPAWN_POINTS.size() - 1)],
			FIGHTER_COLORS[wrapi(color_index, 0, FIGHTER_COLORS.size())],
			int(entry.get("weaponId", 1)),
			bool(entry.get("isAi", false)),
			String(entry.get("name", "P%d" % player_number)),
			int(entry.get("team", player_number)),
			int(entry.get("perk", 0))
		)
	for fighter in fighters:
		fighter.lives = GameState.total_lives
		fighter.set_ai_targets(fighters)
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		_initialize_challenge()
	_update_hud()


func _physics_process(_delta: float) -> void:
	if round_finished:
		return
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		challenge_elapsed += _delta
		_update_hud()
	for fighter in fighters:
		if fighter.lives > 0 and (
			fighter.global_position.y > 650
			or fighter.global_position.x < -60
			or fighter.global_position.x > 960
		):
			fighter.ring_out()
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		return
	var surviving_teams: Array[int] = []
	for fighter in fighters:
		if fighter.lives > 0 and not surviving_teams.has(fighter.team_number):
			surviving_teams.append(fighter.team_number)
	if fighters.size() > 1 and surviving_teams.size() == 1:
		round_finished = true
		var winner := fighters.filter(
			func(fighter: ReconstructedFighter) -> bool:
				return fighter.lives > 0
		)[0] as ReconstructedFighter
		announcement.text = "%s 胜利！按 Esc 返回" % winner.display_name


func _create_platform(center: Vector2, size: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = center
	body.collision_layer = 1
	body.collision_mask = 0
	var shape_node := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	shape_node.shape = shape
	body.add_child(shape_node)
	var visual := Polygon2D.new()
	var half := size * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y)
	])
	visual.color = Color(0.11, 0.13, 0.16, 0.92)
	body.add_child(visual)
	add_child(body)


func _spawn_fighter(
	player_number: int,
	spawn: Vector2,
	color: Color,
	weapon_id: int,
	is_ai: bool,
	display_name := "",
	team_number := 0,
	perk_id := 0
) -> void:
	var fighter := FIGHTER_SCENE.instantiate() as ReconstructedFighter
	add_child(fighter)
	fighter.configure(
		player_number,
		spawn,
		color,
		weapon_id,
		is_ai,
		display_name,
		team_number,
		perk_id
	)
	fighter.fired.connect(_on_fighter_fired)
	fighter.life_changed.connect(_on_life_changed)
	fighters.append(fighter)


func _on_fighter_fired(
	shooter: ReconstructedFighter,
	origin: Vector2,
	direction: Vector2,
	weapon: Dictionary
) -> void:
	var pellet_count := int(weapon.get("pelletCount", 1))
	for pellet in pellet_count:
		var angle := 0.0
		if pellet_count > 1:
			angle = deg_to_rad(
				-7.0 + 14.0 * float(pellet) / float(pellet_count - 1)
			)
		var bullet := BULLET_SCENE.instantiate() as ReconstructedBullet
		add_child(bullet)
		var texture_path := String(
			AssetRegistry.gameplay_config.get("assets", {})
				.get("bullets", {})
				.get("pellet" if pellet_count > 1 else "normal", "")
		)
		bullet.launch(
			origin,
			direction.rotated(angle),
			float(weapon.get("firepower", 1.0)),
			shooter,
			texture_path
		)


func _on_life_changed(_fighter: ReconstructedFighter) -> void:
	for fighter in fighters:
		fighter.set_ai_targets(fighters)
	_update_hud()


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
	announcement.text = "挑战完成 %.2f 秒　%d 星　按 Esc 返回" % [
		challenge_elapsed,
		stars
	]


func _update_hud() -> void:
	var lines: PackedStringArray = []
	for fighter in fighters:
		lines.append(fighter.status_text())
	hud.text = "%s　地图 %d/21\n%s" % [
		GameState.session_label(),
		map_number,
		"\n".join(lines)
	]
	if GameState.session_kind == GameState.SessionKind.CHALLENGE:
		hud.text += "\n用时 %.2f 秒　波次 %d/%d　剩余目标 %d" % [
			challenge_elapsed,
			mini(challenge_wave_index + 1, challenge_waves.size()),
			challenge_waves.size(),
			challenge_targets.size()
		]
	else:
		hud.text += "\n地图 %d/21　Q/E切换地图　[/]切换P1武器" % map_number


func _set_map(next_map: int) -> void:
	map_number = wrapi(next_map - 1, 0, 21) + 1
	GameState.map_number = map_number
	var maps: Array = AssetRegistry.gameplay_config.get("assets", {}).get(
		"maps",
		[]
	)
	if map_number <= maps.size():
		map_visual.texture = load(String(maps[map_number - 1])) as Texture2D


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_Q:
			if GameState.session_kind == GameState.SessionKind.CUSTOM:
				_set_map(map_number - 1)
				_update_hud()
		KEY_E:
			if GameState.session_kind == GameState.SessionKind.CUSTOM:
				_set_map(map_number + 1)
				_update_hud()
		KEY_BRACKETLEFT:
			if GameState.session_kind == GameState.SessionKind.CUSTOM:
				_cycle_weapon(fighters[0], -1)
		KEY_BRACKETRIGHT:
			if GameState.session_kind == GameState.SessionKind.CUSTOM:
				_cycle_weapon(fighters[0], 1)


func _cycle_weapon(fighter: ReconstructedFighter, direction: int) -> void:
	var next_id := wrapi(fighter.weapon_id - 1 + direction, 0, 86) + 1
	fighter.equip_weapon(next_id)
	GameState.player_weapons[fighter.player_number - 1] = next_id
	_update_hud()
