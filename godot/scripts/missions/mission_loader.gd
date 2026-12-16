extends RefCounted
class_name MissionLoader
## Loads data-driven mission definitions from res://missions/.

static func load_mission(mission_id: String) -> Dictionary:
	var path := "res://missions/%s.json" % mission_id
	if not FileAccess.file_exists(path):
		push_error("Mission file not found: " + path)
		return {}

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot read mission file: " + path)
		return {}

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Invalid JSON in mission file: " + path)
		return {}

	return parsed
