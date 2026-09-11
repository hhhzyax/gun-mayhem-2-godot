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
var map_number := 1
var game_mode := 1
var total_lives := 5
var player_count := 2
var ai_player_count := 1
var player_weapons: Array[int] = [1, 2, 1, 1]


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
	map_number = clampi(next_map, 1, 21)
	game_mode = next_mode
	total_lives = maxi(1, next_lives)
	player_count = clampi(next_players, 2, 4)
	ai_player_count = clampi(next_ai_players, 0, player_count - 1)
