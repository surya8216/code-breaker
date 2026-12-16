extends Control
## Portrait-friendly AppRoot handling Splash -> Dashboard -> Bay 01 Gameplay in under 3 taps,
## plus Progress Passport and Accessibility Settings.

const ROOM_01_SCENE := preload("res://scenes/world/FacilityRoom01.tscn")

@onready var menu_container: Control = $MenuContainer
@onready var splash_view: Control = $MenuContainer/SplashView
@onready var dashboard_view: Control = $MenuContainer/DashboardView
@onready var passport_view: Control = $MenuContainer/PassportView
@onready var settings_view: Control = $MenuContainer/SettingsView
@onready var world_mount: Node = $WorldMount

@onready var guest_button: Button = $MenuContainer/SplashView/VBox/GuestButton
@onready var google_button: Button = $MenuContainer/SplashView/VBox/GoogleButton
@onready var google_notice: Label = $MenuContainer/SplashView/VBox/GoogleNotice

@onready var dash_status_label: Label = $MenuContainer/DashboardView/VBox/StatusCard/StatusVBox/StatusLabel
@onready var dash_continue_button: Button = $MenuContainer/DashboardView/VBox/ContinueButton
@onready var dash_passport_button: Button = $MenuContainer/DashboardView/VBox/SecondaryRow/PassportButton
@onready var dash_settings_button: Button = $MenuContainer/DashboardView/VBox/SecondaryRow/SettingsButton

@onready var passport_bars_box: VBoxContainer = $MenuContainer/PassportView/VBox/Scroll/BarsList
@onready var passport_next_label: Label = $MenuContainer/PassportView/VBox/NextStepLabel
@onready var passport_back_button: Button = $MenuContainer/PassportView/VBox/BackButton

@onready var preset_button: OptionButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/GraphicsOption
@onready var text_size_button: OptionButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/TextSizeOption
@onready var sound_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/SoundCheck
@onready var subtitles_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/SubtitlesCheck
@onready var colorblind_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/ColorBlindCheck
@onready var high_contrast_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/HighContrastCheck
@onready var reduced_motion_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/ReducedMotionCheck
@onready var haptics_check: CheckButton = $MenuContainer/SettingsView/VBox/Scroll/Grid/HapticsCheck
@onready var sens_slider: HSlider = $MenuContainer/SettingsView/VBox/Scroll/Grid/SensSlider
@onready var joy_slider: HSlider = $MenuContainer/SettingsView/VBox/Scroll/Grid/JoySlider
@onready var reset_save_button: Button = $MenuContainer/SettingsView/VBox/ResetSaveButton
@onready var settings_back_button: Button = $MenuContainer/SettingsView/VBox/BackButton

var _active_world: Node = null

func _ready() -> void:
	GameState.set_portrait_mode()
	_wire_buttons()
	_populate_settings_controls()
	_apply_accessibility_theme()
	_show_only(splash_view)

func _wire_buttons() -> void:
	guest_button.text = Localization.get_text("btn_play_guest", "Play as Guest")
	google_button.text = Localization.get_text("btn_sign_in_google", "Google Sign-In (Setup Required)")
	google_button.disabled = true
	google_notice.text = Localization.get_text("sign_in_notice")

	guest_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_refresh_dashboard()
		_show_only(dashboard_view)
	)

	dash_continue_button.pressed.connect(_launch_bay_01)
	dash_passport_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_refresh_passport()
		_show_only(passport_view)
	)
	dash_settings_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_show_only(settings_view)
	)

	passport_back_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_refresh_dashboard()
		_show_only(dashboard_view)
	)
	settings_back_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		_save_settings_from_controls()
		_refresh_dashboard()
		_show_only(dashboard_view)
	)
	reset_save_button.pressed.connect(func():
		AudioManager.play_sfx("ui_click")
		GameState.reset_save()
		_refresh_dashboard()
	)
	high_contrast_check.toggled.connect(func(enabled: bool):
		GameState.settings["high_contrast"] = enabled
		GameState.save_game()
		_apply_accessibility_theme()
		GameState.emit_signal("settings_updated")
	)

func _show_only(view: Control) -> void:
	splash_view.visible = (view == splash_view)
	dashboard_view.visible = (view == dashboard_view)
	passport_view.visible = (view == passport_view)
	settings_view.visible = (view == settings_view)

func _refresh_dashboard() -> void:
	var m1 := GameState.get_mission_state("m01_robot_route")
	var completed := str(m1.get("status", "")) == "completed"
	dash_continue_button.text = Localization.get_text("btn_replay_mission" if completed else "btn_start_mission")
	dash_status_label.text = "Cadet: %s  |  Mode: %s\nXP: %d  |  Bay 01: %s (%d/3 Stars)" % [
		GameState.player_name,
		"Beginner (Offline Blocks)",
		GameState.xp,
		"Restored" if completed else "Locked",
		int(m1.get("stars", 0))
	]

func _refresh_passport() -> void:
	for child in passport_bars_box.get_children():
		child.queue_free()

	for concept in GameState.CONCEPT_IDS:
		var sk: Dictionary = GameState.skills.get(concept, {"score": 0, "level": "Novice"})
		var row := VBoxContainer.new()
		var lbl := Label.new()
		lbl.text = "%s — %s (%d/100)" % [
			Localization.get_text("concept_" + concept, concept.capitalize()),
			str(sk.get("level", "Novice")),
			int(sk.get("score", 0))
		]
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = int(sk.get("score", 0))
		bar.custom_minimum_size = Vector2(0, 22)
		row.add_child(lbl)
		row.add_child(bar)
		passport_bars_box.add_child(row)

	passport_next_label.text = "%s %s" % [
		Localization.get_text("passport_next_prefix", "Next Step:"),
		GameState.get_next_recommendation()
	]

func _populate_settings_controls() -> void:
	preset_button.clear()
	for p in ["Low", "Medium", "High"]:
		preset_button.add_item(p)
	preset_button.select(["Low", "Medium", "High"].find(str(GameState.settings.get("graphics_preset", "Medium"))))

	text_size_button.clear()
	for t in ["Normal", "Large", "XL"]:
		text_size_button.add_item(t)
	text_size_button.select(["Normal", "Large", "XL"].find(str(GameState.settings.get("text_scale", "Normal"))))

	sound_check.button_pressed = bool(GameState.settings.get("sound_enabled", true))
	subtitles_check.button_pressed = bool(GameState.settings.get("subtitles", true))
	colorblind_check.button_pressed = bool(GameState.settings.get("colorblind_safe", true))
	high_contrast_check.button_pressed = bool(GameState.settings.get("high_contrast", false))
	reduced_motion_check.button_pressed = bool(GameState.settings.get("reduced_motion", false))
	haptics_check.button_pressed = bool(GameState.settings.get("haptics", true))
	sens_slider.value = float(GameState.settings.get("camera_sensitivity", 1.0))
	joy_slider.value = float(GameState.settings.get("joystick_size", 1.0))

func _save_settings_from_controls() -> void:
	GameState.settings["graphics_preset"] = preset_button.get_item_text(preset_button.selected)
	GameState.settings["text_scale"] = text_size_button.get_item_text(text_size_button.selected)
	GameState.settings["sound_enabled"] = sound_check.button_pressed
	GameState.settings["subtitles"] = subtitles_check.button_pressed
	GameState.settings["colorblind_safe"] = colorblind_check.button_pressed
	GameState.settings["high_contrast"] = high_contrast_check.button_pressed
	GameState.settings["reduced_motion"] = reduced_motion_check.button_pressed
	GameState.settings["haptics"] = haptics_check.button_pressed
	GameState.settings["camera_sensitivity"] = sens_slider.value
	GameState.settings["joystick_size"] = joy_slider.value
	GameState.save_game()
	_apply_accessibility_theme()
	GameState.emit_signal("settings_updated")

func _apply_accessibility_theme() -> void:
	theme = GameState.build_ui_theme()
	var bg := $MenuContainer/Background as ColorRect
	if bg != null:
		bg.color = Color(0.0, 0.0, 0.0, 1.0) if bool(GameState.settings.get("high_contrast", false)) else Color(0.05, 0.08, 0.14, 1.0)

func _launch_bay_01() -> void:
	AudioManager.play_sfx("ui_click")
	menu_container.visible = false
	if _active_world != null:
		_active_world.queue_free()
		_active_world = null
	_active_world = ROOM_01_SCENE.instantiate()
	_active_world.return_to_dashboard.connect(_on_return_from_world)
	world_mount.add_child(_active_world)

func _on_return_from_world() -> void:
	if _active_world != null:
		_active_world.queue_free()
		_active_world = null
	GameState.set_portrait_mode()
	menu_container.visible = true
	_refresh_dashboard()
	_show_only(dashboard_view)
