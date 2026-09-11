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


func set_screen(next_screen: Screen) -> void:
	if next_screen == current_screen:
		return
	current_screen = next_screen
	screen_changed.emit(current_screen)


func screen_name(screen: Screen = current_screen) -> String:
	return SCREEN_NAMES.get(screen, "unknown")
