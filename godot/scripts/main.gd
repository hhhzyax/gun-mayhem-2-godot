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
var battle: ReconstructedBattle
var campaign_selection := 1
var challenge_selection := 1
var custom_mode_index := 0
var custom_map_selection := 1
const CUSTOM_MODE_NAMES: Dictionary = {
	1: "个人自由战",
	2: "单挑模式",
	3: "最后的组队战",
	4: "枪械游戏",
	5: "单人生存",
	6: "实验模式",
	10: "反向枪械游戏",
	11: "喷气背包战",
	12: "合作生存",
	13: "实验模式 II"
}


func _ready() -> void:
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
			+ "P2默认AI　Q/E地图　[/]武器　Esc返回"
		)
	else:
		AudioService.play_music_key("music222.mp3")
		background.modulate = Color.WHITE
		_update_screen_help(screen)


func _update_screen_help(screen: int) -> void:
	if screen == GameState.Screen.CAMPAIGN:
		var mission := AssetRegistry.campaign_mission(campaign_selection)
		status_label.text = "战役 %d/16　←/→选择　Enter开始　%s" % [
			campaign_selection,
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
		status_label.text = "自定义　%s（模式 %d）　地图 %d　←/→模式　↑/↓地图　Enter开始" % [
			CUSTOM_MODE_NAMES.get(mode_id, "模式"),
			mode_id,
			custom_map_selection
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
			if campaign_selection <= SaveService.unlocked_mission and GameState.start_campaign(campaign_selection):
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
				GameState.CUSTOM_MODE_IDS[custom_mode_index]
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
