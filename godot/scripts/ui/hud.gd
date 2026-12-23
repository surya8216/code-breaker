extends Control
## Gameplay HUD for third-person sci-fi horror exploration:
## objective banner, dynamic horror vignette overlay, virtual joystick, touch look pad,
## sprint/crouch/flashlight buttons, contextual Interact button, log popup, skip cinematic, and subtitles.

signal interact_pressed()
signal pause_pressed()
signal sprint_toggled()
signal crouch_toggled()
signal flashlight_toggled()
signal skip_cinematic_pressed()

@onready var horror_overlay: ColorRect = $HorrorOverlay
@onready var virtual_joystick: Control = $VirtualJoystick
@onready var touch_look_pad: Control = $TouchLookPad
@onready var objective_label: Label = $TopBar/ObjectivePanel/ObjectiveLabel
@onready var pause_button: Button = $TopBar/PauseButton
@onready var interact_button: Button = $InteractButton
@onready var sprint_button: Button = $ActionCluster/SprintButton
@onready var crouch_button: Button = $ActionCluster/CrouchButton
@onready var flashlight_button: Button = $ActionCluster/FlashlightButton
@onready var skip_cinematic_button: Button = $SkipCinematicButton
@onready var log_banner_panel: PanelContainer = $LogBannerPanel
@onready var log_banner_label: Label = $LogBannerPanel/LogBannerLabel
@onready var subtitle_label: Label = $SubtitlePanel/SubtitleLabel
@onready var subtitle_panel: PanelContainer = $SubtitlePanel

var _subtitle_timer: float = 0.0
var _log_timer: float = 0.0

func _ready() -> void:
	interact_button.visible = false
	subtitle_panel.visible = false
	log_banner_panel.visible = false
	skip_cinematic_button.visible = false

	interact_button.pressed.connect(func(): emit_signal("interact_pressed"))
	pause_button.pressed.connect(func(): emit_signal("pause_pressed"))
	sprint_button.pressed.connect(func(): emit_signal("sprint_toggled"))
	crouch_button.pressed.connect(func(): emit_signal("crouch_toggled"))
	flashlight_button.pressed.connect(func(): emit_signal("flashlight_toggled"))
	skip_cinematic_button.pressed.connect(func(): emit_signal("skip_cinematic_pressed"))

	AudioManager.subtitle_triggered.connect(_on_subtitle_triggered)
	pause_button.text = Localization.get_text("hud_pause", "Pause")
	skip_cinematic_button.text = Localization.get_text("hud_skip_cinematic", "Skip")
	update_stance_buttons(false, false)
	update_flashlight_button(true)
	refresh_accessibility_and_layout()

func _process(delta: float) -> void:
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			subtitle_panel.visible = false
	if _log_timer > 0.0:
		_log_timer -= delta
		if _log_timer <= 0.0:
			log_banner_panel.visible = false

func set_objective(text: String) -> void:
	objective_label.text = "%s %s" % [Localization.get_text("hud_objective_prefix", "OBJECTIVE:"), text]

func set_interact_prompt(prompt_text: String) -> void:
	if prompt_text.is_empty():
		interact_button.visible = false
	else:
		interact_button.text = prompt_text
		interact_button.visible = true

func show_log_message(message: String) -> void:
	log_banner_label.text = message
	log_banner_panel.visible = true
	_log_timer = 5.0

func set_cinematic_mode(active: bool) -> void:
	skip_cinematic_button.visible = active
	virtual_joystick.visible = not active
	$ActionCluster.visible = not active
	if active:
		interact_button.visible = false

func update_stance_buttons(sprinting: bool, crouching: bool) -> void:
	sprint_button.text = Localization.get_text("hud_sprint_on" if sprinting else "hud_sprint", "Sprint")
	crouch_button.text = Localization.get_text("hud_crouch_on" if crouching else "hud_crouch", "Crouch")
	sprint_button.modulate = Color(0.32, 0.92, 1.0) if sprinting else Color(1.0, 1.0, 1.0)
	crouch_button.modulate = Color(0.98, 0.78, 0.25) if crouching else Color(1.0, 1.0, 1.0)

func update_flashlight_button(enabled: bool) -> void:
	flashlight_button.text = Localization.get_text("hud_light_on" if enabled else "hud_light_off", "Light")
	flashlight_button.modulate = Color(0.95, 0.98, 0.72) if enabled else Color(0.68, 0.74, 0.82)

func set_fear_pulse(intensity: float) -> void:
	if horror_overlay != null and horror_overlay.material is ShaderMaterial:
		var mat := horror_overlay.material as ShaderMaterial
		var high_contrast := bool(GameState.settings.get("high_contrast", false))
		var reduced := bool(GameState.settings.get("reduced_motion", false))
		mat.set_shader_parameter("fear_pulse", 0.0 if (high_contrast or reduced) else clampf(intensity, 0.0, 1.0))

func refresh_accessibility_and_layout() -> void:
	if virtual_joystick != null and virtual_joystick.has_method("apply_size_scale"):
		virtual_joystick.apply_size_scale(float(GameState.settings.get("joystick_size", 1.0)))
	var mult := GameState.get_text_multiplier()
	if objective_label != null:
		objective_label.add_theme_font_size_override("font_size", int(18 * mult))
	if interact_button != null:
		interact_button.add_theme_font_size_override("font_size", int(20 * mult))
	if horror_overlay != null and horror_overlay.material is ShaderMaterial:
		var mat := horror_overlay.material as ShaderMaterial
		var hc := bool(GameState.settings.get("high_contrast", false))
		var rm := bool(GameState.settings.get("reduced_motion", false))
		mat.set_shader_parameter("contrast_override", 1.0 if hc else 0.0)
		mat.set_shader_parameter("grain_strength", 0.0 if (hc or rm) else 0.045)

func _on_subtitle_triggered(text: String) -> void:
	if not bool(GameState.settings.get("subtitles", true)):
		return
	subtitle_label.text = text
	subtitle_panel.visible = true
	_subtitle_timer = 2.6
