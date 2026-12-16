extends Control
## Fast, supportive Result Overlay with color-blind-safe status icons, 1-tap Retry (< 3s), and Watch World Change.

signal retry_pressed()
signal watch_world_pressed()

@onready var status_badge: Label = $CenterPanel/VBox/StatusBadge
@onready var title_label: Label = $CenterPanel/VBox/TitleLabel
@onready var message_label: Label = $CenterPanel/VBox/MessageLabel
@onready var stats_label: Label = $CenterPanel/VBox/StatsLabel
@onready var retry_button: Button = $CenterPanel/VBox/ButtonRow/RetryButton
@onready var watch_button: Button = $CenterPanel/VBox/ButtonRow/WatchButton

func _ready() -> void:
	visible = false
	retry_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("retry_pressed")
	)
	watch_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("watch_world_pressed")
	)
	retry_button.text = Localization.get_text("result_retry", "Retry (1 Tap)")
	watch_button.text = Localization.get_text("result_watch_world", "Watch World Change")

func show_result(passed: bool, explanation: String, summary: Dictionary) -> void:
	var colorblind := bool(GameState.settings.get("colorblind_safe", true))
	if passed:
		status_badge.text = "[ PASS ]  ★ %d/3" % int(summary.get("stars", 1))
		status_badge.modulate = Color(0.22, 0.85, 0.98) if colorblind else Color(0.18, 0.9, 0.45)
		title_label.text = Localization.get_text("result_success_title", "SYSTEM RESTORED")
		watch_button.visible = true
	else:
		status_badge.text = "[ TRY AGAIN ]  ▲"
		status_badge.modulate = Color(0.98, 0.65, 0.2)
		title_label.text = Localization.get_text("result_fail_title", "SEQUENCE INCOMPLETE")
		watch_button.visible = false

	message_label.text = explanation

	var delta := int(summary.get("concept_delta", 0))
	var delta_str := ("+%d" % delta) if delta >= 0 else str(delta)
	var earned_xp := int(summary.get("earned_xp", 0))
	stats_label.text = "XP +%d   |   Sequence: %d/100 (%s, %s)" % [
		earned_xp,
		int(summary.get("concept_score", 0)),
		str(summary.get("concept_level", "Novice")),
		delta_str
	]

	var mult := GameState.get_text_multiplier()
	title_label.add_theme_font_size_override("font_size", int(26 * mult))
	message_label.add_theme_font_size_override("font_size", int(18 * mult))
	visible = true
