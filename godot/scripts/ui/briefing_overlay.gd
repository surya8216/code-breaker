extends Control
## Mission Briefing overlay: max 3 short story lines, clear objective, and one-tap Skip.

signal briefing_finished()

@onready var title_label: Label = $CenterPanel/VBox/TitleLabel
@onready var story_label: Label = $CenterPanel/VBox/StoryLabel
@onready var goal_label: Label = $CenterPanel/VBox/GoalLabel
@onready var skip_button: Button = $CenterPanel/VBox/ButtonRow/SkipButton
@onready var begin_button: Button = $CenterPanel/VBox/ButtonRow/BeginButton

func _ready() -> void:
	visible = false
	skip_button.pressed.connect(_on_continue)
	begin_button.pressed.connect(_on_continue)
	skip_button.text = Localization.get_text("briefing_skip", "Skip")
	begin_button.text = Localization.get_text("briefing_begin", "Open Terminal")

func show_briefing(mission: Dictionary) -> void:
	title_label.text = str(mission.get("title", "MISSION"))
	var lines: Array = mission.get("story", [])
	var clamped_lines: Array = []
	for i in range(mini(lines.size(), 3)):
		clamped_lines.append(str(lines[i]))
	story_label.text = "\n".join(clamped_lines)
	goal_label.text = "Goal: " + str(mission.get("objective", ""))

	var mult := GameState.get_text_multiplier()
	title_label.add_theme_font_size_override("font_size", int(26 * mult))
	story_label.add_theme_font_size_override("font_size", int(18 * mult))
	goal_label.add_theme_font_size_override("font_size", int(18 * mult))
	visible = true

func _on_continue() -> void:
	AudioManager.play_sfx("ui_click")
	emit_signal("briefing_finished")
