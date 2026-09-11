class_name ReconstructedBattle
extends Node2D

const FIGHTER_SCENE := preload("res://scenes/gameplay/fighter.tscn")
const BULLET_SCENE := preload("res://scenes/gameplay/bullet.tscn")

var fighters: Array[ReconstructedFighter] = []
var round_finished := false
var map_number := 1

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
	_spawn_fighter(
		1,
		Vector2(310, 420),
		Color(0.35, 0.7, 1.0),
		GameState.player_weapons[0],
		false
	)
	_spawn_fighter(
		2,
		Vector2(590, 420),
		Color(1.0, 0.42, 0.32),
		GameState.player_weapons[1],
		GameState.ai_player_count >= 1
	)
	for fighter in fighters:
		fighter.lives = GameState.total_lives
		fighter.set_ai_targets(fighters)
	_update_hud()


func _physics_process(_delta: float) -> void:
	if round_finished:
		return
	for fighter in fighters:
		if fighter.lives > 0 and (
			fighter.global_position.y > 650
			or fighter.global_position.x < -60
			or fighter.global_position.x > 960
		):
			fighter.ring_out()
	var survivors := fighters.filter(
		func(fighter: ReconstructedFighter) -> bool: return fighter.lives > 0
	)
	if survivors.size() == 1:
		round_finished = true
		announcement.text = "P%d 胜利！按 Esc 返回" % survivors[0].player_number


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
	is_ai: bool
) -> void:
	var fighter := FIGHTER_SCENE.instantiate() as ReconstructedFighter
	add_child(fighter)
	fighter.configure(player_number, spawn, color, weapon_id, is_ai)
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
	_update_hud()


func _update_hud() -> void:
	var lines: PackedStringArray = []
	for fighter in fighters:
		lines.append(fighter.status_text())
	hud.text = "\n".join(lines)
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
			_set_map(map_number - 1)
			_update_hud()
		KEY_E:
			_set_map(map_number + 1)
			_update_hud()
		KEY_BRACKETLEFT:
			_cycle_weapon(fighters[0], -1)
		KEY_BRACKETRIGHT:
			_cycle_weapon(fighters[0], 1)


func _cycle_weapon(fighter: ReconstructedFighter, direction: int) -> void:
	var next_id := wrapi(fighter.weapon_id - 1 + direction, 0, 86) + 1
	fighter.equip_weapon(next_id)
	GameState.player_weapons[fighter.player_number - 1] = next_id
	_update_hud()
