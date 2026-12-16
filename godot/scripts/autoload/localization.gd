extends Node
## Localization singleton reading string tables from res://assets/localization/{lang}.json.
## Keeps all UI copy externalized so Telugu (te) and Hindi (hi) can be added cleanly later.

signal language_changed(new_lang: String)

var current_language: String = "en"
var _strings: Dictionary = {}

func _ready() -> void:
	load_language(current_language)

func load_language(lang_code: String) -> void:
	var path := "res://assets/localization/%s.json" % lang_code
	if not FileAccess.file_exists(path):
		path = "res://assets/localization/en.json"
		lang_code = "en"

	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Localization file could not be opened: " + path)
		return

	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		_strings = parsed
		current_language = lang_code
		emit_signal("language_changed", current_language)
	else:
		push_warning("Localization JSON invalid in: " + path)

func get_text(key: String, fallback: String = "") -> String:
	if _strings.has(key):
		return str(_strings[key])
	if fallback != "":
		return fallback
	return key
