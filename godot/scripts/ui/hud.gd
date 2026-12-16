extends Control
## Gameplay HUD: Objective banner, contextual Interact button, Virtual Joystick, Touch Look Pad, and subtitles.

signal interact_pressed()
signal pause_pressed()

@onready var virtual_joystick: Control = $VirtualJoystick
@onready var touch_look_pad: Control = $TouchLookPad
@onready var objective_label: Label = $TopBar/ObjectivePanel/ObjectiveLabel
@onready var pause_button: Button = $TopBar/PauseButton
@onready var interact_button: Button = $InteractButton
@onready var subtitle_label: Label = $SubtitlePanel/SubtitleLabel
@onready var subtitle_panel: PanelContainer = $SubtitlePanel

var _subtitle_timer: float = 0.0

func _ready() -> void:
	interact_button.visible = false
	subtitle_panel.visible = false
	interact_button.pressed.connect(func(): emit_signal("interact_pressed"))
	pause_button.pressed.connect(func(): emit_signal("pause_pressed"))
	AudioManager.subtitle_triggered.connect(_on_subtitle_triggered)
	pause_button.text = Localization.get_text("hud_pause", "Pause")
	refresh_accessibility_and_layout()

func _process(delta: float) -> void:
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			subtitle_panel.visible = false

func set_objective(text: String) -> void:
	objective_label.text = "%s %s" % [Localization.get_text("hud_objective_prefix", "OBJECTIVE:"), text]

func set_interact_prompt(prompt_text: String) -> void:
	if prompt_text.is_empty():
		interact_button.visible = false
	else:
		interact_button.text = prompt_text
		interact_button.visible = true

func refresh_accessibility_and_layout() -> void:
	if virtual_joystick != null and virtual_joystick.has_method("apply_size_scale"):
		virtual_joystick.apply_size_scale(float(GameState.settings.get("joystick_size", 1.0)))
	var mult := GameState.get_text_multiplier()
	if objective_label != null:
		objective_label.add_theme_font_size_override("font_size", int(18 * mult))
	if interact_button != null:
		interact_button.add_theme_font_size_override("font_size", int(20 * mult))

func _on_subtitle_triggered(text: String) -> void:
	if not bool(GameState.settings.get("subtitles", true)):
		return
	subtitle_label.text = text
	subtitle_panel.visible = true
	_subtitle_timer = 2.4
