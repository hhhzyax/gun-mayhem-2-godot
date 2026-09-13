extends Node

signal screen_changed(screen: Screen)

enum Screen {
	MAIN_MENU,
	CHALLENGES,
	CAMPAIGN,
	OPTIONS,
	CUSTOM_GAME,
	CREDITS,
	ARMORY,
	PLAYER_SETUP,
	GAME
}

enum SessionKind {
	CUSTOM,
	CAMPAIGN,
	CHALLENGE,
	WEAPON_TEST
}

const SCREEN_NAMES: Dictionary = {
	Screen.MAIN_MENU: "main_menu",
	Screen.CHALLENGES: "challenges",
	Screen.CAMPAIGN: "campaign",
	Screen.OPTIONS: "options",
	Screen.CUSTOM_GAME: "custom_game",
	Screen.CREDITS: "credits",
	Screen.ARMORY: "armory",
	Screen.PLAYER_SETUP: "player_setup",
	Screen.GAME: "game"
}

const CUSTOM_MODE_IDS: Array[int] = [1, 3, 5, 2, 4, 10, 11]
const GUN_GAME_SEQUENCE: Array[int] = [
	2, 29, 19, 46, 13, 51, 50, 11, 38, 33, 58, 62, 66, 65, 44
]
const REVERSE_GUN_GAME_SEQUENCE: Array[int] = [
	55, 11, 16, 41, 66, 56, 75, 50, 85, 46, 71, 68, 31, 1
]
const CONTROL_ACTIONS: Array[String] = ["up", "left", "down", "right", "fire", "special"]
const AS_KEYCODE_TO_GODOT: Dictionary = {
	38: KEY_UP, 37: KEY_LEFT, 40: KEY_DOWN, 39: KEY_RIGHT,
	90: KEY_Z, 88: KEY_X,
	87: KEY_W, 65: KEY_A, 83: KEY_S, 68: KEY_D,
	84: KEY_T, 89: KEY_Y,
	111: KEY_KP_DIVIDE, 103: KEY_KP_7, 104: KEY_KP_8,
	105: KEY_KP_9, 106: KEY_KP_MULTIPLY, 109: KEY_KP_SUBTRACT,
	101: KEY_KP_5, 97: KEY_KP_1, 98: KEY_KP_2,
	99: KEY_KP_3, 96: KEY_KP_0, 110: KEY_KP_PERIOD
}

var current_screen: Screen = Screen.MAIN_MENU
var session_kind: SessionKind = SessionKind.CUSTOM
var map_number := 1
var game_mode := 1
var total_lives := 5
var player_count := 2
var ai_player_count := 1
var player_names: Array[String] = ["Player 1", "Player 2", "Player 3", "Player 4"]
var player_colors: Array[int] = [15, 4, 18, 9]
var player_weapons: Array[int] = [2, 4, 1, 3]
var player_perks: Array[int] = [1, 1, 1, 1]
var player_shirts: Array[int] = [3, 4, 5, 15]
var player_hats: Array[int] = [4, 9, 5, 44]
var player_eyes: Array[int] = [1, 1, 2, 11]
var mission_number := 0
var challenge_number := 0
var campaign_coop_enabled := false
var battle_roster: Array[Dictionary] = []
var custom_crates_enabled := true
var custom_powerups_enabled := true


func _ready() -> void:
	call_deferred("_install_default_multiplayer_controls")


func _install_default_multiplayer_controls() -> void:
	reload_player_profiles()
	var layouts: Array = AssetRegistry.gameplay_config.get("defaultControls", [])
	if layouts.size() != 4:
		return
	for player_index in 4:
		var layout: Array = layouts[player_index]
		for action_index in mini(6, layout.size()):
			var action_name := "p%d_%s" % [player_index + 1, CONTROL_ACTIONS[action_index]]
			if not InputMap.has_action(action_name):
				InputMap.add_action(action_name)
			if InputMap.action_get_events(action_name).is_empty():
				var event := InputEventKey.new()
				event.physical_keycode = AS_KEYCODE_TO_GODOT.get(int(layout[action_index]), KEY_NONE)
				if event.physical_keycode != KEY_NONE:
					InputMap.action_add_event(action_name, event)


func set_screen(next_screen: Screen) -> void:
	if next_screen == current_screen:
		return
	current_screen = next_screen
	screen_changed.emit(current_screen)


func screen_name(screen: Screen = current_screen) -> String:
	return SCREEN_NAMES.get(screen, "unknown")


func configure_battle(
	next_map: int,
	next_mode: int = 1,
	next_lives: int = 5,
	next_players: int = 2,
	next_ai_players: int = 1
) -> void:
	session_kind = SessionKind.CUSTOM
	mission_number = 0
	challenge_number = 0
	battle_roster.clear()
	map_number = clampi(next_map, 1, 21)
	game_mode = next_mode
	total_lives = maxi(1, next_lives)
	player_count = clampi(next_players, 2, 4)
	ai_player_count = clampi(next_ai_players, 0, player_count - 1)


func configure_custom_battle(
	next_map: int,
	next_mode: int,
	next_lives := 10,
	human_players := 1,
	total_players := 4
) -> void:
	var requested_players := clampi(total_players, 2, 4)
	var requested_humans := clampi(human_players, 1, requested_players)
	configure_battle(next_map, next_mode, next_lives, requested_players, requested_players - requested_humans)
	if next_mode == 2:
		player_count = 2
		ai_player_count = 2 - mini(2, requested_humans)
	elif next_mode == 5:
		player_count = 1
		ai_player_count = 0
		total_lives = 5
	elif next_mode == 12:
		player_count = 2
		ai_player_count = 2 - mini(2, requested_humans)
		total_lives = 5
	for index in player_count:
		var team := index + 1
		if next_mode == 3:
			team = 1 if index % 2 == 0 else 2
		elif next_mode == 5 or next_mode == 12:
			team = 1
		var weapon_id := player_weapons[index]
		if next_mode == 2:
			weapon_id = 9
		elif next_mode == 4:
			weapon_id = GUN_GAME_SEQUENCE[0]
		elif next_mode == 10:
			weapon_id = REVERSE_GUN_GAME_SEQUENCE[0]
		battle_roster.append({
			"playerNumber": index + 1,
			"name": player_names[index],
			"weaponId": weapon_id,
			"color": player_colors[index] - 1,
			"perk": player_perks[index],
			"shirt": player_shirts[index],
			"hat": player_hats[index],
			"eyes": player_eyes[index],
			"team": team,
			"isAi": index >= player_count - ai_player_count
		})


func configure_weapon_test(weapon_id: int) -> void:
	session_kind = SessionKind.WEAPON_TEST
	mission_number = 0
	challenge_number = 0
	map_number = 13
	game_mode = 1
	total_lives = 1000
	player_count = 2
	ai_player_count = 1
	battle_roster = [
		{
			"playerNumber": 1,
			"name": player_names[0],
			"weaponId": clampi(weapon_id, 1, 86),
			"color": player_colors[0] - 1,
			"perk": 0,
			"shirt": player_shirts[0],
			"hat": player_hats[0],
			"eyes": player_eyes[0],
			"team": 1,
			"isAi": false,
			"lives": 1000
		},
		{
			"playerNumber": 2,
			"name": "Dummy",
			"weaponId": 2,
			"color": 11,
			"perk": 0,
			"shirt": 1,
			"hat": 1,
			"eyes": 7,
			"team": 2,
			"isAi": true,
			"lives": 1000
		}
	]


func gun_game_sequence() -> Array[int]:
	if game_mode == 4:
		return GUN_GAME_SEQUENCE
	if game_mode == 10:
		return REVERSE_GUN_GAME_SEQUENCE
	return []


func crates_enabled() -> bool:
	if session_kind == SessionKind.WEAPON_TEST:
		return false
	if session_kind == SessionKind.CHALLENGE:
		return false
	if session_kind == SessionKind.CAMPAIGN:
		return bool(AssetRegistry.campaign_mission(mission_number).get("crates", true))
	return custom_crates_enabled and game_mode != 4 and game_mode != 10


func powerups_enabled() -> bool:
	if session_kind == SessionKind.WEAPON_TEST:
		return false
	if session_kind == SessionKind.CHALLENGE:
		return false
	if session_kind == SessionKind.CAMPAIGN:
		return bool(AssetRegistry.campaign_mission(mission_number).get("powerups", true))
	return custom_powerups_enabled and not game_mode in [2, 4, 5, 10]


func start_campaign(next_mission: int, coop_enabled := false) -> bool:
	var mission := AssetRegistry.campaign_mission(next_mission)
	if mission.is_empty():
		return false
	session_kind = SessionKind.CAMPAIGN
	mission_number = next_mission
	campaign_coop_enabled = coop_enabled and bool(mission.get("coopAllowed", false))
	challenge_number = 0
	map_number = int(mission.get("mapId", 1))
	game_mode = 1
	total_lives = maxi(1, int(mission.get("lives", 5)))
	battle_roster = [{
		"playerNumber": 1,
		"name": player_names[0],
		"weaponId": 8 if next_mission == 8 else player_weapons[0],
		"color": player_colors[0] - 1,
		"perk": 0 if next_mission in [8, 13, 16] else player_perks[0],
		"shirt": player_shirts[0],
		"hat": player_hats[0],
		"eyes": player_eyes[0],
		"team": 1,
		"isAi": false,
		"lives": 1 if next_mission == 13 else total_lives
	}]
	if campaign_coop_enabled:
		battle_roster.append({
			"playerNumber": 2,
			"name": player_names[1],
			"weaponId": 8 if next_mission == 8 else player_weapons[1],
			"color": player_colors[1] - 1,
			"perk": 0 if next_mission in [8, 13, 16] else player_perks[1],
			"shirt": player_shirts[1],
			"hat": player_hats[1],
			"eyes": player_eyes[1],
			"team": 1,
			"isAi": false,
			"lives": 1 if next_mission == 13 else total_lives
		})
	var opponents: Array = mission.get("opponents", [])
	for opponent_value: Variant in opponents:
		var opponent: Dictionary = opponent_value
		battle_roster.append({
			"playerNumber": int(opponent.get("slot", battle_roster.size() + 1)),
			"name": String(opponent.get("name", "AI")),
			"weaponId": int(opponent.get("weaponId", 1)),
			"color": int(opponent.get("color", battle_roster.size() + 1)),
			"perk": int(opponent.get("perk", 0)),
			"shirt": int(opponent.get("shirt", 1)),
			"hat": int(opponent.get("hat", 1)),
			"eyes": int(opponent.get("eyes", 1)),
			"team": int(opponent.get("team", 2)),
			"isAi": true,
			"lives": total_lives
		})
	player_count = battle_roster.size()
	ai_player_count = opponents.size()
	return true


func start_challenge(next_challenge: int) -> bool:
	var challenge := AssetRegistry.challenge(next_challenge)
	if challenge.is_empty():
		return false
	session_kind = SessionKind.CHALLENGE
	mission_number = 0
	challenge_number = next_challenge
	map_number = int(challenge.get("mapId", 1))
	game_mode = 1
	total_lives = 99999
	player_count = 1
	ai_player_count = 0
	battle_roster = [{
		"playerNumber": 1,
		"name": player_names[0],
		"weaponId": int(challenge.get("weaponId", 8)),
		"color": player_colors[0] - 1,
		"perk": 0,
		"shirt": player_shirts[0],
		"hat": player_hats[0],
		"eyes": player_eyes[0],
		"team": 1,
		"isAi": false
	}]
	return true


func battle_roster_entries() -> Array[Dictionary]:
	if not battle_roster.is_empty():
		return battle_roster
	var entries: Array[Dictionary] = []
	for index in player_count:
		entries.append({
			"playerNumber": index + 1,
			"name": player_names[index],
			"weaponId": player_weapons[index],
			"color": player_colors[index] - 1,
			"perk": player_perks[index],
			"shirt": player_shirts[index],
			"hat": player_hats[index],
			"eyes": player_eyes[index],
			"team": index + 1,
			"isAi": index >= player_count - ai_player_count
		})
	return entries


func reload_player_profiles() -> void:
	if not is_instance_valid(SaveService):
		return
	player_names.assign(SaveService.player_names)
	player_colors.assign(SaveService.player_colors)
	player_weapons.assign(SaveService.player_weapons)
	player_perks.assign(SaveService.player_perks)
	player_shirts.assign(SaveService.player_shirts)
	player_hats.assign(SaveService.player_hats)
	player_eyes.assign(SaveService.player_eyes)


func session_label() -> String:
	match session_kind:
		SessionKind.CAMPAIGN:
			return "战役 %d" % mission_number
		SessionKind.CHALLENGE:
			return "挑战 %d" % challenge_number
		SessionKind.WEAPON_TEST:
			return "武器测试"
		_:
			return "自定义模式 %d" % game_mode
