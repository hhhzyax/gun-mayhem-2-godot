extends Node2D

const BATTLE_SCENE := preload("res://scenes/gameplay/battle.tscn")
const CUSTOM_MAP_TEXTURE := preload("res://assets/generated/screens/custom_map.png")
const CAMPAIGN_SELECT_TEXTURE := preload("res://assets/generated/screens/campaign_select.png")
const ARMORY_TEXTURES: Array[Texture2D] = [
	preload("res://assets/generated/screens/armory_1.png"),
	preload("res://assets/generated/screens/armory_2.png"),
	preload("res://assets/generated/screens/armory_3.png"),
	preload("res://assets/generated/screens/armory_4.png"),
	preload("res://assets/generated/screens/armory_5.png")
]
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
@onready var navigation_panel: PanelContainer = $Interface/NavigationPanel
@onready var navigation: VBoxContainer = $Interface/NavigationPanel/Navigation
@onready var hotspots: Control = $Interface/Hotspots
var battle: ReconstructedBattle
var campaign_selection := 1
var campaign_coop := false
var campaign_page := 0
var challenge_selection := 1
var custom_mode_index := 0
var custom_map_selection := 1
var custom_human_players := 1
var custom_total_players := 4
var custom_lives := 10
var custom_setup_page := 0
var profile_player_index := 0
var armory_weapon_id := 1
var armory_category := 0
var pending_control_player := -1
var pending_control_action := -1
const CUSTOM_MODE_NAMES: Dictionary = {
	1: "个人自由战",
	2: "单挑模式",
	3: "最后的组队战",
	4: "枪械游戏",
	5: "生存模式",
	10: "反向枪械游戏",
	11: "喷气背包战"
}
const MAP_NAMES: Array[String] = [
	"Safari Showdown", "Grim City", "Polar Pwnage", "Midnight Wood",
	"Hovering Houses", "Desert Destruction", "Mushroom Mountain", "Great Wall Brawl",
	"Solar Shootout", "Underwater Slaughter", "Desert Duel", "No Name",
	"Jungle", "Ski Lift", "Space Station", "Avalon", "Venice",
	"Alien Planet", "Sub Base", "Highway", "Castle"
]
const CHALLENGE_NAMES: Array[String] = [
	"Handgun Training", "SMG Training", "Shotgun Training",
	"Assault Rifle Training", "Sniper Training", "Dynamite Toss",
	"Crate Collection"
]
const CHALLENGE_DESCRIPTIONS: Array[String] = [
	"使用指定手枪尽快摧毁所有目标。武器箱和强化已禁用。",
	"使用指定冲锋枪完成全部目标波次。武器箱和强化已禁用。",
	"使用指定霰弹枪完成全部目标波次。武器箱和强化已禁用。",
	"使用指定突击步枪完成全部目标波次。武器箱和强化已禁用。",
	"使用指定狙击枪完成全部目标波次。武器箱和强化已禁用。",
	"使用无限副手炸药尽快摧毁所有目标。",
	"尽快触碰并收集所有目标武器箱。"
]
const ARMORY_WEAPON_IDS: Array = [
	[67, 68, 69, 70, 71, 24, 25, 26, 27, 28, 12, 19, 21, 22, 23, 30, 29, 31, 32],
	[77, 78, 79, 80, 81, 11, 14, 16, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43],
	[82, 83, 84, 85, 86, 13, 15, 18, 44, 45, 49, 46, 47, 48, 50, 51, 52, 53, 54],
	[72, 73, 74, 75, 76, 10, 17, 20, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66],
	[55, 9, 1, 2, 3, 4, 5, 6, 7]
]


func _ready() -> void:
	_load_custom_settings()
	_apply_quality()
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
		status_label.text += "　原版菜单热区已接入"
	else:
		status_label.text = AssetRegistry.error_message
	screen_label.hide()
	status_label.visible = not AssetRegistry.is_valid


func _on_screen_changed(screen: int) -> void:
	AudioService.play_key("btn.wav", -3.0)
	if screen != GameState.Screen.OPTIONS:
		pending_control_player = -1
		pending_control_action = -1
	if battle != null:
		battle.queue_free()
		battle = null
	background.texture = SCREEN_TEXTURES.get(screen)
	if screen == GameState.Screen.CUSTOM_GAME and custom_setup_page == 1:
		background.texture = CUSTOM_MAP_TEXTURE
	elif screen == GameState.Screen.CAMPAIGN and campaign_page == 0:
		background.texture = CAMPAIGN_SELECT_TEXTURE
	elif screen == GameState.Screen.ARMORY:
		background.texture = ARMORY_TEXTURES[armory_category]
	background.position = Vector2(450.0, 300.0)
	background.scale = (
		Vector2(0.6795, 0.6795)
		if screen == GameState.Screen.MAIN_MENU
		else Vector2.ONE
	)
	screen_label.text = "当前迁移场景：%s" % GameState.screen_name(screen)
	var uses_original_layout := screen in [
		GameState.Screen.MAIN_MENU,
		GameState.Screen.CAMPAIGN,
		GameState.Screen.CHALLENGES,
		GameState.Screen.CUSTOM_GAME,
		GameState.Screen.OPTIONS,
		GameState.Screen.CREDITS,
		GameState.Screen.ARMORY,
		GameState.Screen.PLAYER_SETUP,
		GameState.Screen.GAME
	]
	navigation_panel.visible = not uses_original_layout
	hotspots.visible = uses_original_layout and screen != GameState.Screen.GAME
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
		navigation.remove_child(child)
		child.queue_free()
	for child in hotspots.get_children():
		hotspots.remove_child(child)
		child.queue_free()
	match screen:
		GameState.Screen.MAIN_MENU:
			_add_main_menu_hotspots()
		GameState.Screen.CAMPAIGN:
			if campaign_page == 0:
				_add_campaign_select_controls()
			else:
				_add_campaign_detail_controls()
		GameState.Screen.CHALLENGES:
			_add_challenge_controls()
		GameState.Screen.CUSTOM_GAME:
			if custom_setup_page == 0:
				_add_custom_mode_hotspots()
			else:
				_add_custom_map_hotspots()
		GameState.Screen.OPTIONS:
			_add_options_controls()
		GameState.Screen.PLAYER_SETUP:
			_add_player_setup_controls()
		GameState.Screen.ARMORY:
			_add_armory_controls()
		GameState.Screen.GAME:
			pass
		GameState.Screen.CREDITS:
			_add_hotspot(Rect2(614, 538, 265, 39), _navigate_to.bind(GameState.Screen.MAIN_MENU), "回到菜单")
		_:
			_add_back_button()


func _add_navigation_button(label: String, action: Callable) -> void:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(176.0, 42.0)
	button.pressed.connect(action)
	navigation.add_child(button)


func _add_hotspot(rectangle: Rect2, action: Callable, tooltip: String) -> Button:
	var button := Button.new()
	button.position = rectangle.position
	button.size = rectangle.size
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.tooltip_text = tooltip
	button.pressed.connect(action)
	hotspots.add_child(button)
	return button


func _add_selection_highlight(rectangle: Rect2) -> void:
	var panel := Panel.new()
	panel.position = rectangle.position
	panel.size = rectangle.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1.0, 0.9, 0.1, 0.08)
	style.border_color = Color(1.0, 0.9, 0.1, 0.95)
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	hotspots.add_child(panel)


func _add_toggle_badge(position: Vector2, enabled: bool) -> void:
	var badge := Label.new()
	badge.position = position
	badge.size = Vector2(42, 32)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.text = "开" if enabled else "关"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_color_override("font_color", Color(0.1, 0.85, 0.2) if enabled else Color(0.95, 0.1, 0.1))
	badge.add_theme_color_override("font_outline_color", Color.BLACK)
	badge.add_theme_constant_override("outline_size", 5)
	badge.add_theme_font_size_override("font_size", 22)
	hotspots.add_child(badge)


func _add_options_controls() -> void:
	const KEY_RECTS: Array[Rect2] = [
		Rect2(126, 187, 36, 35), Rect2(87, 224, 36, 35),
		Rect2(126, 224, 36, 35), Rect2(165, 224, 36, 35),
		Rect2(111, 330, 36, 36), Rect2(150, 330, 36, 36)
	]
	for player_index in 4:
		var title := Label.new()
		title.position = Vector2(59 + player_index * 208, 115)
		title.size = Vector2(110, 28)
		title.text = "玩家%d" % (player_index + 1)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.add_theme_font_size_override("font_size", 22)
		title.add_theme_color_override("font_color", Color.WHITE)
		title.add_theme_color_override("font_outline_color", Color.BLACK)
		title.add_theme_constant_override("outline_size", 4)
		hotspots.add_child(title)
		for action_index in 6:
			var rectangle: Rect2 = KEY_RECTS[action_index]
			rectangle.position.x += player_index * 208
			var button := _add_hotspot(
				rectangle,
				_begin_key_assignment.bind(player_index, action_index),
				"玩家%d %s" % [player_index + 1, GameState.CONTROL_ACTIONS[action_index]]
			)
			button.flat = false
			button.text = _control_key_label(int(SaveService.control_keys[player_index][action_index]))
			button.add_theme_font_size_override("font_size", 13)
			button.add_theme_color_override("font_color", Color.BLACK)
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.48, 0.48, 0.48)
			style.border_color = Color.BLACK
			style.set_border_width_all(2)
			style.set_corner_radius_all(4)
			button.add_theme_stylebox_override("normal", style)
			button.add_theme_stylebox_override("hover", style)
	for level in 3:
		_add_hotspot(Rect2(79 + level * 55, 491, 47, 34), _set_quality.bind(level + 1), "画质")
	_add_selection_highlight(Rect2(79 + (SaveService.quality_level - 1) * 55, 491, 47, 34))
	_add_hotspot(Rect2(276, 491, 47, 34), _set_music.bind(true), "音乐开")
	_add_hotspot(Rect2(332, 491, 47, 34), _set_music.bind(false), "音乐关")
	_add_hotspot(Rect2(409, 491, 47, 34), _set_sound.bind(true), "音效开")
	_add_hotspot(Rect2(465, 491, 47, 34), _set_sound.bind(false), "音效关")
	_add_selection_highlight(Rect2(276 if SaveService.music_enabled else 332, 491, 47, 34))
	_add_selection_highlight(Rect2(409 if SaveService.sound_enabled else 465, 491, 47, 34))
	_add_hotspot(Rect2(613, 537, 266, 40), _navigate_to.bind(GameState.Screen.MAIN_MENU), "回到菜单")
	if pending_control_player >= 0:
		var overlay := Panel.new()
		overlay.position = Vector2(299, 218)
		overlay.size = Vector2(302, 151)
		var modal_style := StyleBoxFlat.new()
		modal_style.bg_color = Color.WHITE
		overlay.add_theme_stylebox_override("panel", modal_style)
		hotspots.add_child(overlay)
		var prompt := Label.new()
		prompt.position = Vector2(20, 50)
		prompt.size = Vector2(262, 46)
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.text = "Press a Valid Key to Assign"
		prompt.add_theme_color_override("font_color", Color.BLACK)
		prompt.add_theme_font_size_override("font_size", 19)
		overlay.add_child(prompt)


func _begin_key_assignment(player_index: int, action_index: int) -> void:
	pending_control_player = player_index
	pending_control_action = action_index
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _control_key_label(keycode: int) -> String:
	if keycode == KEY_KP_DIVIDE:
		return "/"
	if keycode == KEY_KP_MULTIPLY:
		return "*"
	if keycode == KEY_KP_SUBTRACT:
		return "-"
	if keycode == KEY_KP_PERIOD:
		return "."
	var label := OS.get_keycode_string(keycode).replace("Kp ", "")
	return label.substr(0, 4)


func _set_quality(level: int) -> void:
	SaveService.set_quality_level(level)
	_apply_quality()
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _apply_quality() -> void:
	get_viewport().msaa_2d = SaveService.quality_level - 1


func _set_music(enabled: bool) -> void:
	SaveService.set_music_enabled(enabled)
	AudioService.set_music_enabled(enabled)
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _set_sound(enabled: bool) -> void:
	SaveService.set_sound_enabled(enabled)
	AudioService.set_sound_enabled(enabled)
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _add_main_menu_hotspots() -> void:
	_add_hotspot(Rect2(542, 194, 210, 32), _enter_campaign, "战役")
	_add_hotspot(Rect2(542, 226, 210, 32), _enter_custom_setup, "自定义模式")
	_add_hotspot(Rect2(542, 258, 210, 32), _navigate_to.bind(GameState.Screen.CHALLENGES), "挑战")
	_add_hotspot(Rect2(542, 291, 210, 39), _navigate_to.bind(GameState.Screen.ARMORY), "武器库")
	_add_hotspot(Rect2(542, 342, 210, 32), _navigate_to.bind(GameState.Screen.OPTIONS), "选项")
	_add_hotspot(Rect2(542, 374, 210, 32), _navigate_to.bind(GameState.Screen.CREDITS), "制作人员")


func _add_campaign_select_controls() -> void:
	for index in 16:
		var column := index / 8
		var row := index % 8
		var rectangle := Rect2(90 + column * 382, 108 + row * 46, 340, 40)
		if campaign_selection == index + 1:
			_add_selection_highlight(rectangle.grow(2.0))
		if index + 1 <= SaveService.unlocked_mission:
			_add_hotspot(rectangle, _show_campaign_detail.bind(index + 1), "战役 %d" % (index + 1))
			var unlocked := Label.new()
			unlocked.position = Vector2(rectangle.end.x - 38, rectangle.position.y + 5)
			unlocked.size = Vector2(30, 28)
			unlocked.text = "✓"
			unlocked.mouse_filter = Control.MOUSE_FILTER_IGNORE
			unlocked.add_theme_color_override("font_color", Color(0.1, 0.8, 0.2))
			unlocked.add_theme_color_override("font_outline_color", Color.BLACK)
			unlocked.add_theme_constant_override("outline_size", 3)
			unlocked.add_theme_font_size_override("font_size", 20)
			hotspots.add_child(unlocked)
	_add_hotspot(Rect2(315, 530, 265, 43), _back_campaign, "返回主菜单")


func _add_campaign_detail_controls() -> void:
	var mission := AssetRegistry.campaign_mission(campaign_selection)
	var map_id := int(mission.get("mapId", 1))
	var preview_background := ColorRect.new()
	preview_background.position = Vector2(550, 102)
	preview_background.size = Vector2(279, 162)
	preview_background.color = Color.BLACK
	preview_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(preview_background)
	var preview := TextureRect.new()
	preview.position = Vector2(554, 105)
	preview.size = Vector2(271, 156)
	preview.texture = load("res://assets/generated/maps/%02d.png" % map_id)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(preview)
	_add_solid_label(
		Rect2(577, 284, 279, 47),
		MAP_NAMES[map_id - 1],
		Color(0.96, 0.96, 0.96),
		20
	)
	_add_solid_label(
		Rect2(504, 347, 356, 143),
		String(mission.get("briefing", "")),
		Color(0.8, 0.8, 0.8),
		17
	)
	var coop_allowed := bool(mission.get("coopAllowed", false))
	_add_solid_label(
		Rect2(263, 103, 194, 394),
		("合作玩家：%s\n\n点击切换" % ("开启" if campaign_coop else "关闭")) if coop_allowed else "当前任务\n不支持合作",
		Color(0.82, 0.82, 0.82),
		18,
		HORIZONTAL_ALIGNMENT_CENTER,
		VERTICAL_ALIGNMENT_CENTER
	)
	if coop_allowed:
		_add_hotspot(Rect2(263, 103, 194, 394), _toggle_campaign_coop, "切换战役合作玩家")
	_add_solid_label(
		Rect2(43, 103, 194, 394),
		"玩家 1" + ("\n+ 玩家 2" if campaign_coop else ""),
		Color(0.97, 0.97, 0.97),
		20,
		HORIZONTAL_ALIGNMENT_CENTER,
		VERTICAL_ALIGNMENT_CENTER
	)
	_add_hotspot(Rect2(30, 532, 265, 42), _back_campaign, "返回：战役选择")
	_add_hotspot(Rect2(550, 528, 320, 46), _start_selected_campaign, "开始战役 %d" % campaign_selection)


func _add_challenge_controls() -> void:
	for index in 7:
		var rectangle := Rect2(47, 143 + index * 39, 371, 40)
		if challenge_selection == index + 1:
			_add_selection_highlight(rectangle.grow(2.0))
		_add_hotspot(rectangle, _select_challenge.bind(index + 1), CHALLENGE_NAMES[index])
	var challenge := AssetRegistry.challenge(challenge_selection)
	var thresholds: Array = challenge.get("starThresholdSeconds", [0, 0, 0])
	var weapon_id := int(challenge.get("weaponId", 1))
	var weapon := AssetRegistry.weapon(weapon_id)
	var details := (
		"%s\n\n%s\n\n地图：%s　武器：%s\n%s\n\n★ %.0f 秒　★★ %.0f 秒　★★★ %.0f 秒"
		% [
			CHALLENGE_NAMES[challenge_selection - 1],
			CHALLENGE_DESCRIPTIONS[challenge_selection - 1],
			MAP_NAMES[int(challenge.get("mapId", 1)) - 1],
			String(weapon.get("displayName", "")),
			SaveService.challenge_summary(challenge_selection),
			float(thresholds[0]),
			float(thresholds[1]),
			float(thresholds[2])
		]
	)
	_add_solid_label(Rect2(414, 116, 440, 323), details, Color(1.0, 0.78, 0.38), 17)
	var weapon_preview := TextureRect.new()
	weapon_preview.position = Vector2(452, 327)
	weapon_preview.size = Vector2(145, 76)
	weapon_preview.texture = load(String(weapon.get("assetPath", "")))
	weapon_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	weapon_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	weapon_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(weapon_preview)
	_add_hotspot(Rect2(477, 444, 319, 48), _start_selected_challenge, "开始挑战 %d" % challenge_selection)
	_add_hotspot(Rect2(614, 537, 265, 40), _navigate_to.bind(GameState.Screen.MAIN_MENU), "回到菜单")


func _add_armory_controls() -> void:
	var category_rectangles: Array[Rect2] = [
		Rect2(40, 91, 156, 55), Rect2(204, 91, 156, 55),
		Rect2(367, 91, 157, 55), Rect2(532, 91, 157, 55),
		Rect2(697, 91, 158, 55)
	]
	_add_selection_highlight(category_rectangles[armory_category].grow(2.0))
	for index in 5:
		_add_hotspot(category_rectangles[index], _select_armory_category.bind(index), "武器分类 %d" % (index + 1))
	var ids: Array = ARMORY_WEAPON_IDS[armory_category]
	for index in ids.size():
		var rectangle: Rect2
		if armory_category == 4:
			var other_centers: Array[int] = [190, 266, 385, 444, 503, 562, 621, 680, 740]
			rectangle = Rect2(other_centers[index] - 35, 229, 70, 72)
		else:
			rectangle = Rect2(76 + (index % 10) * 77, 186 + (index / 10) * 92, 70, 72)
		var weapon_id := int(ids[index])
		if weapon_id == armory_weapon_id:
			_add_selection_highlight(rectangle.grow(2.0))
		_add_hotspot(rectangle, _select_armory_weapon.bind(weapon_id), "武器 %d" % weapon_id)
	var weapon := AssetRegistry.weapon(armory_weapon_id)
	var details := "%s\n伤害 %d　射速 %d 帧　弹匣 %d\n火力 %d　后坐力 %s　重量 %s" % [
		String(weapon.get("displayName", "")),
		int(weapon.get("firepower", 0)),
		int(weapon.get("rateOfFireFrames", 0)),
		int(weapon.get("magazineSize", 0)),
		int(weapon.get("blowback", 0)),
		str(weapon.get("recoil", 0)),
		str(weapon.get("weight", 0))
	]
	_add_solid_label(Rect2(219, 385, 452, 132), details, Color(0.55, 0.55, 0.55), 16)
	var preview := TextureRect.new()
	preview.position = Vector2(579, 405)
	preview.size = Vector2(65, 50)
	preview.texture = load(String(weapon.get("assetPath", "")))
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(preview)
	_add_hotspot(Rect2(559, 446, 78, 58), _start_armory_test, "测试武器 %d" % armory_weapon_id)
	_add_hotspot(Rect2(614, 537, 265, 40), _navigate_to.bind(GameState.Screen.MAIN_MENU), "回到菜单")


func _add_solid_label(
	rectangle: Rect2,
	text: String,
	color: Color,
	font_size: int,
	horizontal := HORIZONTAL_ALIGNMENT_LEFT,
	vertical := VERTICAL_ALIGNMENT_TOP
) -> Label:
	var panel := ColorRect.new()
	panel.position = rectangle.position
	panel.size = rectangle.size
	panel.color = color
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(panel)
	var label := Label.new()
	label.position = rectangle.position + Vector2(10, 6)
	label.size = rectangle.size - Vector2(20, 12)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = horizontal
	label.vertical_alignment = vertical
	label.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
	label.add_theme_font_size_override("font_size", font_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hotspots.add_child(label)
	return label


func _add_custom_mode_hotspots() -> void:
	var mode_rectangles: Array[Rect2] = [
		Rect2(42, 153, 350, 40), Rect2(42, 201, 350, 40),
		Rect2(42, 248, 350, 40), Rect2(42, 295, 350, 40),
		Rect2(42, 341, 350, 40), Rect2(42, 387, 350, 40),
		Rect2(42, 435, 350, 40)
	]
	_add_selection_highlight(mode_rectangles[custom_mode_index].grow(2.0))
	for index in mode_rectangles.size():
		var mode_id: int = GameState.CUSTOM_MODE_IDS[index]
		_add_hotspot(
			mode_rectangles[index],
			_select_custom_mode.bind(index),
			String(CUSTOM_MODE_NAMES.get(mode_id, "模式"))
		)
	_add_hotspot(Rect2(545, 332, 92, 65), _toggle_custom_crates, "切换武器箱")
	_add_hotspot(Rect2(730, 332, 100, 65), _toggle_custom_powerups, "切换强化")
	_add_toggle_badge(Vector2(594, 367), GameState.custom_crates_enabled)
	_add_toggle_badge(Vector2(782, 367), GameState.custom_powerups_enabled)
	var lives_editor := LineEdit.new()
	lives_editor.position = Vector2(551, 420)
	lives_editor.size = Vector2(68, 42)
	lives_editor.text = str(custom_lives)
	lives_editor.alignment = HORIZONTAL_ALIGNMENT_CENTER
	lives_editor.max_length = 3
	lives_editor.text_submitted.connect(_set_custom_lives_text)
	lives_editor.focus_exited.connect(func() -> void: _set_custom_lives_text(lives_editor.text))
	hotspots.add_child(lives_editor)
	_add_hotspot(Rect2(41, 529, 264, 44), _back_custom_setup, "返回主菜单")
	_add_hotspot(Rect2(558, 529, 320, 44), _continue_custom_setup, "继续：地图选择")


func _add_custom_map_hotspots() -> void:
	var selected_rectangle := Rect2()
	for index in 9:
		var rectangle := Rect2(112, 158 + index * 35.5, 155, 31)
		var map_id := 13 + index
		if custom_map_selection == map_id:
			selected_rectangle = rectangle
		_add_hotspot(rectangle, _select_custom_map.bind(map_id), "地图 %d" % map_id)
	for index in 12:
		var rectangle := Rect2(311, 157 + index * 31.9, 165, 28)
		var map_id := 1 + index
		if custom_map_selection == map_id:
			selected_rectangle = rectangle
		_add_hotspot(rectangle, _select_custom_map.bind(map_id), "地图 %d" % map_id)
	if selected_rectangle.size != Vector2.ZERO:
		_add_selection_highlight(selected_rectangle.grow(2.0))
	_add_hotspot(Rect2(525, 376, 142, 34), _select_random_custom_map.bind(true), "随机新地图")
	_add_hotspot(Rect2(528, 413, 142, 34), _select_random_custom_map.bind(false), "随机全部地图")
	_add_hotspot(Rect2(23, 529, 265, 44), _back_custom_setup, "返回：模式选择")
	_add_hotspot(Rect2(541, 529, 320, 44), _continue_custom_setup, "继续：人物建立")


func _add_player_setup_controls() -> void:
	for index in 4:
		var profile := SaveService.player_profile(index)
		var column := VBoxContainer.new()
		column.position = Vector2(29 + index * 220, 112)
		column.size = Vector2(181, 378)
		column.add_theme_constant_override("separation", 4)
		hotspots.add_child(column)
		var role_button := Button.new()
		role_button.text = "玩家 %d · %s" % [index + 1, _player_slot_role(index)]
		role_button.tooltip_text = "切换本地玩家、电脑或关闭"
		role_button.pressed.connect(_cycle_player_slot.bind(index))
		column.add_child(role_button)
		var name_editor := LineEdit.new()
		name_editor.text = String(profile.get("name", "Player %d" % (index + 1)))
		name_editor.max_length = 18
		name_editor.text_submitted.connect(_set_profile_name.bind(index))
		name_editor.focus_exited.connect(
			func() -> void: _set_profile_name(name_editor.text, index)
		)
		column.add_child(name_editor)
		_add_player_value_button(column, "武器 %d" % int(profile.get("weaponId", 1)), index, "weaponId", 86)
		_add_player_value_button(column, "Perk %d" % int(profile.get("perk", 1)), index, "perk", 13)
		_add_player_value_button(column, "颜色 %d" % int(profile.get("color", 1)), index, "color", 18)
		_add_player_value_button(column, "上衣 %d" % int(profile.get("shirt", 1)), index, "shirt", 27)
		_add_player_value_button(column, "帽子 %d" % int(profile.get("hat", 1)), index, "hat", 48)
		_add_player_value_button(column, "眼睛 %d" % int(profile.get("eyes", 1)), index, "eyes", 12)
	_add_hotspot(Rect2(33, 529, 265, 44), _back_player_setup, "返回：地图选择")
	_add_hotspot(Rect2(551, 529, 320, 44), _start_custom_battle, "开始游戏")


func _add_player_value_button(
	container: VBoxContainer,
	label: String,
	target_player_index: int,
	field: String,
	max_value: int
) -> void:
	var button := Button.new()
	button.text = label
	button.pressed.connect(_change_profile_value.bind(target_player_index, field, max_value))
	container.add_child(button)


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
		armory_category = _armory_category_for_weapon(armory_weapon_id)
	GameState.set_screen(screen as GameState.Screen)


func _enter_campaign() -> void:
	var was_campaign := GameState.current_screen == GameState.Screen.CAMPAIGN
	campaign_page = 0
	GameState.set_screen(GameState.Screen.CAMPAIGN)
	if was_campaign:
		_refresh_campaign()


func _show_campaign_detail(mission_id: int) -> void:
	if mission_id > SaveService.unlocked_mission:
		return
	campaign_selection = clampi(mission_id, 1, 16)
	campaign_coop = campaign_coop and bool(AssetRegistry.campaign_mission(campaign_selection).get("coopAllowed", false))
	campaign_page = 1
	_refresh_campaign()


func _refresh_campaign() -> void:
	background.texture = CAMPAIGN_SELECT_TEXTURE if campaign_page == 0 else SCREEN_TEXTURES[GameState.Screen.CAMPAIGN]
	_update_screen_help(GameState.Screen.CAMPAIGN)
	_rebuild_navigation(GameState.Screen.CAMPAIGN)


func _back_campaign() -> void:
	AudioService.play_key("btn.wav", -3.0)
	if campaign_page == 1:
		campaign_page = 0
		_refresh_campaign()
	else:
		GameState.set_screen(GameState.Screen.MAIN_MENU)


func _enter_custom_setup() -> void:
	var was_custom := GameState.current_screen == GameState.Screen.CUSTOM_GAME
	custom_setup_page = 0
	GameState.set_screen(GameState.Screen.CUSTOM_GAME)
	if was_custom:
		_refresh_custom_setup()


func _refresh_custom_setup() -> void:
	background.texture = CUSTOM_MAP_TEXTURE if custom_setup_page == 1 else SCREEN_TEXTURES[GameState.Screen.CUSTOM_GAME]
	_update_screen_help(GameState.Screen.CUSTOM_GAME)
	_rebuild_navigation(GameState.Screen.CUSTOM_GAME)


func _continue_custom_setup() -> void:
	AudioService.play_key("btn.wav", -3.0)
	if custom_setup_page == 0:
		custom_setup_page = 1
		_refresh_custom_setup()
	else:
		GameState.set_screen(GameState.Screen.PLAYER_SETUP)


func _back_custom_setup() -> void:
	AudioService.play_key("btn.wav", -3.0)
	if custom_setup_page == 1:
		custom_setup_page = 0
		_refresh_custom_setup()
	else:
		GameState.set_screen(GameState.Screen.MAIN_MENU)


func _back_player_setup() -> void:
	custom_setup_page = 1
	GameState.set_screen(GameState.Screen.CUSTOM_GAME)


func _select_custom_mode(index: int) -> void:
	custom_mode_index = clampi(index, 0, GameState.CUSTOM_MODE_IDS.size() - 1)
	_save_custom_settings()
	_refresh_custom_setup()


func _select_custom_map(map_id: int) -> void:
	custom_map_selection = clampi(map_id, 1, 21)
	_save_custom_settings()
	_refresh_custom_setup()


func _select_random_custom_map(new_maps_only: bool) -> void:
	_select_custom_map(randi_range(13, 21) if new_maps_only else randi_range(1, 21))


func _set_custom_lives_text(value: String) -> void:
	custom_lives = clampi(value.to_int(), 1, 999)
	_save_custom_settings()


func _player_slot_role(index: int) -> String:
	if index < custom_human_players:
		return "本地"
	if index < custom_total_players:
		return "电脑"
	return "关闭"


func _cycle_player_slot(index: int) -> void:
	if index == 0:
		return
	if index >= custom_total_players:
		custom_total_players = index + 1
	elif index >= custom_human_players:
		custom_human_players = index + 1
	elif index == custom_total_players - 1 and custom_total_players > 2:
		custom_total_players -= 1
		custom_human_players = mini(custom_human_players, custom_total_players)
	elif index == custom_human_players - 1 and custom_human_players > 1:
		custom_human_players -= 1
	_save_custom_settings()
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


func _change_profile_value(
	target_player_index: int,
	field: String,
	max_value: int
) -> void:
	var profile := SaveService.player_profile(target_player_index)
	var next_value := int(profile.get(field, 1)) % max_value + 1
	_update_profile(target_player_index, {field: next_value})
	_rebuild_navigation(GameState.Screen.PLAYER_SETUP)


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


func _select_challenge(challenge_id: int) -> void:
	challenge_selection = clampi(challenge_id, 1, 7)
	_update_screen_help(GameState.Screen.CHALLENGES)
	_rebuild_navigation(GameState.Screen.CHALLENGES)


func _armory_category_for_weapon(weapon_id: int) -> int:
	for index in ARMORY_WEAPON_IDS.size():
		if weapon_id in ARMORY_WEAPON_IDS[index]:
			return index
	return 4


func _select_armory_category(category: int) -> void:
	armory_category = clampi(category, 0, ARMORY_TEXTURES.size() - 1)
	var ids: Array = ARMORY_WEAPON_IDS[armory_category]
	if not armory_weapon_id in ids:
		armory_weapon_id = int(ids[0])
	background.texture = ARMORY_TEXTURES[armory_category]
	_update_screen_help(GameState.Screen.ARMORY)
	_rebuild_navigation(GameState.Screen.ARMORY)


func _select_armory_weapon(weapon_id: int) -> void:
	if weapon_id in ARMORY_WEAPON_IDS[armory_category]:
		armory_weapon_id = weapon_id
		_update_screen_help(GameState.Screen.ARMORY)
		_rebuild_navigation(GameState.Screen.ARMORY)


func _start_armory_test() -> void:
	GameState.configure_weapon_test(armory_weapon_id)
	GameState.set_screen(GameState.Screen.GAME)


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
	GameState.apply_control_bindings()
	_apply_quality()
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
		status_label.text = "选项　画质 %d　音乐：%s　音效：%s" % [
			SaveService.quality_level,
			"开" if SaveService.music_enabled else "关",
			"开" if SaveService.sound_enabled else "关"
		]
	elif screen == GameState.Screen.CUSTOM_GAME:
		var mode_id: int = GameState.CUSTOM_MODE_IDS[custom_mode_index]
		status_label.text = "自定义 %s　%s（模式 %d）　地图 %d　本地 %d / 总计 %d　生命 %d　箱子%s / 强化%s" % [
			"模式选择" if custom_setup_page == 0 else "地图选择",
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


func _input(event: InputEvent) -> void:
	if pending_control_player < 0 or GameState.current_screen != GameState.Screen.OPTIONS:
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	if event.keycode == KEY_SPACE:
		return
	if event.keycode != KEY_ESCAPE:
		var physical_key: int = (event as InputEventKey).physical_keycode
		if physical_key != KEY_NONE:
			SaveService.set_control_key(pending_control_player, pending_control_action, physical_key)
			GameState.apply_control_bindings()
	pending_control_player = -1
	pending_control_action = -1
	_rebuild_navigation(GameState.Screen.OPTIONS)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if GameState.current_screen == GameState.Screen.CAMPAIGN:
			_back_campaign()
		elif GameState.current_screen == GameState.Screen.CUSTOM_GAME:
			_back_custom_setup()
		elif GameState.current_screen == GameState.Screen.PLAYER_SETUP:
			_back_player_setup()
		elif GameState.current_screen != GameState.Screen.GAME:
			GameState.set_screen(GameState.Screen.MAIN_MENU)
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
			if campaign_page == 0:
				_show_campaign_detail(campaign_selection)
			else:
				_start_selected_campaign()
			return
	if GameState.current_screen == GameState.Screen.OPTIONS:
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
		if event.keycode in [KEY_LEFT, KEY_UP]:
			if custom_setup_page == 0:
				_change_custom_mode(-1)
			else:
				_change_custom_map(-1)
			return
		if event.keycode in [KEY_RIGHT, KEY_DOWN]:
			if custom_setup_page == 0:
				_change_custom_mode(1)
			else:
				_change_custom_map(1)
			return
		if event.keycode == KEY_ENTER:
			_continue_custom_setup()
			return
	if GameState.current_screen == GameState.Screen.PLAYER_SETUP and event.keycode == KEY_ENTER:
		_start_custom_battle()
