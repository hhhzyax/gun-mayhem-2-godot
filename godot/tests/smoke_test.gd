extends Node


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	SaveService.reset(false)
	AudioService.sound_enabled = false
	AudioService.music_enabled = false
	assert(AssetRegistry.reload_gameplay_config())
	assert(AssetRegistry.reload_content_config())
	assert(AssetRegistry.reload_map_assets())
	assert(AssetRegistry.map_assets.get("maps", []).size() == 63)
	assert(float(AssetRegistry.map_assets.get("validation", {}).get("firstMapMeanAbsoluteError", 99.0)) < 3.0)
	for map_id in 21:
		for layer_name in ["scene1", "scene2", "foreground"]:
			assert(FileAccess.file_exists(AssetRegistry.map_layer_path(map_id + 1, layer_name)))
	assert(AssetRegistry.weapon(1).get("symbol") == "gun_m1911")
	assert(AssetRegistry.weapon(86).get("symbol") == "gun_D5")
	assert(AssetRegistry.physics_config().get("gravity") == 0.88)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("maps", []).size() == 21)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("audio", {}).size() == 62)
	assert(AssetRegistry.weapon(1).get("fireSound") == "pistol3.wav")
	assert(AssetRegistry.weapon(9).get("projectileType") == "instagib")
	assert(AssetRegistry.weapon(55).get("projectileType") == "minigun")
	assert(AssetRegistry.weapon(1).get("reloadFrames") == 50)
	assert(AssetRegistry.weapon(5).get("reloadMagazineSize") == 17)
	assert(AssetRegistry.gameplay_config.get("defaultControls", []).size() == 4)
	assert(AssetRegistry.gameplay_config.get("perks", []).size() == 13)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {}).get("shirts", []).size() == 27)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {}).get("hats", []).size() == 48)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {}).get("eyes", []).size() == 12)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {}).get("animations", {}).get("leftFoot", []).size() == 18)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("cosmetics", {}).get("animations", {}).get("rightFoot", []).size() == 19)
	assert(AssetRegistry.perk(11).get("description") == "无限的手枪弹药，不需要续子弹")
	assert(InputMap.has_action("p3_fire"))
	assert(InputMap.has_action("p4_special"))
	assert(not AudioService.sound_path("explosion1.wav").is_empty())
	SaveService.record_campaign_win(3)
	assert(SaveService.unlocked_mission == 4)
	SaveService.record_challenge_result(2, 12.5, 2)
	SaveService.record_challenge_result(2, 14.0, 3)
	assert(SaveService.challenge_best_seconds[1] == 12.5)
	assert(SaveService.challenge_stars[1] == 3)
	SaveService.update_custom_settings(21, 11, 15, 3, 4, false, false)
	assert(SaveService.custom_map == 21)
	assert(SaveService.custom_mode == 11)
	assert(SaveService.custom_lives == 15)
	SaveService.update_player_profile(0, "测试玩家", 18, 9, 11, 27, 48, 12)
	GameState.reload_player_profiles()
	assert(GameState.player_names[0] == "测试玩家")
	assert(GameState.player_weapons[0] == 9)
	assert(GameState.player_shirts[0] == 27)
	assert(GameState.player_hats[0] == 48)
	assert(GameState.player_eyes[0] == 12)
	assert(AssetRegistry.campaign_mission(16).get("opponents", []).size() == 3)
	assert(AssetRegistry.campaign_mission(2).get("coopAllowed") == true)
	assert(GameState.start_campaign(2, true))
	var coop_roster := GameState.battle_roster_entries()
	assert(coop_roster.size() == 3)
	assert(coop_roster[0].get("team") == 1 and coop_roster[1].get("team") == 1)
	assert(coop_roster[0].get("isAi") == false and coop_roster[1].get("isAi") == false)
	assert(coop_roster[2].get("isAi") == true)
	GameState.configure_battle(1, 1, 5, 2, 1)
	assert(AssetRegistry.challenge(6).get("infiniteOffhand") == true)
	assert(AssetRegistry.map_platforms(1).size() == 6)
	assert(AssetRegistry.map_platforms(15).size() == 14)
	assert(AssetRegistry.map_drop_area(1).get("width") > 800.0)
	assert(AssetRegistry.map_drop_area(13).get("mapId") == 13)
	assert(AssetRegistry.map_drop_area(13).get("width") == AssetRegistry.map_drop_area(12).get("width"))
	assert(AssetRegistry.map_spawn_area(21).get("mapId") == 21)
	assert(AssetRegistry.content_config.get("customModes", []).size() == 7)
	assert(GameState.CUSTOM_MODE_IDS == [1, 3, 5, 2, 4, 10, 11])
	var battle_scene := load("res://scenes/gameplay/battle.tscn") as PackedScene
	var battle := battle_scene.instantiate() as ReconstructedBattle
	add_child(battle)
	await get_tree().process_frame
	assert(battle.fighters.size() == 2)
	assert(battle.countdown_textures.size() == 72)
	assert(battle._uses_end_countdown())
	assert(not battle._advance_end_countdown(1.0 / 35.0))
	assert(battle.countdown_sprite.visible)
	assert(not battle._advance_end_countdown(70.0 / 35.0))
	assert(battle._advance_end_countdown(1.0 / 35.0))
	assert(not battle.countdown_sprite.visible)
	battle._reset_end_countdown()
	assert(battle.end_countdown_age_frames == 0.0)
	GameState.game_mode = 3
	assert(not battle._uses_end_countdown())
	GameState.game_mode = 1
	battle.fighters[1].lives = 0
	battle._physics_process(1.0 / 35.0)
	assert(not battle.round_finished)
	assert(battle.end_countdown_age_frames > 0.0)
	battle.fighters[1].lives = 5
	battle._physics_process(1.0 / 35.0)
	assert(battle.end_countdown_age_frames == 0.0)
	battle.fighters[1].lives = 0
	battle._physics_process(72.0 / 35.0)
	assert(battle.round_finished)
	battle.fighters[1].lives = 5
	battle.round_finished = false
	battle.announcement.text = ""
	battle._reset_end_countdown()
	assert(battle.hud_cards.size() == 2)
	assert(not battle.hud.visible)
	assert((battle.hud_cards[0].get("name") as Label).text == battle.fighters[0].display_name)
	assert((battle.hud_cards[0].get("lives") as Label).text == "5")
	assert((battle.hud_cards[0].get("ammo") as Label).text == ("∞" if battle.fighters[0].ammo >= 9999 else str(battle.fighters[0].ammo)))
	var initial_hud_ammo := battle.fighters[0].ammo
	battle.fighters[0].ammo = 7
	battle._update_hud_cards()
	assert((battle.hud_cards[0].get("ammo") as Label).text == "7")
	battle.fighters[0].ammo = initial_hud_ammo
	assert(battle.fighters[0].spawn_point.y == -500.0)
	assert(battle.platform_nodes.size() == 6)
	assert(battle.map_scene1.texture.resource_path.ends_with("map_layers/scene1/01.png"))
	assert(battle.map_scene2.texture.resource_path.ends_with("map_layers/scene2/01.png"))
	assert(battle.map_foreground.texture.resource_path.ends_with("map_layers/foreground/01.png"))
	assert(is_equal_approx(battle.map_visual.modulate.a, 0.19921875))
	assert((battle.platform_nodes[0].get_child(0) as CollisionShape2D).one_way_collision)
	assert(battle.fighters[1].is_ai)
	var fighter := battle.fighters[0]
	assert(not battle.battle_paused)
	assert(battle._return_screen() == GameState.Screen.CUSTOM_GAME)
	battle.set_battle_paused(true)
	assert(get_tree().paused)
	assert(battle.pause_overlay.visible)
	assert(fighter.process_mode == Node.PROCESS_MODE_PAUSABLE)
	battle.pause_resume_button.pressed.emit()
	assert(not get_tree().paused)
	assert(not battle.battle_paused)
	assert(not battle.pause_overlay.visible)
	var fighter_two := battle.fighters[1]
	var original_positions := [fighter.global_position, fighter_two.global_position]
	fighter.global_position = Vector2(100.0, 100.0)
	fighter_two.global_position = Vector2(200.0, 300.0)
	assert(battle.camera_target() == Vector2(150.0, 220.0))
	battle.battle_camera.position = Vector2(450.0, 300.0)
	battle._update_battle_camera()
	assert(battle.battle_camera.position == Vector2(413.0, 290.0))
	assert(battle.map_scene1.position.is_equal_approx(Vector2(416.7, 291.0)))
	assert(battle.map_scene2.position.is_equal_approx(Vector2(431.5, 295.0)))
	assert(battle.offscreen_indicators.size() == 2)
	var player_indicator := battle.offscreen_indicators[1]
	fighter.global_position = battle.battle_camera.position
	player_indicator.update_indicator(battle.battle_camera.position)
	assert(not player_indicator.visible)
	fighter.global_position = battle.battle_camera.position + Vector2(-401.0, 0.0)
	player_indicator.update_indicator(battle.battle_camera.position)
	assert(player_indicator.visible)
	assert(player_indicator.distance_label.text == "401")
	assert(player_indicator.position == Vector2(450.0, 300.0))
	var killer_kills := fighter.kills
	var victim_deaths := fighter_two.deaths
	fighter_two.respawn_age_frames = 119.0
	assert(battle.kill_score(fighter_two, fighter) == 200)
	fighter_two.respawn_age_frames = 120.0
	fighter_two.greedy_kill_window = true
	assert(battle.kill_score(fighter_two, fighter) == 300)
	fighter_two.greedy_kill_window = false
	fighter_two.last_hit_by = fighter
	fighter_two.last_hit_was_grenade = true
	assert(battle.kill_feed_text(fighter_two, fighter) == "%s EXPLODED %s" % [fighter.display_name, fighter_two.display_name])
	assert(battle.kill_score(fighter_two, fighter) == 500)
	fighter_two.last_hit_was_grenade = false
	assert(battle.kill_score(fighter_two, fighter) == 100)
	fighter_two.last_hit_was_grenade = true
	var score_mode := GameState.game_mode
	GameState.game_mode = 4
	assert(battle.kill_score(fighter_two, fighter) == 0)
	GameState.game_mode = score_mode
	var score_before := fighter.score_points
	fighter_two.ring_out()
	assert(fighter.kills == killer_kills + 1)
	assert(fighter.score_points == score_before + 500)
	assert(fighter_two.deaths == victim_deaths + 1)
	assert(battle.kill_feed_entries.size() == 1)
	assert((battle.kill_feed_entries[0].get("label") as Label).text.contains("EXPLODED"))
	battle._update_kill_feed(10.0 / 35.0)
	assert((battle.kill_feed_entries[0].get("label") as Label).modulate.a == 1.0)
	battle._update_kill_feed(110.0 / 35.0)
	assert(battle.kill_feed_entries.is_empty())
	assert(not battle._is_ring_out_position(Vector2(-600.0, 1000.0)))
	assert(battle._is_ring_out_position(Vector2(-601.0, 0.0)))
	assert(battle._is_ring_out_position(Vector2(1501.0, 0.0)))
	assert(battle._is_ring_out_position(Vector2(0.0, 1001.0)))
	fighter.global_position = original_positions[0]
	fighter_two.global_position = original_positions[1]
	assert(fighter.shirt_id == 27 and fighter.hat_id == 48 and fighter.eyes_id == 12)
	assert(fighter.get_node("BodyLayers/Shirt").texture != null)
	fighter._set_foot_animation_frame(7)
	assert(fighter.get_node("BodyLayers/SkinParts/LeftFoot").texture != null)
	var priority_powerup := battle.spawn_powerup(Vector2(80.0, 80.0), 0)
	var ai_fighter := battle.fighters[1]
	ai_fighter._choose_ai_target()
	assert(ai_fighter.ai_navigation_target == priority_powerup)
	fighter.perk_id = 11
	fighter.equip_weapon(1)
	assert(fighter.ammo == 9999)
	assert(is_equal_approx(fighter.fire_cooldown, 20.0 / 35.0))
	var ammo_before := fighter.ammo
	var shots_before := fighter.shots_fired
	fighter.fire_cooldown = 0.0
	assert(fighter.try_fire())
	assert(fighter.ammo == ammo_before)
	assert(fighter.shots_fired == shots_before + 1)
	var hits_before := fighter.shots_hit
	fighter.register_hit()
	assert(fighter.shots_hit == hits_before + 1)
	fighter.perk_id = 1
	fighter.equip_weapon(1)
	assert(is_equal_approx(fighter.fire_cooldown, 20.0 / 35.0))
	fighter.ammo = 1
	fighter.fire_cooldown = 0.0
	assert(fighter.try_fire())
	assert(fighter.ammo == 0)
	assert(is_equal_approx(fighter.reload_time, 50.0 / 35.0))
	fighter._finish_reload()
	assert(fighter.ammo == 9)
	fighter.default_weapon_id = 1
	fighter.equip_weapon(10)
	assert(is_equal_approx(fighter.fire_cooldown, 2.0 / 35.0))
	fighter.ammo = 1
	fighter.fire_cooldown = 0.0
	assert(fighter.try_fire())
	assert(fighter.weapon_id == 1)
	assert(is_equal_approx(fighter.fire_cooldown, 20.0 / 35.0))
	var ammo_mode := GameState.game_mode
	var ammo_session := GameState.session_kind
	fighter.perk_id = 7
	GameState.session_kind = GameState.SessionKind.CUSTOM
	GameState.game_mode = 5
	fighter.equip_weapon(1)
	assert(fighter.ammo == 24)
	fighter.perk_id = 1
	GameState.game_mode = 4
	fighter.equip_weapon(10)
	assert(is_equal_approx(
		fighter.fire_cooldown,
		(float(fighter.weapon.get("rateOfFireFrames", 0)) + 10.0) / 35.0
	))
	fighter.perk_id = 11
	GameState.game_mode = 5
	fighter.equip_weapon(1)
	assert(fighter.ammo == 9999)
	GameState.session_kind = GameState.SessionKind.CHALLENGE
	GameState.game_mode = 1
	fighter.equip_weapon(10)
	assert(fighter.ammo == 9999)
	GameState.session_kind = ammo_session
	GameState.game_mode = ammo_mode
	fighter.perk_id = 1
	fighter.equip_weapon(1)
	assert(fighter._maximum_air_jumps() == 1)
	fighter.perk_id = 3
	assert(fighter._maximum_air_jumps() == 2)
	fighter.remaining_air_jumps = 2
	fighter.velocity.y = 0.0
	assert(fighter._perform_jump(false))
	assert(fighter.remaining_air_jumps == 1)
	assert(is_equal_approx(fighter.velocity.y, -13.5 * 35.0 * 0.83))
	fighter.velocity.y = -200.0
	assert(fighter._perform_jump(false))
	assert(fighter.remaining_air_jumps == 0)
	assert(is_equal_approx(fighter.velocity.y, -294.5))
	fighter.perk_id = 1
	fighter.velocity = Vector2.ZERO
	fighter.speed_boost_time = 0.0
	fighter._apply_horizontal_input(1.0, true, 1.0 / 35.0)
	fighter._apply_frame_physics(1.0 / 35.0)
	assert(is_equal_approx(fighter.velocity.x, 22.785))
	fighter.velocity = Vector2(0.0, 839.0)
	fighter._apply_frame_physics(1.0 / 35.0)
	assert(is_equal_approx(fighter.velocity.y, 869.8))
	fighter.velocity.y = 840.0
	fighter._apply_frame_physics(1.0 / 35.0)
	assert(fighter.velocity.y == 840.0)
	fighter.velocity.y = 1200.0
	fighter._apply_frame_physics(1.0 / 35.0)
	assert(fighter.velocity.y == 1050.0)
	fighter.jet_fuel = 10.0
	fighter.velocity = Vector2.ZERO
	fighter._update_jetpack(1.0 / 35.0, true)
	assert(fighter.jet_fuel < 10.0 and fighter.velocity.y < 0.0)
	var shield_before := fighter.shield_time
	fighter.grant_powerup(1)
	assert(fighter.invisibility_time == 200.0 / 35.0)
	assert(fighter.shield_time == shield_before)
	fighter.grant_powerup(2)
	assert(fighter.shield_time == 300.0 / 35.0)
	fighter.velocity = Vector2.ZERO
	fighter.apply_hit(Vector2.RIGHT, 20.0, battle.fighters[1])
	assert(is_equal_approx(fighter.velocity.x, 231.0))
	assert(fighter.velocity.y == 0.0)
	assert(fighter.last_hit_by == battle.fighters[1])
	fighter.velocity = Vector2.ZERO
	fighter.apply_hit(Vector2.RIGHT, 20.0, battle.fighters[1], 0.3)
	assert(is_equal_approx(fighter.velocity.x, 210.0))
	fighter.shield_time = 0.0
	fighter.velocity = Vector2.ZERO
	fighter.apply_hit(Vector2.RIGHT, 20.0, battle.fighters[1])
	assert(is_equal_approx(fighter.velocity.x, 700.0))
	assert(fighter.velocity.y == 0.0)
	var position_before_explosion := fighter.global_position
	fighter.global_position = Vector2(100.0, 100.0)
	fighter.velocity = Vector2.ZERO
	fighter._clear_hit_attribution()
	fighter.apply_explosion(Vector2(0.0, 70.0), battle.fighters[1], "grenade")
	assert(is_equal_approx(fighter.velocity.x, 1750.0))
	assert(fighter.velocity.y == 0.0)
	assert(fighter.last_hit_by == battle.fighters[1] and fighter.last_hit_was_grenade)
	fighter.velocity = Vector2.ZERO
	fighter.shield_time = 1.0
	fighter.apply_explosion(Vector2(0.0, 70.0), battle.fighters[1], "grenade")
	assert(is_equal_approx(fighter.velocity.x, 350.0))
	fighter.velocity = Vector2.ZERO
	fighter.shield_time = 0.0
	fighter._clear_hit_attribution()
	fighter.apply_explosion(Vector2(0.0, 70.0), battle.fighters[1], "duck")
	assert(is_equal_approx(fighter.velocity.x, 2187.5))
	assert(fighter.last_hit_by == null and not fighter.last_hit_was_grenade)
	fighter.global_position = position_before_explosion
	fighter.invisibility_time = 0.0
	fighter.modulate.a = 1.0
	fighter.set_campaign_stealth(true)
	fighter._update_effect_visuals(1.0 / 35.0)
	assert(fighter.modulate.a < 1.0)
	fighter.reveal_from_hit()
	assert(fighter.stealth_reveal_time == 30.0 / 35.0)
	fighter.set_campaign_stealth(false)
	fighter.offhand_ammo = 3
	assert(fighter.try_use_offhand())
	assert(fighter.offhand_ammo == 2)
	fighter.fire_cooldown = 0.0
	assert(fighter.begin_offhand_charge())
	fighter.grenade_charge_frames = 14.0
	assert(fighter.release_offhand_charge())
	var charged_grenades := find_children("*", "ReconstructedGrenade", true, false)
	assert(charged_grenades.size() >= 2)
	var charged_grenade := charged_grenades[-1] as ReconstructedGrenade
	assert(is_equal_approx(charged_grenade.velocity.x, 490.0))
	assert(is_equal_approx(charged_grenade.fuse, 51.0 / 35.0))
	charged_grenade.global_position = Vector2(450.0, -300.0)
	var charged_vertical_speed := charged_grenade.velocity.y
	charged_grenade._physics_process(1.0 / 35.0)
	assert(is_equal_approx(charged_grenade.velocity.y, charged_vertical_speed + 35.0))
	await get_tree().physics_frame
	assert(find_children("*", "ReconstructedBullet", true, false).size() > 0)
	assert(find_children("*", "ReconstructedGrenade", true, false).size() > 0)
	fighter.perk_id = 10
	fighter.offhand_ammo = 3
	assert(fighter.try_use_offhand())
	var duck_grenades := find_children("*", "ReconstructedGrenade", true, false).filter(
		func(item: ReconstructedGrenade) -> bool: return item.grenade_kind == "duck"
	)
	assert(duck_grenades.size() == 1)
	var duck_grenade := duck_grenades[0] as ReconstructedGrenade
	assert(is_equal_approx(duck_grenade.fuse, 81.0 / 35.0))
	duck_grenade.global_position = Vector2(450.0, -300.0)
	var duck_horizontal_speed := duck_grenade.velocity.x
	var duck_horizontal_target := 70.0 if duck_horizontal_speed > 0.0 else -70.0
	duck_grenade._physics_process(1.0 / 35.0)
	assert(is_equal_approx(
		duck_grenade.velocity.x,
		duck_horizontal_speed + (duck_horizontal_target - duck_horizontal_speed) / 10.0
	))
	fighter.perk_id = 13
	fighter.offhand_ammo = 3
	var self_explosion_lives := fighter.lives
	assert(fighter.try_use_offhand())
	assert(fighter.lives == self_explosion_lives - 1)
	assert(fighter.offhand_ammo == 3)
	assert(fighter.weapon_id == fighter.default_weapon_id)
	var instant_scene := load("res://scenes/gameplay/bullet.tscn") as PackedScene
	fighter.facing = 1.0
	fighter.mini_time = 0.0
	fighter.mini_multiplier = 1.0
	assert(fighter._projectile_origin("normal") - fighter.global_position == Vector2(23.0, -38.0))
	assert(fighter._projectile_origin("minigun") - fighter.global_position == Vector2(23.0, -25.0))
	fighter.scale = Vector2.ONE
	fighter.scale_before_mini = Vector2.ONE
	fighter.grant_powerup(6)
	fighter._update_mini_state(1.0 / 35.0)
	assert(is_equal_approx(fighter.mini_time * 35.0, 399.0))
	assert(is_equal_approx(fighter.mini_multiplier, 1.0 + (0.6 - 1.0) / 6.0))
	assert(fighter.scale.is_equal_approx(Vector2(0.875, 0.875)))
	fighter.mini_time = 261.0 / 35.0
	fighter._update_mini_state(1.0 / 35.0)
	assert(is_equal_approx(fighter.mini_multiplier, 0.6))
	assert(fighter.scale.is_equal_approx(Vector2(0.625, 0.625)))
	assert((
		fighter._projectile_origin("normal") - fighter.global_position
	).is_equal_approx(Vector2(13.8, -22.8)))
	fighter.mini_time = 41.0 / 35.0
	fighter._update_mini_state(1.0 / 35.0)
	assert(is_equal_approx(fighter.mini_multiplier, 0.6 + (1.0 - 0.6) / 6.0))
	assert(fighter.scale.is_equal_approx(Vector2(0.75, 0.75)))
	fighter.mini_time = 0.0
	fighter._update_mini_state(1.0 / 35.0)
	assert(is_equal_approx(fighter.mini_multiplier, 1.0))
	assert(fighter.scale == Vector2.ONE)
	battle._on_fighter_fired(
		fighter,
		Vector2(450.0, -300.0),
		Vector2.RIGHT,
		AssetRegistry.weapon(13)
	)
	var pellets := find_children("*", "ReconstructedBullet", true, false).filter(
		func(item: ReconstructedBullet) -> bool: return item.projectile_type == "pellet"
	)
	assert(pellets.size() == 7)
	assert(is_equal_approx(rad_to_deg((pellets[0] as ReconstructedBullet).rotation), -7.0 / 1.9))
	assert(is_equal_approx(rad_to_deg((pellets[-1] as ReconstructedBullet).rotation), -7.0 / 1.9 + 12.0))
	for pellet_value: Variant in pellets:
		var pellet := pellet_value as ReconstructedBullet
		assert(pellet.travel_velocity.length() >= 22.0 * 35.0 - 0.01)
		assert(pellet.travel_velocity.length() <= 27.0 * 35.0 + 0.01)
		assert(is_equal_approx(pellet.lifetime, 10.0 / 35.0))
	var pellet_target := battle.fighters[1]
	pellet_target.shield_time = 0.0
	pellet_target.velocity = Vector2.ZERO
	pellet_target.hit_combo_count = 0
	pellet_target.hit_combo_age_frames = 41.0
	var pellet_hits := fighter.shots_hit
	(pellets[0] as ReconstructedBullet)._on_body_entered(pellet_target)
	assert(fighter.shots_hit == pellet_hits + 1)
	(pellets[1] as ReconstructedBullet)._on_body_entered(pellet_target)
	assert(fighter.shots_hit == pellet_hits + 1)
	pellet_target.hit_combo_age_frames = 40.0
	pellet_target._update_hit_combo(1.0 / 35.0)
	assert(pellet_target.hit_combo_count == 0)
	var instant := instant_scene.instantiate() as ReconstructedBullet
	battle.add_child(instant)
	instant.launch(Vector2(450, 100), Vector2.RIGHT, 25.0, fighter, "", "instagib")
	assert(instant.lifetime < 0.0)
	var instant_target := battle.fighters[1]
	instant_target.shield_time = 1.0
	instant_target.velocity = Vector2.ZERO
	var target_lives := instant_target.lives
	var instagib_hits := fighter.shots_hit
	instant._on_body_entered(instant_target)
	assert(instant_target.lives == target_lives)
	assert(is_equal_approx(instant_target.velocity.x, 875.0))
	assert(fighter.shots_hit == instagib_hits + 1)
	var boundary_bullet := instant_scene.instantiate() as ReconstructedBullet
	battle.add_child(boundary_bullet)
	boundary_bullet.launch(Vector2(1499.0, -300.0), Vector2.RIGHT, 25.0, fighter, "")
	boundary_bullet._physics_process(1.0 / 35.0)
	assert(boundary_bullet.is_queued_for_deletion())
	instant_target.shield_time = 0.0
	assert(instant_target.apply_instagib(fighter, Vector2.RIGHT, 25.0))
	assert(instant_target.lives == target_lives - 1)
	var crate := battle.spawn_crate(fighter.global_position)
	var crates_before := fighter.crates_collected
	assert(not fighter._can_drop_through())
	crate._on_body_entered(fighter)
	assert(not crate.collected_once)
	battle._on_pickup_collected(crate, fighter)
	assert(fighter.crates_collected == crates_before + 1)
	assert(fighter.weapon_id >= 10 and fighter.weapon_id <= 86)
	var lives_before := fighter.lives
	var powerups_before := fighter.powerups_collected
	var life_powerup := battle.spawn_powerup(fighter.global_position, 0)
	battle._on_pickup_collected(life_powerup, fighter)
	assert(fighter.lives == lives_before + 1)
	assert(fighter.powerups_collected == powerups_before + 1)
	var clone_powerup := battle.spawn_powerup(Vector2(-500.0, -500.0), 4)
	var fighters_before_clone := battle.fighters.size()
	battle._on_pickup_collected(clone_powerup, fighter)
	assert(battle.fighters.size() == fighters_before_clone)
	await get_tree().process_frame
	await get_tree().process_frame
	assert(battle.fighters.size() == fighters_before_clone + 1)
	assert(battle.fighters[-1].team_number == fighter.team_number)
	var saved_shots := fighter.shots_fired
	var saved_hits := fighter.shots_hit
	var saved_score := fighter.score_points
	fighter.shots_fired = 3
	fighter.shots_hit = 1
	fighter.score_points = 500
	assert(fighter.accuracy_percent() == 33)
	assert(fighter.final_score() == 165)
	var result_row := fighter.statistics_row()
	assert(result_row.get("pickups") == fighter.crates_collected + fighter.powerups_collected)
	fighter.shots_fired = saved_shots
	fighter.shots_hit = saved_hits
	fighter.score_points = saved_score
	assert(battle.result_rows().size() == 2)
	battle.round_finish_age_frames = 119.0
	battle._update_results(1.0 / 35.0)
	assert(battle.results_overlay.visible)
	assert(battle.results_grid.get_child_count() == 33)
	battle.queue_free()
	await get_tree().process_frame
	assert(GameState.start_campaign(16))
	var campaign_battle := battle_scene.instantiate() as ReconstructedBattle
	add_child(campaign_battle)
	await get_tree().process_frame
	assert(campaign_battle.map_number == 16)
	assert(campaign_battle.fighters.size() == 4)
	assert(campaign_battle.fighters.filter(
		func(item: ReconstructedFighter) -> bool: return item.is_ai
	).size() == 3)
	assert(campaign_battle.fighters[1].team_number == 2)
	assert(campaign_battle.fighters[0].damage_multiplier == 1.0)
	campaign_battle.queue_free()
	await get_tree().process_frame
	assert(GameState.start_challenge(2))
	var challenge_battle := battle_scene.instantiate() as ReconstructedBattle
	add_child(challenge_battle)
	await get_tree().process_frame
	assert(challenge_battle.map_number == 1)
	assert(challenge_battle.fighters.size() == 1)
	assert(challenge_battle.challenge_waves.size() == 7)
	assert(challenge_battle.challenge_targets.size() == 2)
	for target: ReconstructedChallengeTarget in challenge_battle.challenge_targets.duplicate():
		target.apply_hit(Vector2.RIGHT, 100.0, challenge_battle.fighters[0])
	await get_tree().process_frame
	assert(challenge_battle.challenge_wave_index == 1)
	assert(challenge_battle.challenge_targets.size() == 2)
	challenge_battle.queue_free()
	await get_tree().process_frame
	GameState.configure_custom_battle(3, 4, 10)
	var gun_game := battle_scene.instantiate() as ReconstructedBattle
	add_child(gun_game)
	await get_tree().process_frame
	assert(gun_game.fighters.size() == 4)
	assert(gun_game.fighters[0].weapon_id == 2)
	gun_game.fighters[1].apply_hit(Vector2.RIGHT, 1.0, gun_game.fighters[0])
	gun_game.fighters[1].ring_out()
	assert(gun_game.fighters[0].current_level == 2)
	assert(gun_game.fighters[0].weapon_id == 29)
	gun_game.queue_free()
	await get_tree().process_frame
	GameState.configure_custom_battle(4, 5, 10)
	var survival := battle_scene.instantiate() as ReconstructedBattle
	add_child(survival)
	await get_tree().process_frame
	survival.survival_rest_time = 0.0
	survival._update_survival(0.0)
	assert(survival.survival_wave == 1)
	assert(survival.survival_enemies.size() == 1)
	assert(survival.survival_enemies[0].weapon_id == 1)
	assert(not survival.survival_enemies[0].seeks_pickups)
	assert(survival.survival_players[0].damage_multiplier == 0.6)
	survival.queue_free()
	await get_tree().process_frame
	assert(GameState.start_campaign(13))
	var one_life_mission := battle_scene.instantiate() as ReconstructedBattle
	add_child(one_life_mission)
	await get_tree().process_frame
	assert(one_life_mission.fighters[0].lives == 1)
	assert(one_life_mission.fighters[0].perk_id == 0)
	assert(one_life_mission.fighters[1].lives == 5)
	one_life_mission.queue_free()
	await get_tree().process_frame
	GameState.current_screen = GameState.Screen.MAIN_MENU
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	var main := main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	var navigation := main.get_node("Interface/NavigationPanel/Navigation") as VBoxContainer
	var navigation_panel := main.get_node("Interface/NavigationPanel") as PanelContainer
	var hotspots := main.get_node("Interface/Hotspots") as Control
	assert(not navigation_panel.visible)
	assert(navigation.get_child_count() == 0)
	assert(hotspots.get_child_count() == 6)
	var custom_button := hotspots.get_child(1) as Button
	assert(custom_button.tooltip_text == "自定义模式")
	custom_button.pressed.emit()
	await get_tree().process_frame
	assert(GameState.current_screen == GameState.Screen.CUSTOM_GAME)
	assert(main.custom_setup_page == 0)
	assert(main.background.texture.resource_path.ends_with("custom_game.png"))
	assert(main.custom_map_selection == 21)
	assert(main.custom_lives == 15)
	assert(GameState.custom_crates_enabled == false)
	assert(GameState.custom_powerups_enabled == false)
	main._continue_custom_setup()
	await get_tree().process_frame
	assert(GameState.current_screen == GameState.Screen.CUSTOM_GAME)
	assert(main.custom_setup_page == 1)
	assert(main.background.texture.resource_path.ends_with("custom_map.png"))
	main._continue_custom_setup()
	await get_tree().process_frame
	assert(GameState.current_screen == GameState.Screen.PLAYER_SETUP)
	assert(not navigation_panel.visible)
	main._back_player_setup()
	await get_tree().process_frame
	assert(GameState.current_screen == GameState.Screen.CUSTOM_GAME)
	assert(main.custom_setup_page == 1)
	GameState.set_screen(GameState.Screen.MAIN_MENU)
	await get_tree().process_frame
	main._enter_campaign()
	await get_tree().process_frame
	assert(GameState.current_screen == GameState.Screen.CAMPAIGN)
	assert(main.campaign_page == 0)
	assert(main.background.texture.resource_path.ends_with("campaign_select.png"))
	main._show_campaign_detail(1)
	await get_tree().process_frame
	assert(main.campaign_page == 1)
	assert(main.background.texture.resource_path.ends_with("campaign.png"))
	main._back_campaign()
	await get_tree().process_frame
	assert(main.campaign_page == 0)
	GameState.set_screen(GameState.Screen.CHALLENGES)
	await get_tree().process_frame
	assert(not navigation_panel.visible)
	main._select_challenge(7)
	await get_tree().process_frame
	assert(main.challenge_selection == 7)
	assert(hotspots.get_children().any(func(node: Node) -> bool: return node is Button and node.tooltip_text == "Crate Collection"))
	GameState.set_screen(GameState.Screen.CREDITS)
	await get_tree().process_frame
	assert(not navigation_panel.visible)
	assert(hotspots.get_child_count() == 1)
	GameState.set_screen(GameState.Screen.ARMORY)
	await get_tree().process_frame
	assert(not navigation_panel.visible)
	main._select_armory_category(4)
	await get_tree().process_frame
	assert(main.background.texture.resource_path.ends_with("armory_5.png"))
	main._select_armory_weapon(55)
	assert(main.armory_weapon_id == 55)
	main._start_armory_test()
	await get_tree().process_frame
	assert(GameState.session_kind == GameState.SessionKind.WEAPON_TEST)
	assert(GameState.map_number == 13)
	assert(GameState.battle_roster_entries()[0].get("weaponId") == 55)
	assert(not GameState.crates_enabled())
	assert(not GameState.powerups_enabled())
	assert(main.battle._return_screen() == GameState.Screen.ARMORY)
	GameState.set_screen(GameState.Screen.ARMORY)
	await get_tree().process_frame
	GameState.set_screen(GameState.Screen.OPTIONS)
	await get_tree().process_frame
	assert(not navigation_panel.visible)
	assert(main.background.texture.resource_path.ends_with("options.png"))
	assert(hotspots.get_children().filter(func(node: Node) -> bool: return node is Button and node.tooltip_text.begins_with("玩家")).size() == 24)
	main._begin_key_assignment(0, 4)
	assert(main.pending_control_player == 0 and main.pending_control_action == 4)
	var invalid_key := InputEventKey.new()
	invalid_key.keycode = KEY_SPACE
	invalid_key.physical_keycode = KEY_SPACE
	invalid_key.pressed = true
	main._input(invalid_key)
	assert(main.pending_control_player == 0)
	var replacement_key := InputEventKey.new()
	replacement_key.keycode = KEY_V
	replacement_key.physical_keycode = KEY_V
	replacement_key.pressed = true
	main._input(replacement_key)
	assert(main.pending_control_player == -1)
	assert(SaveService.control_keys[0][4] == KEY_V)
	assert((InputMap.action_get_events("p1_fire")[0] as InputEventKey).physical_keycode == KEY_V)
	main._set_quality(3)
	assert(SaveService.quality_level == 3)
	assert(main.get_viewport().msaa_2d == 2)
	main._set_music(false)
	main._set_sound(false)
	assert(not SaveService.music_enabled and not SaveService.sound_enabled)
	GameState.set_screen(GameState.Screen.ARMORY)
	await get_tree().process_frame
	GameState.configure_custom_battle(1, 1, 10, 3, 4)
	var local_roster := GameState.battle_roster_entries()
	assert(local_roster.filter(func(entry: Dictionary) -> bool: return not entry.get("isAi", true)).size() == 3)
	assert(local_roster[0].get("name") == "测试玩家")
	assert(local_roster[0].get("perk") == 11)
	print("SMOKE_OK weapons=86 maps=21 map_scene_layers=63 parallax=0.9+0.5+1.0 audio=62 cosmetics=87 character_animation_frames=37 save=progress+settings+profiles+controls+quality profiles=4 perks=13 ui=original-options+original-armory+weapon-test+original-campaign-flow+original-challenge-layout+original-custom-flow+keyboard+mouse+pause local_players=1-4 campaign_coop=2 input=double-jump+triple-jump+drop-through projectile_types=normal+pellet+instagib+minigun effects=invisibility+shield+stealth-reveal+mini-curve missions=16 challenges=7 survival_waves=70 gun_game=upgrade custom_fighters=4 campaign_fighters=4 ai=target+pickup-priority camera=original-bounds+smooth-pan+offscreen-arrows stats=kills+deaths+shots+hits+pickups+score killfeed=120-frames results=original-formula movement=original-accel+friction+gravity projectile_push=horizontal+shield-scaled projectile_origin=original-height+mini-scale projectile_bounds=-600..1500 shotgun=original-spread+speed+lifetime+hit-gate explosion=distance+duck+resistance grenade_motion=original-gravity+fuses fire=original-equip-delay+ammo-order challenge_waves=7 grenade=charged pickups=crate-interact+powerup reload=timeline")
	get_tree().quit(0)
