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
	CHALLENGE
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

const CUSTOM_MODE_IDS: Array[int] = [1, 2, 3, 4, 5, 6, 10, 11, 12, 13]
const GUN_GAME_SEQUENCE: Array[int] = [
	2, 29, 19, 46, 13, 51, 50, 11, 38, 33, 58, 62, 66, 65, 44
]
const REVERSE_GUN_GAME_SEQUENCE: Array[int] = [
	55, 11, 16, 41, 66, 56, 75, 50, 85, 46, 71, 68, 31, 1
]

var current_screen: Screen = Screen.MAIN_MENU
var session_kind: SessionKind = SessionKind.CUSTOM
var map_number := 1
var game_mode := 1
var total_lives := 5
var player_count := 2
var ai_player_count := 1
var player_weapons: Array[int] = [1, 2, 1, 1]
var mission_number := 0
var challenge_number := 0
var battle_roster: Array[Dictionary] = []
var custom_crates_enabled := true
var custom_powerups_enabled := true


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


func configure_custom_battle(next_map: int, next_mode: int, next_lives := 10) -> void:
	configure_battle(next_map, next_mode, next_lives, 4, 3)
	if next_mode == 2:
		player_count = 2
		ai_player_count = 1
	elif next_mode == 5:
		player_count = 1
		ai_player_count = 0
		total_lives = 5
	elif next_mode == 12:
		player_count = 2
		ai_player_count = 1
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
			"name": "P%d" % (index + 1),
			"weaponId": weapon_id,
			"color": index,
			"perk": 0,
			"team": team,
			"isAi": index > 0
		})


func gun_game_sequence() -> Array[int]:
	if game_mode == 4:
		return GUN_GAME_SEQUENCE
	if game_mode == 10:
		return REVERSE_GUN_GAME_SEQUENCE
	return []


func crates_enabled() -> bool:
	if session_kind == SessionKind.CHALLENGE:
		return false
	if session_kind == SessionKind.CAMPAIGN:
		return bool(AssetRegistry.campaign_mission(mission_number).get("crates", true))
	return custom_crates_enabled and game_mode != 4 and game_mode != 10


func powerups_enabled() -> bool:
	if session_kind == SessionKind.CHALLENGE:
		return false
	if session_kind == SessionKind.CAMPAIGN:
		return bool(AssetRegistry.campaign_mission(mission_number).get("powerups", true))
	return custom_powerups_enabled and not game_mode in [2, 4, 5, 10]


func start_campaign(next_mission: int) -> bool:
	var mission := AssetRegistry.campaign_mission(next_mission)
	if mission.is_empty():
		return false
	session_kind = SessionKind.CAMPAIGN
	mission_number = next_mission
	challenge_number = 0
	map_number = int(mission.get("mapId", 1))
	game_mode = 1
	total_lives = maxi(1, int(mission.get("lives", 5)))
	battle_roster = [{
		"playerNumber": 1,
		"name": "P1",
		"weaponId": 8 if next_mission == 8 else player_weapons[0],
		"color": 0,
		"perk": 0,
		"team": 1,
		"isAi": false,
		"lives": 1 if next_mission == 13 else total_lives
	}]
	var opponents: Array = mission.get("opponents", [])
	for opponent_value: Variant in opponents:
		var opponent: Dictionary = opponent_value
		battle_roster.append({
			"playerNumber": int(opponent.get("slot", battle_roster.size() + 1)),
			"name": String(opponent.get("name", "AI")),
			"weaponId": int(opponent.get("weaponId", 1)),
			"color": int(opponent.get("color", battle_roster.size() + 1)),
			"perk": int(opponent.get("perk", 0)),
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
		"name": "P1",
		"weaponId": int(challenge.get("weaponId", 8)),
		"color": 0,
		"perk": 0,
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
			"name": "P%d" % (index + 1),
			"weaponId": player_weapons[index],
			"color": index,
			"perk": 0,
			"team": index + 1,
			"isAi": index >= player_count - ai_player_count
		})
	return entries


func session_label() -> String:
	match session_kind:
		SessionKind.CAMPAIGN:
			return "战役 %d" % mission_number
		SessionKind.CHALLENGE:
			return "挑战 %d" % challenge_number
		_:
			return "自定义模式 %d" % game_mode
