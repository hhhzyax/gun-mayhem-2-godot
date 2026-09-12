extends Node2D

const BATTLE_SCENE := preload("res://scenes/gameplay/battle.tscn")
const SCREEN_TEXTURES: Dictionary = {
	GameState.Screen.MAIN_MENU: preload("res://assets/generated/main_menu.png"),
	GameState.Screen.CHALLENGES: preload("res://assets/generated/screens/challenges.png"),
	GameState.Screen.CAMPAIGN: preload("res://assets/generated/screens/campaign.png"),
	GameState.Screen.OPTIONS: preload("res://assets/generated/screens/options.png"),
	GameState.Screen.CUSTOM_GAME: preload("res://assets/generated/screens/custom_game.png"),
	GameState.Screen.CREDITS: preload("res://assets/generated/screens/credits.png"),
	GameState.Screen.ARMORY: preload("res://assets/generated/screens/armory.png"),
	GameState.Screen.PLAYER_SETUP: preload("res://assets/generated/screens/player_setup.png"),
	GameState.Screen.GAME: preload("res://assets/generated/screens/game.png")
}

@onready var background: Sprite2D = $MainMenuBackground
@onready var status_label: Label = $Interface/Status
@onready var screen_label: Label = $Interface/ScreenName
@onready var navigation: VBoxContainer = $Interface/NavigationPanel/Navigation
var battle: ReconstructedBattle
var campaign_selection := 1
var campaign_coop := false
var challenge_selection := 1
var custom_mode_index := 0
var custom_map_selection := 1
var custom_human_players := 1
var custom_total_players := 4
var custom_lives := 10
var profile_player_index := 0
var armory_weapon_id := 1
const CUSTOM_MODE_NAMES: Dictionary = {
	1: "个人自由战",
	2: "单挑模式",
	3: "最后的组队战",
	4: "枪械游戏",
	5: "生存模式",
	10: "反向枪械游戏",
	11: "喷气背包战"
}


func _ready() -> void:
	_load_custom_settings()
	GameState.screen_changed.connect(_on_screen_changed)
	_on_screen_changed(GameState.current_screen)
	if AssetRegistry.is_valid:
		var scripts: Dictionary = AssetRegistry.export_summary(
			"reverse/raw/scripts-as"
		)
		var sprites: Dictionary = AssetRegistry.export_summary(
			"reverse/raw/sprites"
		)
		status_label.text = "反编译已校验：%d 个脚本 / %d 张动画帧" % [
			scripts.get("fileCount", 0),
			sprites.get("fileCount", 0)
		]
		status_label.text += "　数字键 1–9 切换场景，Esc 返回菜单"
	else:
		status_label.text = AssetRegistry.error_message


func _on_screen_changed(screen: int) -> void:
	AudioService.play_key("btn.wav", -3.0)
	if battle != null:
		battle.queue_free()
		battle = null
	background.texture = SCREEN_TEXTURES.get(screen)
	background.position = Vector2(450.0, 300.0)
	background.scale = (
		Vector2(0.6795, 0.6795)
		if screen == GameState.Screen.MAIN_MENU
		else Vector2.ONE
	)
	screen_label.text = "当前迁移场景：%s" % GameState.screen_name(screen)
	if screen == GameState.Screen.GAME:
		AudioService.play_music_key("music333.mp3" if randi() % 2 == 0 else "music444.mp3")
		background.modulate = Color(0.45, 0.45, 0.45, 1.0)
		battle = BATTLE_SCENE.instantiate() as ReconstructedBattle
		add_child(battle)
		status_label.text = (
			"P1：方向键移动 / Z射击　"
			+ "P2默认AI　Q/E地图　[/]武器　Esc/空格暂停"
		)
	else:
		AudioService.play_music_key("music222.mp3")
		background.modulate = Color.WHITE
		_update_screen_help(screen)
	_rebuild_navigation(screen)


func _rebuild_navigation(screen: int) -> void:
	for child in navigation.get_children():
		child.queue_free()
	match screen:
		GameState.Screen.MAIN_MENU:
			_add_navigation_button("挑战", _navigate_to.bind(GameState.Screen.CHALLENGES))
			_add_navigation_button("战役", _navigate_to.bind(GameState.Screen.CAMPAIGN))
			_add_navigation_button("自定义游戏", _navigate_to.bind(GameState.Screen.CUSTOM_GAME))
			_add_navigation_button("玩家设置", _navigate_to.bind(GameState.Screen.PLAYER_SETUP))
			_add_navigation_button("武器库", _navigate_to.bind(GameState.Screen.ARMORY))
			_add_navigation_button("选项", _navigate_to.bind(GameState.Screen.OPTIONS))
			_add_navigation_button("制作人员", _navigate_to.bind(GameState.Screen.CREDITS))
			_add_navigation_button("快速对战", _start_quick_battle)
		GameState.Screen.CAMPAIGN:
			_add_navigation_button("上一关", _change_campaign.bind(-1))
			_add_navigation_button("开始第 %d 关" % campaign_selection, _start_selected_campaign)
			_add_navigation_button("下一关", _change_campaign.bind(1))
			var coop_allowed := bool(AssetRegistry.campaign_mission(campaign_selection).get("coopAllowed", false))
			_add_navigation_button(
				"合作玩家：%s" % ("开启" if campaign_coop else ("关闭" if coop_allowed else "本关不可用")),
				_toggle_campaign_coop
			)
			_add_back_button()
		GameState.Screen.CHALLENGES:
			_add_navigation_button("上一挑战", _change_challenge.bind(-1))
			_add_navigation_button("开始挑战 %d" % challenge_selection, _start_selected_challenge)
			_add_navigation_button("下一挑战", _change_challenge.bind(1))
			_add_back_button()
		GameState.Screen.CUSTOM_GAME:
			var mode_id: int = GameState.CUSTOM_MODE_IDS[custom_mode_index]
			_add_navigation_button("模式：%s" % CUSTOM_MODE_NAMES.get(mode_id, "模式"), _change_custom_mode.bind(1))
			_add_navigation_button("地图：%d" % custom_map_selection, _change_custom_map.bind(1))
			_add_navigation_button("本地玩家：%d" % custom_human_players, _cycle_human_players)
			_add_navigation_button("参战人数：%d" % custom_total_players, _cycle_total_players)
			_add_navigation_button("生命：%d" % custom_lives, _cycle_custom_lives)
			_add_navigation_button("武器箱：%s" % ("开" if GameState.custom_crates_enabled else "关"), _toggle_custom_crates)
			_add_navigation_button("强化：%s" % ("开" if GameState.custom_powerups_enabled else "关"), _toggle_custom_powerups)
			_add_navigation_button("开始游戏", _start_custom_battle)
			_add_back_button()
		GameState.Screen.OPTIONS:
			_add_navigation_button("音乐：%s" % ("开" if SaveService.music_enabled else "关"), _toggle_music)
			_add_navigation_button("音效：%s" % ("开" if SaveService.sound_enabled else "关"), _toggle_sound)
			_add_navigation_button("重置存档", _reset_save)
			_add_back_button()
		GameState.Screen.PLAYER_SETUP:
			_add_navigation_button("玩家：%d（切换）" % (profile_player_index + 1), _change_profile_player.bind(1))
			_add_profile_name_editor()
			_add_navigation_button("默认武器：%d" % SaveService.player_weapons[profile_player_index], _change_profile_weapon.bind(1))
			_add_navigation_button("Perk：%d" % SaveService.player_perks[profile_player_index], _change_profile_perk.bind(1))
			_add_navigation_button("更换颜色", _cycle_profile_color)
			_add_navigation_button("上衣：%d" % SaveService.player_shirts[profile_player_index], _cycle_profile_shirt)
			_add_navigation_button("帽子：%d" % SaveService.player_hats[profile_player_index], _cycle_profile_hat)
			_add_navigation_button("眼睛：%d" % SaveService.player_eyes[profile_player_index], _cycle_profile_eyes)
			_add_back_button()
		GameState.Screen.ARMORY:
			_add_navigation_button("上一位玩家", _change_profile_player.bind(-1))
			_add_navigation_button("下一位玩家", _change_profile_player.bind(1))
			_add_navigation_button("上一把武器", _change_armory_weapon.bind(-1))
			_add_navigation_button("下一把武器", _change_armory_weapon.bind(1))
			_add_navigation_button("装备给当前玩家", _equip_armory_weapon)
			_add_back_button()
		GameState.Screen.GAME:
			_add_navigation_button("返回主菜单", _navigate_to.bind(GameState.Screen.MAIN_MENU))
		_:
			_add_back_button()


func _add_navigation_button(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(176.0, 42.0)
	button.pressed.connect(action)
	navigation.add_child(button)


func _add_profile_name_editor() -> void:
	var editor := LineEdit.new()
	var editor_player_index := profile_player_index
	editor.text = SaveService.player_names[profile_player_index]
	editor.placeholder_text = "输入玩家名称后按 Enter"
	editor.max_length = 18
	editor.custom_minimum_size = Vector2(176.0, 42.0)
	editor.text_submitted.connect(_set_profile_name.bind(editor_player_index))
	editor.focus_exited.connect(
		func() -> void: _set_profile_name(editor.text, editor_player_index)
	)
	navigation.add_child(editor)


func _add_back_button() -> void:
	_add_navigation_button("返回主菜单", _navigate_to.bind(GameState.Screen.MAIN_MENU))


func _navigate_to(screen: int) -> void:
	if screen == GameState.Screen.ARMORY:
		armory_weapon_id = SaveService.player_weapons[profile_player_index]
	GameState.set_screen(screen as GameState.Screen)


func _change_campaign(direction: int) -> void:
	campaign_selection = wrapi(campaign_selection - 1 + direction, 0, 16) + 1
	if not AssetRegistry.campaign_mission(campaign_selection).get("coopAllowed", false):
		campaign_coop = false
	_update_screen_help(GameState.Screen.CAMPAIGN)
	_rebuild_navigation(GameState.Screen.CAMPAIGN)


func _start_selected_campaign() -> void:
	if campaign_selection <= SaveService.unlocked_mission and GameState.start_campaign(campaign_selection, campaign_coop):
		GameState.set_screen(GameState.Screen.GAME)


func _toggle_campaign_coop() -> void:
	if AssetRegistry.campaign_mission(campaign_selection).get("coopAllowed", false):
		campaign_coop = not campaign_coop
	_update_screen_help(GameState.Screen.CAMPAIGN)
	_rebuild_navigation(GameState.Screen.CAMPAIGN)


func _change_challenge(direction: int) -> void:
	challenge_selection = wrapi(challenge_selection - 1 + direction, 0, 7) + 1
	_update_screen_help(GameState.Screen.CHALLENGES)
	_rebuild_navigation(GameState.Screen.CHALLENGES)


func _start_selected_challenge() -> void:
	if GameState.start_challenge(challenge_selection):
		GameState.set_screen(GameState.Screen.GAME)


func _change_custom_mode(direction: int) -> void:
	custom_mode_index = wrapi(custom_mode_index + direction, 0, GameState.CUSTOM_MODE_IDS.size())
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _change_custom_map(direction: int) -> void:
	custom_map_selection = wrapi(custom_map_selection - 1 + direction, 0, 21) + 1
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _start_custom_battle() -> void:
	GameState.configure_custom_battle(
		custom_map_selection,
		GameState.CUSTOM_MODE_IDS[custom_mode_index],
		custom_lives,
		custom_human_players,
		custom_total_players
	)
	GameState.set_screen(GameState.Screen.GAME)


func _cycle_human_players() -> void:
	custom_human_players = custom_human_players % custom_total_players + 1
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _cycle_total_players() -> void:
	custom_total_players = custom_total_players % 3 + 2
	custom_human_players = mini(custom_human_players, custom_total_players)
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _cycle_custom_lives() -> void:
	var choices: Array[int] = [1, 3, 5, 10, 15, 20]
	var index := choices.find(custom_lives)
	custom_lives = choices[(index + 1) % choices.size()]
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _toggle_custom_crates() -> void:
	GameState.custom_crates_enabled = not GameState.custom_crates_enabled
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _toggle_custom_powerups() -> void:
	GameState.custom_powerups_enabled = not GameState.custom_powerups_enabled
	_save_custom_settings()
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _load_custom_settings() -> void:
	custom_map_selection = SaveService.custom_map
	custom_mode_index = maxi(0, GameState.CUSTOM_MODE_IDS.find(SaveService.custom_mode))
	custom_lives = SaveService.custom_lives
	custom_human_players = SaveService.custom_human_players
	custom_total_players = SaveService.custom_total_players
	GameState.custom_crates_enabled = SaveService.custom_crates_enabled
	GameState.custom_powerups_enabled = SaveService.custom_powerups_enabled


func _save_custom_settings() -> void:
	SaveService.update_custom_settings(
		custom_map_selection,
		GameState.CUSTOM_MODE_IDS[custom_mode_index],
		custom_lives,
		custom_human_players,
		custom_total_players,
		GameState.custom_crates_enabled,
		GameState.custom_powerups_enabled
	)


func _start_quick_battle() -> void:
	GameState.configure_battle(1, 1, 5, 2, 1)
	GameState.set_screen(GameState.Screen.GAME)


func _toggle_music() -> void:
	SaveService.set_music_enabled(not SaveService.music_enabled)
	AudioService.set_music_enabled(SaveService.music_enabled)
	_update_screen_help(GameState.Screen.OPTIONS)
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _toggle_sound() -> void:
	SaveService.set_sound_enabled(not SaveService.sound_enabled)
	AudioService.set_sound_enabled(SaveService.sound_enabled)
	_update_screen_help(GameState.Screen.OPTIONS)
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _reset_save() -> void:
	SaveService.reset()
	GameState.reload_player_profiles()
	AudioService.set_music_enabled(true)
	AudioService.set_sound_enabled(true)
	_update_screen_help(GameState.Screen.OPTIONS)
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _change_profile_player(direction: int) -> void:
	profile_player_index = wrapi(profile_player_index + direction, 0, 4)
	armory_weapon_id = SaveService.player_weapons[profile_player_index]
	_update_screen_help(GameState.current_screen)
	_rebuild_navigation(GameState.current_screen)


func _set_profile_name(next_name: String, target_player_index: int) -> void:
	_update_profile(target_player_index, {"name": next_name})
	if target_player_index == profile_player_index:
		_update_screen_help(GameState.Screen.PLAYER_SETUP)


func _change_profile_weapon(direction: int) -> void:
	_update_current_profile({
		"weaponId": wrapi(SaveService.player_weapons[profile_player_index] - 1 + direction, 0, 86) + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _change_profile_perk(direction: int) -> void:
	_update_current_profile({
		"perk": wrapi(SaveService.player_perks[profile_player_index] - 1 + direction, 0, 13) + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _cycle_profile_color() -> void:
	_update_current_profile({
		"color": SaveService.player_colors[profile_player_index] % 18 + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _cycle_profile_shirt() -> void:
	_update_current_profile({
		"shirt": SaveService.player_shirts[profile_player_index] % 27 + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _cycle_profile_hat() -> void:
	_update_current_profile({
		"hat": SaveService.player_hats[profile_player_index] % 48 + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _cycle_profile_eyes() -> void:
	_update_current_profile({
		"eyes": SaveService.player_eyes[profile_player_index] % 12 + 1
	})
	_update_screen_help(GameState.Screen.PLAYER_SETUP)
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _change_armory_weapon(direction: int) -> void:
	armory_weapon_id = wrapi(armory_weapon_id - 1 + direction, 0, 86) + 1
	_update_screen_help(GameState.Screen.ARMORY)


func _equip_armory_weapon() -> void:
	_update_current_profile({"weaponId": armory_weapon_id})
	_update_screen_help(GameState.Screen.ARMORY)


func _update_current_profile(changes: Dictionary) -> void:
	_update_profile(profile_player_index, changes)


func _update_profile(target_player_index: int, changes: Dictionary) -> void:
	SaveService.update_player_profile(
		target_player_index,
		String(changes.get("name", SaveService.player_names[target_player_index])),
		int(changes.get("color", SaveService.player_colors[target_player_index])),
		int(changes.get("weaponId", SaveService.player_weapons[target_player_index])),
		int(changes.get("perk", SaveService.player_perks[target_player_index])),
		int(changes.get("shirt", SaveService.player_shirts[target_player_index])),
		int(changes.get("hat", SaveService.player_hats[target_player_index])),
		int(changes.get("eyes", SaveService.player_eyes[target_player_index]))
	)
	GameState.reload_player_profiles()


func _update_screen_help(screen: int) -> void:
	if screen == GameState.Screen.CAMPAIGN:
		var mission := AssetRegistry.campaign_mission(campaign_selection)
		status_label.text = "战役 %d/16　%s　←/→选择　Enter开始　%s" % [
			campaign_selection,
			"双人合作" if campaign_coop else "单人",
			String(mission.get("briefing", "")).replace("\n", " ")
		]
	elif screen == GameState.Screen.CHALLENGES:
		var challenge := AssetRegistry.challenge(challenge_selection)
		status_label.text = "挑战 %d/7　←/→选择　Enter开始　地图 %d　三星 %.0f 秒　%s" % [
			challenge_selection,
			int(challenge.get("mapId", 1)),
			float(challenge.get("starThresholdSeconds", [0, 0, 0])[2]),
			SaveService.challenge_summary(challenge_selection)
		]
	elif screen == GameState.Screen.OPTIONS:
		status_label.text = "选项　M 音乐：%s　S 音效：%s　R 重置存档" % [
			"开" if SaveService.music_enabled else "关",
			"开" if SaveService.sound_enabled else "关"
		]
	elif screen == GameState.Screen.CUSTOM_GAME:
		var mode_id: int = GameState.CUSTOM_MODE_IDS[custom_mode_index]
		status_label.text = "自定义　%s（模式 %d）　地图 %d　本地 %d / 总计 %d　生命 %d　箱子%s / 强化%s" % [
			CUSTOM_MODE_NAMES.get(mode_id, "模式"),
			mode_id,
			custom_map_selection,
			custom_human_players,
			custom_total_players,
			custom_lives,
			"开" if GameState.custom_crates_enabled else "关",
			"开" if GameState.custom_powerups_enabled else "关"
		]
	elif screen == GameState.Screen.PLAYER_SETUP:
		var profile := SaveService.player_profile(profile_player_index)
		var profile_weapon := AssetRegistry.weapon(int(profile.get("weaponId", 1)))
		var profile_perk := AssetRegistry.perk(int(profile.get("perk", 1)))
		status_label.text = "玩家 %d　%s　颜色 %d　上衣 %d / 帽子 %d / 眼睛 %d　武器 %d：%s　Perk %d：%s" % [
			profile_player_index + 1,
			profile.get("name", ""),
			profile.get("color", 1),
			profile.get("shirt", 1),
			profile.get("hat", 1),
			profile.get("eyes", 1),
			profile.get("weaponId", 1),
			profile_weapon.get("displayName", ""),
			profile.get("perk", 1),
			profile_perk.get("description", "")
		]
	elif screen == GameState.Screen.ARMORY:
		var armory_weapon := AssetRegistry.weapon(armory_weapon_id)
		status_label.text = "武器库　玩家 %d：%s　浏览 %d/86：%s　当前装备 %d" % [
			profile_player_index + 1,
			SaveService.player_names[profile_player_index],
			armory_weapon_id,
			armory_weapon.get("displayName", ""),
			SaveService.player_weapons[profile_player_index]
		]
	elif screen == GameState.Screen.MAIN_MENU:
		status_label.text = "数字键 1–9 切换场景；3 战役；9 快速对战"


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if GameState.current_screen == GameState.Screen.CAMPAIGN:
		if event.keycode == KEY_LEFT:
			campaign_selection = wrapi(campaign_selection - 2, 0, 16) + 1
			_update_screen_help(GameState.Screen.CAMPAIGN)
			return
		if event.keycode == KEY_RIGHT:
			campaign_selection = wrapi(campaign_selection, 0, 16) + 1
			_update_screen_help(GameState.Screen.CAMPAIGN)
			return
		if event.keycode == KEY_ENTER:
			if campaign_selection <= SaveService.unlocked_mission and GameState.start_campaign(campaign_selection, campaign_coop):
				GameState.set_screen(GameState.Screen.GAME)
			return
	if GameState.current_screen == GameState.Screen.OPTIONS:
		if event.keycode == KEY_M:
			SaveService.set_music_enabled(not SaveService.music_enabled)
			AudioService.set_music_enabled(SaveService.music_enabled)
			_update_screen_help(GameState.Screen.OPTIONS)
			return
		if event.keycode == KEY_S:
			SaveService.set_sound_enabled(not SaveService.sound_enabled)
			AudioService.set_sound_enabled(SaveService.sound_enabled)
			_update_screen_help(GameState.Screen.OPTIONS)
			return
		if event.keycode == KEY_R:
			SaveService.reset()
			AudioService.set_music_enabled(true)
			AudioService.set_sound_enabled(true)
			_update_screen_help(GameState.Screen.OPTIONS)
			return
	if GameState.current_screen == GameState.Screen.CHALLENGES:
		if event.keycode == KEY_LEFT:
			challenge_selection = wrapi(challenge_selection - 2, 0, 7) + 1
			_update_screen_help(GameState.Screen.CHALLENGES)
			return
		if event.keycode == KEY_RIGHT:
			challenge_selection = wrapi(challenge_selection, 0, 7) + 1
			_update_screen_help(GameState.Screen.CHALLENGES)
			return
		if event.keycode == KEY_ENTER:
			if GameState.start_challenge(challenge_selection):
				GameState.set_screen(GameState.Screen.GAME)
			return
	if GameState.current_screen == GameState.Screen.CUSTOM_GAME:
		if event.keycode == KEY_LEFT:
			custom_mode_index = wrapi(
				custom_mode_index - 1,
				0,
				GameState.CUSTOM_MODE_IDS.size()
			)
			_update_screen_help(GameState.Screen.CUSTOM_GAME)
			return
		if event.keycode == KEY_RIGHT:
			custom_mode_index = wrapi(
				custom_mode_index + 1,
				0,
				GameState.CUSTOM_MODE_IDS.size()
			)
			_update_screen_help(GameState.Screen.CUSTOM_GAME)
			return
		if event.keycode == KEY_UP:
			custom_map_selection = wrapi(custom_map_selection - 2, 0, 21) + 1
			_update_screen_help(GameState.Screen.CUSTOM_GAME)
			return
		if event.keycode == KEY_DOWN:
			custom_map_selection = wrapi(custom_map_selection, 0, 21) + 1
			_update_screen_help(GameState.Screen.CUSTOM_GAME)
			return
		if event.keycode == KEY_ENTER:
			GameState.configure_custom_battle(
				custom_map_selection,
				GameState.CUSTOM_MODE_IDS[custom_mode_index],
				custom_lives,
				custom_human_players,
				custom_total_players
			)
			GameState.set_screen(GameState.Screen.GAME)
			return
	var target := -1
	match event.keycode:
		KEY_1:
			target = GameState.Screen.MAIN_MENU
		KEY_2:
			target = GameState.Screen.CHALLENGES
		KEY_3:
			target = GameState.Screen.CAMPAIGN
		KEY_4:
			target = GameState.Screen.OPTIONS
		KEY_5:
			target = GameState.Screen.CUSTOM_GAME
		KEY_6:
			target = GameState.Screen.CREDITS
		KEY_7:
			target = GameState.Screen.ARMORY
		KEY_8:
			target = GameState.Screen.PLAYER_SETUP
		KEY_9:
			GameState.configure_battle(1, 1, 5, 2, 1)
			target = GameState.Screen.GAME
		KEY_ESCAPE:
			target = GameState.Screen.MAIN_MENU
	if target >= 0:
		GameState.set_screen(target as GameState.Screen)
