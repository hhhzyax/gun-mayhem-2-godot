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
		"weaponId": player_weapons[0],
		"color": 0,
		"perk": 0,
		"team": 1,
		"isAi": false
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
			"isAi": true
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
