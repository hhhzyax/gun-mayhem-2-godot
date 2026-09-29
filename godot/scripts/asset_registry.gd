extends Node

const MANIFEST_PATH := "res://data/generated/reconstruction_manifest.json"
const GAMEPLAY_CONFIG_PATH := "res://data/generated/gameplay_config.json"
const CONTENT_CONFIG_PATH := "res://data/generated/content_config.json"
const MAP_ASSETS_PATH := "res://data/generated/map_assets.json"

var manifest: Dictionary = {}
var gameplay_config: Dictionary = {}
var content_config: Dictionary = {}
var map_assets: Dictionary = {}
var is_valid := false
var error_message := ""


func _ready() -> void:
	reload_manifest()
	reload_gameplay_config()
	reload_content_config()
	reload_map_assets()


func reload_manifest() -> bool:
	is_valid = false
	error_message = ""
	if not FileAccess.file_exists(MANIFEST_PATH):
		error_message = "Missing reconstruction manifest: %s" % MANIFEST_PATH
		push_error(error_message)
		return false
	var file := FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if file == null:
		error_message = "Unable to open reconstruction manifest"
		push_error(error_message)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		error_message = "Reconstruction manifest is not a JSON object"
		push_error(error_message)
		return false
	manifest = parsed
	var source: Dictionary = manifest.get("source", {})
	var validation: Dictionary = manifest.get("validation", {})
	is_valid = (
		source.get("stageWidth") == 900
		and source.get("stageHeight") == 600
		and source.get("frameRate") == 35
		and validation.get("passed") == true
	)
	if not is_valid:
		error_message = "Reconstruction manifest failed runtime validation"
		push_error(error_message)
	return is_valid


func export_summary(export_root: String) -> Dictionary:
	var exports: Dictionary = manifest.get("exports", {})
	return exports.get(export_root, {})


func reload_gameplay_config() -> bool:
	gameplay_config = {}
	if not FileAccess.file_exists(GAMEPLAY_CONFIG_PATH):
		push_error("Missing gameplay config: %s" % GAMEPLAY_CONFIG_PATH)
		return false
	var file := FileAccess.open(GAMEPLAY_CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open gameplay config")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Gameplay config is not a JSON object")
		return false
	var validation: Dictionary = parsed.get("validation", {})
	if validation.get("passed") != true:
		push_error("Gameplay config failed extraction validation")
		return false
	gameplay_config = parsed
	return true


func weapon(weapon_id: int) -> Dictionary:
	var weapons: Array = gameplay_config.get("weapons", [])
	if weapon_id < 1 or weapon_id > weapons.size():
		return {}
	return weapons[weapon_id - 1]


func physics_config() -> Dictionary:
	return gameplay_config.get("physics", {})


func perk(perk_id: int) -> Dictionary:
	var perks: Array = gameplay_config.get("perks", [])
	if perk_id < 1 or perk_id > perks.size():
		return {}
	return perks[perk_id - 1]


func reload_map_assets() -> bool:
	map_assets = {}
	if not FileAccess.file_exists(MAP_ASSETS_PATH):
		push_error("Missing map assets: %s" % MAP_ASSETS_PATH)
		return false
	var file := FileAccess.open(MAP_ASSETS_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open map assets")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary or parsed.get("validation", {}).get("passed") != true:
		push_error("Map assets failed extraction validation")
		return false
	map_assets = parsed
	return true


func map_layer_path(map_id: int, layer_name: String) -> String:
	for entry_value: Variant in map_assets.get("maps", []):
		var entry: Dictionary = entry_value
		if int(entry.get("mapId", 0)) == map_id and String(entry.get("layer", "")) == layer_name:
			var relative_path := String(entry.get("outputPath", ""))
			if relative_path.begins_with("godot/"):
				return "res://" + relative_path.trim_prefix("godot/")
	push_error("Missing map layer %d/%s" % [map_id, layer_name])
	return ""


func reload_content_config() -> bool:
	content_config = {}
	if not FileAccess.file_exists(CONTENT_CONFIG_PATH):
		push_error("Missing content config: %s" % CONTENT_CONFIG_PATH)
		return false
	var file := FileAccess.open(CONTENT_CONFIG_PATH, FileAccess.READ)
	if file == null:
		push_error("Unable to open content config")
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Content config is not a JSON object")
		return false
	if parsed.get("validation", {}).get("passed") != true:
		push_error("Content config failed extraction validation")
		return false
	content_config = parsed
	return true


func campaign_mission(mission_id: int) -> Dictionary:
	var missions: Array = content_config.get("campaign", [])
	if mission_id < 1 or mission_id > missions.size():
		return {}
	return missions[mission_id - 1]


func challenge(challenge_id: int) -> Dictionary:
	var challenges: Array = content_config.get("challenges", [])
	if challenge_id < 1 or challenge_id > challenges.size():
		return {}
	return challenges[challenge_id - 1]


func survival_wave(wave_id: int) -> Dictionary:
	var waves: Array = content_config.get("survivalWaves", [])
	if wave_id < 1 or wave_id > waves.size():
		return {}
	return waves[wave_id - 1]


func map_platforms(map_id: int) -> Array:
	var maps: Array = content_config.get("mapPlatforms", [])
	if map_id < 1 or map_id > maps.size():
		return []
	return maps[map_id - 1].get("rectangles", [])


func map_drop_area(map_id: int) -> Dictionary:
	var areas: Array = content_config.get("mapDropAreas", [])
	if map_id < 1 or map_id > areas.size():
		return {"x": 80.0, "width": 740.0}
	return areas[map_id - 1]


func map_spawn_area(map_id: int) -> Dictionary:
	var areas: Array = content_config.get("mapSpawnAreas", [])
	if map_id < 1 or map_id > areas.size():
		return {"x": 80.0, "width": 740.0}
	return areas[map_id - 1]
