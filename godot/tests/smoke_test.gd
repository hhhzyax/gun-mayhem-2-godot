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
	var battle_scene := load("res://scenes/gameplay/battle.tscn") as PackedScene
	var battle := battle_scene.instantiate() as ReconstructedBattle
	add_child(battle)
	await get_tree().process_frame
	assert(battle.fighters.size() == 2)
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
	print("SMOKE_OK weapons=86 maps=21 missions=16 challenges=7 custom_fighters=2 campaign_fighters=4 ai=3 challenge_waves=7 projectile=spawned")
	get_tree().quit(0)
