extends Control
## Pause Menu overlay for Bay 01.

signal resume_pressed()
signal restart_pressed()
signal dashboard_pressed()

@onready var title_label: Label = $CenterPanel/VBox/TitleLabel
@onready var resume_button: Button = $CenterPanel/VBox/ResumeButton
@onready var restart_button: Button = $CenterPanel/VBox/RestartButton
@onready var dashboard_button: Button = $CenterPanel/VBox/DashboardButton

func _ready() -> void:
	visible = false
	title_label.text = Localization.get_text("pause_title", "PAUSED")
	resume_button.text = Localization.get_text("pause_resume", "Resume")
	restart_button.text = Localization.get_text("pause_restart", "Restart Room")
	dashboard_button.text = Localization.get_text("pause_dashboard", "Exit to Dashboard")

	resume_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("resume_pressed")
	)
	restart_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("restart_pressed")
	)
	dashboard_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		emit_signal("dashboard_pressed")
	)
