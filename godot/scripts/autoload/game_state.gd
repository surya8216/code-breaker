extends Node
## Central state, local save persistence, Progress Passport scoring, and mobile orientation control.

signal state_updated()
signal settings_updated()

const SAVE_PATH := "user://code_breaker_save.json"

const CONCEPT_IDS := [
	"sequence",
	"variables",
	"operators",
	"conditions",
	"loops",
	"functions",
	"lists",
	"debugging"
]

var player_name: String = "Cadet"
var auth_type: String = "guest" # "guest" | "google"
var selected_mode: String = "beginner" # "beginner" | "learning" | "developer"
var xp: int = 0
var streak: int = 0

var settings: Dictionary = {
	"graphics_preset": "Medium", # "Low" | "Medium" | "High"
	"text_scale": "Normal", # "Normal" | "Large" | "XL"
	"high_contrast": false,
	"colorblind_safe": true,
	"subtitles": true,
	"reduced_motion": false,
	"haptics": true,
	"joystick_size": 1.0,
	"camera_sensitivity": 1.0,
	"sound_enabled": true
}

var missions: Dictionary = {}
var skills: Dictionary = {}
var recent_history: Array = []

func _ready() -> void:
	_init_defaults()
	load_save()

func _init_defaults() -> void:
	if missions.is_empty():
		missions["m01_robot_route"] = _default_mission_dict()
	else:
		for mid in missions.keys():
			var d: Dictionary = missions[mid]
			if not d.has("run_failed_attempts"):
				d["run_failed_attempts"] = 0
			if not d.has("run_hints_used"):
				d["run_hints_used"] = 0
	for concept in CONCEPT_IDS:
		if not skills.has(concept):
			skills[concept] = {
				"score": 0,
				"level": "Novice",
				"evidence_count": 0,
				"completed_missions": [],
				"consecutive_fails": 0
			}

func _default_mission_dict() -> Dictionary:
	return {
		"status": "unlocked", # "locked" | "unlocked" | "completed"
		"attempts": 0,
		"failed_attempts": 0,
		"hints_used": 0,
		"run_failed_attempts": 0,
		"run_hints_used": 0,
		"best_score": 0,
		"stars": 0,
		"completed_at": ""
	}

func get_mission_state(mission_id: String) -> Dictionary:
	if not missions.has(mission_id):
		missions[mission_id] = _default_mission_dict()
	return missions[mission_id]

func begin_mission_run(mission_id: String) -> void:
	var m := get_mission_state(mission_id)
	m["run_failed_attempts"] = 0
	m["run_hints_used"] = 0
	missions[mission_id] = m
	save_game()

func record_hint_used(mission_id: String) -> void:
	var m := get_mission_state(mission_id)
	m["hints_used"] = int(m.get("hints_used", 0)) + 1
	m["run_hints_used"] = int(m.get("run_hints_used", 0)) + 1
	save_game()
	emit_signal("state_updated")

func record_mission_attempt(mission_id: String, concept: String, passed: bool, reward_xp: int) -> Dictionary:
	var m := get_mission_state(mission_id)
	m["attempts"] = int(m.get("attempts", 0)) + 1

	if not skills.has(concept):
		skills[concept] = {
			"score": 0,
			"level": "Novice",
			"evidence_count": 0,
			"completed_missions": [],
			"consecutive_fails": 0
		}
	var sk: Dictionary = skills[concept]
	var prev_score: int = int(sk.get("score", 0))
	var was_completed: bool = str(m.get("status", "")) == "completed"
	var run_fails_before: int = int(m.get("run_failed_attempts", 0))
	var run_hints_before: int = int(m.get("run_hints_used", 0))
	var delta: int = calculate_concept_delta(passed, run_fails_before, run_hints_before, was_completed)
	var earned_xp: int = 0
	var stars: int = int(m.get("stars", 0))

	if passed:
		var run_stars := calculate_stars(run_fails_before, run_hints_before)
		stars = max(stars, run_stars)

		m["status"] = "completed"
		m["stars"] = stars
		m["best_score"] = max(int(m.get("best_score", 0)), stars * 33 + 1)
		m["completed_at"] = Time.get_datetime_string_from_system(true)
		m["run_failed_attempts"] = 0
		m["run_hints_used"] = 0

		if not was_completed:
			earned_xp = reward_xp
			xp += earned_xp
			streak += 1

		sk["consecutive_fails"] = 0
		var completed_list: Array = sk.get("completed_missions", [])
		if not completed_list.has(mission_id):
			completed_list.append(mission_id)
			sk["completed_missions"] = completed_list
			sk["evidence_count"] = completed_list.size()
	else:
		m["failed_attempts"] = int(m.get("failed_attempts", 0)) + 1
		m["run_failed_attempts"] = run_fails_before + 1
		if not was_completed:
			sk["consecutive_fails"] = int(sk.get("consecutive_fails", 0)) + 1

	var new_score: int = clampi(prev_score + delta, 0, 100)
	sk["score"] = new_score
	sk["level"] = compute_mastery_level(new_score, int(sk.get("evidence_count", 0)))
	skills[concept] = sk
	missions[mission_id] = m

	recent_history.push_front({
		"mission_id": mission_id,
		"passed": passed,
		"timestamp": Time.get_datetime_string_from_system(true)
	})
	if recent_history.size() > 5:
		recent_history.resize(5)

	save_game()
	emit_signal("state_updated")
	return {
		"earned_xp": earned_xp,
		"concept_delta": delta,
		"concept_score": new_score,
		"concept_level": sk["level"],
		"stars": stars,
		"consecutive_fails": int(sk["consecutive_fails"])
	}

static func calculate_stars(run_fails_before: int, run_hints_before: int) -> int:
	if run_fails_before == 0 and run_hints_before == 0:
		return 3
	if run_fails_before >= 2:
		return 1
	return 2

static func calculate_concept_delta(
	passed: bool,
	run_fails_before: int,
	run_hints_before: int,
	already_completed: bool
) -> int:
	if already_completed:
		return 0
	if not passed:
		return -2
	if run_fails_before == 0 and run_hints_before == 0:
		return 15
	if run_fails_before >= 2:
		return 5
	if run_hints_before > 0:
		return 8
	return 8

static func compute_mastery_level(score: int, evidence_count: int) -> String:
	if score >= 85 and evidence_count >= 3:
		return "Mastered"
	if score >= 60:
		return "Skilled"
	if score >= 25:
		return "Learning"
	return "Novice"

func build_ui_theme() -> Theme:
	if not bool(settings.get("high_contrast", false)):
		return null

	var theme := Theme.new()
	var panel_box := StyleBoxFlat.new()
	panel_box.bg_color = Color(0.0, 0.0, 0.0, 0.96)
	panel_box.border_color = Color(1.0, 0.9, 0.1, 1.0)
	panel_box.set_border_width_all(3)
	panel_box.set_corner_radius_all(6)
	panel_box.set_content_margin_all(12)
	theme.set_stylebox("panel", "PanelContainer", panel_box)

	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.04, 0.04, 0.06, 1.0)
	btn_normal.border_color = Color(0.25, 0.92, 1.0, 1.0)
	btn_normal.set_border_width_all(3)
	btn_normal.set_corner_radius_all(6)
	btn_normal.set_content_margin_all(10)

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.12, 0.16, 0.24, 1.0)
	btn_hover.border_color = Color(1.0, 0.9, 0.1, 1.0)

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.border_color = Color(0.45, 0.45, 0.45, 1.0)

	for cls in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", cls, btn_normal)
		theme.set_stylebox("hover", cls, btn_hover)
		theme.set_stylebox("pressed", cls, btn_hover)
		theme.set_stylebox("focus", cls, btn_hover)
		theme.set_stylebox("disabled", cls, btn_disabled)
		theme.set_color("font_color", cls, Color(1.0, 1.0, 1.0, 1.0))
		theme.set_color("font_hover_color", cls, Color(1.0, 0.95, 0.3, 1.0))
		theme.set_color("font_focus_color", cls, Color(1.0, 0.95, 0.3, 1.0))
		theme.set_color("font_disabled_color", cls, Color(0.7, 0.7, 0.7, 1.0))

	theme.set_color("font_color", "Label", Color(1.0, 1.0, 1.0, 1.0))
	return theme

func get_next_recommendation() -> String:
	var m1 := get_mission_state("m01_robot_route")
	if str(m1.get("status", "")) != "completed":
		return Localization.get_text("passport_next_m1")
	return Localization.get_text("passport_next_m2")

func get_text_multiplier() -> float:
	match str(settings.get("text_scale", "Normal")):
		"Large":
			return 1.18
		"XL":
			return 1.35
		_:
			return 1.0

func set_portrait_mode() -> void:
	if OS.has_feature("mobile") and not OS.has_feature("web"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_PORTRAIT)

func set_landscape_mode() -> void:
	if OS.has_feature("mobile") and not OS.has_feature("web"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

func trigger_haptic(duration_ms: int = 25) -> void:
	if bool(settings.get("haptics", true)) and OS.has_feature("mobile") and not OS.has_feature("web"):
		Input.vibrate_handheld(duration_ms)

func save_game() -> void:
	var payload := {
		"version": 1,
		"player_name": player_name,
		"auth_type": auth_type,
		"selected_mode": selected_mode,
		"xp": xp,
		"streak": streak,
		"settings": settings,
		"missions": missions,
		"skills": skills,
		"recent_history": recent_history
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "\t"))

func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var data: Dictionary = parsed
	player_name = str(data.get("player_name", "Cadet"))
	auth_type = str(data.get("auth_type", "guest"))
	selected_mode = str(data.get("selected_mode", "beginner"))
	xp = int(data.get("xp", 0))
	streak = int(data.get("streak", 0))
	if typeof(data.get("settings")) == TYPE_DICTIONARY:
		for k in data["settings"]:
			settings[k] = data["settings"][k]
	if typeof(data.get("missions")) == TYPE_DICTIONARY:
		missions = data["missions"]
	if typeof(data.get("skills")) == TYPE_DICTIONARY:
		skills = data["skills"]
	if typeof(data.get("recent_history")) == TYPE_ARRAY:
		recent_history = data["recent_history"]
	_init_defaults()

func reset_save() -> void:
	xp = 0
	streak = 0
	missions.clear()
	skills.clear()
	recent_history.clear()
	_init_defaults()
	save_game()
	emit_signal("state_updated")
