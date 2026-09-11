extends Node

const MANIFEST_PATH := "res://data/generated/reconstruction_manifest.json"

var manifest: Dictionary = {}
var is_valid := false
var error_message := ""


func _ready() -> void:
	reload_manifest()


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
