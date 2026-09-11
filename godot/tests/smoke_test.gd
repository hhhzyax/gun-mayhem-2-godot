extends Node


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	assert(AssetRegistry.reload_gameplay_config())
	assert(AssetRegistry.reload_content_config())
	assert(AssetRegistry.weapon(1).get("symbol") == "gun_m1911")
	assert(AssetRegistry.weapon(86).get("symbol") == "gun_D5")
	assert(AssetRegistry.physics_config().get("gravity") == 0.88)
	assert(AssetRegistry.gameplay_config.get("assets", {}).get("maps", []).size() == 21)
	assert(AssetRegistry.campaign_mission(16).get("opponents", []).size() == 3)
	assert(AssetRegistry.challenge(6).get("infiniteOffhand") == true)
	assert(AssetRegistry.map_platforms(1).size() == 6)
	assert(AssetRegistry.map_platforms(15).size() == 14)
	var battle_scene := load("res://scenes/gameplay/battle.tscn") as PackedScene
	var battle := battle_scene.instantiate() as ReconstructedBattle
	add_child(battle)
	await get_tree().process_frame
	assert(battle.fighters.size() == 2)
	assert(battle.platform_nodes.size() == 6)
	assert(battle.fighters[1].is_ai)
	var fighter := battle.fighters[0]
	var ammo_before := fighter.ammo
	assert(fighter.try_fire())
	assert(fighter.ammo == ammo_before - 1)
	await get_tree().physics_frame
	assert(find_children("*", "ReconstructedBullet", true, false).size() > 0)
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
	print("SMOKE_OK weapons=86 maps=21 missions=16 challenges=7 survival_waves=70 gun_game=upgrade custom_fighters=4 campaign_fighters=4 ai=3 challenge_waves=7 projectile=spawned")
	get_tree().quit(0)
