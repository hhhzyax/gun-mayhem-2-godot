extends Node

const SAVE_PATH := "user://savegame.json"
const SCHEMA_VERSION := 1
const DEFAULT_CONTROLS: Array = [
	[KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT, KEY_Z, KEY_X],
	[KEY_W, KEY_A, KEY_S, KEY_D, KEY_T, KEY_Y],
	[KEY_KP_DIVIDE, KEY_KP_7, KEY_KP_8, KEY_KP_9, KEY_KP_MULTIPLY, KEY_KP_SUBTRACT],
	[KEY_KP_5, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_0, KEY_KP_PERIOD]
]

var persistence_enabled := true
var music_enabled := true
var sound_enabled := true
var quality_level := 2
var control_keys: Array = []
var unlocked_mission := 1
var challenge_best_seconds: Array[float] = []
var challenge_stars: Array[int] = []
var player_names: Array[String] = []
var player_colors: Array[int] = []
var player_weapons: Array[int] = []
var player_perks: Array[int] = []
var player_shirts: Array[int] = []
var player_hats: Array[int] = []
var player_eyes: Array[int] = []
var custom_map := 1
var custom_mode := 1
var custom_lives := 10
var custom_human_players := 1
var custom_total_players := 4
var custom_crates_enabled := true
var custom_powerups_enabled := true


func _ready() -> void:
	persistence_enabled = DisplayServer.get_name() != "headless"
	reset(false)
	load_data()


func reset(write_file := true) -> void:
	music_enabled = true
	sound_enabled = true
	quality_level = 2
	control_keys = DEFAULT_CONTROLS.duplicate(true)
	unlocked_mission = 1
	challenge_best_seconds.assign([-1.0, -1.0, -1.0, -1.0, -1.0, -1.0, -1.0])
	challenge_stars.assign([0, 0, 0, 0, 0, 0, 0])
	player_names.assign(["Player 1", "Player 2", "Player 3", "Player 4"])
	player_colors.assign([15, 4, 18, 9])
	player_weapons.assign([2, 4, 1, 3])
	player_perks.assign([1, 1, 1, 1])
	player_shirts.assign([3, 4, 5, 15])
	player_hats.assign([4, 9, 5, 44])
	player_eyes.assign([1, 1, 2, 11])
	custom_map = 1
	custom_mode = 1
	custom_lives = 10
	custom_human_players = 1
	custom_total_players = 4
	custom_crates_enabled = true
	custom_powerups_enabled = true
	if write_file:
		save_data()


func load_data() -> bool:
	if not persistence_enabled or not FileAccess.file_exists(SAVE_PATH):
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		return false
	var data := parsed as Dictionary
	if int(data.get("schemaVersion", 0)) != SCHEMA_VERSION:
		return false
	music_enabled = bool(data.get("musicEnabled", true))
	sound_enabled = bool(data.get("soundEnabled", true))
	quality_level = clampi(int(data.get("qualityLevel", 2)), 1, 3)
	var saved_controls: Variant = data.get("controlKeys", [])
	if saved_controls is Array and saved_controls.size() == 4:
		for player_index in 4:
			if saved_controls[player_index] is Array and saved_controls[player_index].size() == 6:
				for action_index in 6:
					var key := int(saved_controls[player_index][action_index])
					if key != KEY_NONE:
						control_keys[player_index][action_index] = key
	unlocked_mission = clampi(int(data.get("unlockedMission", 1)), 1, 16)
	_copy_float_array(data.get("challengeBestSeconds", []), challenge_best_seconds, -1.0)
	_copy_int_array(data.get("challengeStars", []), challenge_stars, 0)
	if data.has("playerNames"):
		_copy_string_array(data.get("playerNames", []), player_names)
	if data.has("playerColors"):
		_copy_int_array(data.get("playerColors", []), player_colors, 1)
	if data.has("playerWeapons"):
		_copy_int_array(data.get("playerWeapons", []), player_weapons, 1)
	if data.has("playerPerks"):
		_copy_int_array(data.get("playerPerks", []), player_perks, 1)
	if data.has("playerShirts"):
		_copy_int_array(data.get("playerShirts", []), player_shirts, 1)
	if data.has("playerHats"):
		_copy_int_array(data.get("playerHats", []), player_hats, 1)
	if data.has("playerEyes"):
		_copy_int_array(data.get("playerEyes", []), player_eyes, 1)
	for index in 4:
		player_names[index] = player_names[index].strip_edges().substr(0, 18)
		if player_names[index].is_empty():
			player_names[index] = "Player %d" % (index + 1)
		player_colors[index] = clampi(player_colors[index], 1, 18)
		player_weapons[index] = clampi(player_weapons[index], 1, 86)
		player_perks[index] = clampi(player_perks[index], 1, 13)
		player_shirts[index] = clampi(player_shirts[index], 1, 27)
		player_hats[index] = clampi(player_hats[index], 1, 48)
		player_eyes[index] = clampi(player_eyes[index], 1, 12)
	custom_map = clampi(int(data.get("customMap", 1)), 1, 21)
	custom_mode = int(data.get("customMode", 1))
	if not custom_mode in [1, 3, 5, 2, 4, 10, 11]:
		custom_mode = 1
	custom_lives = clampi(int(data.get("customLives", 10)), 1, 99)
	custom_total_players = clampi(int(data.get("customTotalPlayers", 4)), 2, 4)
	custom_human_players = clampi(
		int(data.get("customHumanPlayers", 1)),
		1,
		custom_total_players
	)
	custom_crates_enabled = bool(data.get("customCratesEnabled", true))
	custom_powerups_enabled = bool(data.get("customPowerupsEnabled", true))
	return true


func save_data() -> bool:
	if not persistence_enabled:
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({
		"schemaVersion": SCHEMA_VERSION,
		"musicEnabled": music_enabled,
		"soundEnabled": sound_enabled,
		"qualityLevel": quality_level,
		"controlKeys": control_keys,
		"unlockedMission": unlocked_mission,
		"challengeBestSeconds": challenge_best_seconds,
		"challengeStars": challenge_stars,
		"playerNames": player_names,
		"playerColors": player_colors,
		"playerWeapons": player_weapons,
		"playerPerks": player_perks,
		"playerShirts": player_shirts,
		"playerHats": player_hats,
		"playerEyes": player_eyes,
		"customMap": custom_map,
		"customMode": custom_mode,
		"customLives": custom_lives,
		"customHumanPlayers": custom_human_players,
		"customTotalPlayers": custom_total_players,
		"customCratesEnabled": custom_crates_enabled,
		"customPowerupsEnabled": custom_powerups_enabled
	}, "\t") + "\n")
	return true


func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	save_data()


func set_sound_enabled(enabled: bool) -> void:
	sound_enabled = enabled
	save_data()


func set_quality_level(level: int) -> void:
	quality_level = clampi(level, 1, 3)
	save_data()


func set_control_key(player_index: int, action_index: int, keycode: int) -> void:
	if player_index not in range(4) or action_index not in range(6) or keycode == KEY_NONE:
		return
	control_keys[player_index][action_index] = keycode
	save_data()


func record_campaign_win(mission_id: int) -> void:
	unlocked_mission = maxi(unlocked_mission, mini(16, mission_id + 1))
	save_data()


func record_challenge_result(challenge_id: int, seconds: float, stars: int) -> void:
	if challenge_id < 1 or challenge_id > 7:
		return
	var index := challenge_id - 1
	if challenge_best_seconds[index] < 0.0 or seconds < challenge_best_seconds[index]:
		challenge_best_seconds[index] = seconds
	challenge_stars[index] = maxi(challenge_stars[index], clampi(stars, 0, 3))
	save_data()


func challenge_summary(challenge_id: int) -> String:
	if challenge_id < 1 or challenge_id > 7:
		return ""
	var index := challenge_id - 1
	if challenge_best_seconds[index] < 0.0:
		return "尚无成绩"
	return "最佳 %.2f 秒 / %d 星" % [challenge_best_seconds[index], challenge_stars[index]]


func update_player_profile(
	player_index: int,
	player_name: String,
	color_id: int,
	weapon_id: int,
	perk_id: int,
	shirt_id := 1,
	hat_id := 1,
	eyes_id := 1
) -> void:
	if player_index < 0 or player_index >= 4:
		return
	var cleaned_name := player_name.strip_edges().substr(0, 18)
	player_names[player_index] = (
		cleaned_name if not cleaned_name.is_empty() else "Player %d" % (player_index + 1)
	)
	player_colors[player_index] = clampi(color_id, 1, 18)
	player_weapons[player_index] = clampi(weapon_id, 1, 86)
	player_perks[player_index] = clampi(perk_id, 1, 13)
	player_shirts[player_index] = clampi(shirt_id, 1, 27)
	player_hats[player_index] = clampi(hat_id, 1, 48)
	player_eyes[player_index] = clampi(eyes_id, 1, 12)
	save_data()


func player_profile(player_index: int) -> Dictionary:
	if player_index < 0 or player_index >= 4:
		return {}
	return {
		"name": player_names[player_index],
		"color": player_colors[player_index],
		"weaponId": player_weapons[player_index],
		"perk": player_perks[player_index],
		"shirt": player_shirts[player_index],
		"hat": player_hats[player_index],
		"eyes": player_eyes[player_index]
	}


func update_custom_settings(
	next_map: int,
	next_mode: int,
	next_lives: int,
	human_players: int,
	total_players: int,
	crates_enabled: bool,
	powerups_enabled: bool
) -> void:
	custom_map = clampi(next_map, 1, 21)
	custom_mode = next_mode if next_mode in [1, 3, 5, 2, 4, 10, 11] else 1
	custom_lives = clampi(next_lives, 1, 99)
	custom_total_players = clampi(total_players, 2, 4)
	custom_human_players = clampi(human_players, 1, custom_total_players)
	custom_crates_enabled = crates_enabled
	custom_powerups_enabled = powerups_enabled
	save_data()


func _copy_float_array(source_value: Variant, target: Array[float], fallback: float) -> void:
	var source: Array = source_value if source_value is Array else []
	for index in target.size():
		target[index] = float(source[index]) if index < source.size() else fallback


func _copy_int_array(source_value: Variant, target: Array[int], fallback: int) -> void:
	var source: Array = source_value if source_value is Array else []
	for index in target.size():
		target[index] = int(source[index]) if index < source.size() else fallback


func _copy_string_array(source_value: Variant, target: Array[String]) -> void:
	var source: Array = source_value if source_value is Array else []
	for index in target.size():
		if index < source.size():
			target[index] = String(source[index])
