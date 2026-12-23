extends Node3D
## Manages Bay 01 psychological horror atmosphere:
## flickering ballast lights, micro-power dips, distant metallic warnings,
## terminal hologram corruption, restoration lighting surge, and skippable cinematics.

signal cinematic_state_changed(active: bool)
signal fear_pulse_changed(intensity: float)

@export var flicker_enabled: bool = true

@onready var cinematic_camera: Camera3D = $CinematicCamera
@onready var flicker_light_a: OmniLight3D = $FlickerLightA
@onready var flicker_light_b: OmniLight3D = $FlickerLightB
@onready var emergency_beacon: OmniLight3D = $EmergencyBeaconLight
@onready var main_bay_light: OmniLight3D = $MainBayLight
@onready var corridor_light: OmniLight3D = $CorridorWindowLight

var _system_restored: bool = false
var _backup_breaker_on: bool = false
var _elapsed: float = 0.0
var _next_event_time: float = 7.5
var _flicker_timer: float = 0.0
var _flicker_buzz_cooldown: float = 0.0
var _cinematic_active: bool = false
var _active_tween: Tween = null
var _rng := RandomNumberGenerator.new()

var _base_flicker_a: float = 1.65
var _base_flicker_b: float = 1.25
var _base_main_bay: float = 0.9
var _base_beacon: float = 1.9

func _ready() -> void:
	_rng.seed = 7041
	if flicker_light_a != null:
		_base_flicker_a = flicker_light_a.light_energy
	if flicker_light_b != null:
		_base_flicker_b = flicker_light_b.light_energy
	if main_bay_light != null:
		_base_main_bay = main_bay_light.light_energy
	if emergency_beacon != null:
		_base_beacon = emergency_beacon.light_energy
	_apply_lockdown_mood()

func _process(delta: float) -> void:
	_elapsed += delta
	_flicker_buzz_cooldown = maxf(0.0, _flicker_buzz_cooldown - delta)

	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var high_contrast := bool(GameState.settings.get("high_contrast", false))

	if _system_restored:
		if emergency_beacon != null:
			emergency_beacon.light_color = Color(0.18, 0.92, 0.54)
			emergency_beacon.light_energy = 1.35
		return

	# Rotating/pulsing emergency warning glow while sealed
	if emergency_beacon != null:
		var pulse_speed := 1.4 if reduced else 3.2
		emergency_beacon.light_energy = _base_beacon * (0.45 + 0.55 * absf(sin(_elapsed * pulse_speed)))

	if not flicker_enabled or reduced or high_contrast:
		return

	# Seeded erratic fluorescent ballast flicker
	_flicker_timer -= delta
	if _flicker_timer <= 0.0:
		_flicker_timer = _rng.randf_range(0.06, 0.24)
		var dip_a := _rng.randf() > 0.72
		if flicker_light_a != null:
			flicker_light_a.light_energy = _base_flicker_a * (_rng.randf_range(0.10, 0.35) if dip_a else _rng.randf_range(0.88, 1.08))
		if flicker_light_b != null:
			var dip_b := _rng.randf() > 0.80
			flicker_light_b.light_energy = _base_flicker_b * (_rng.randf_range(0.15, 0.45) if dip_b else _rng.randf_range(0.85, 1.05))
		if dip_a and _flicker_buzz_cooldown <= 0.0 and flicker_light_a != null:
			_flicker_buzz_cooldown = _rng.randf_range(3.5, 6.5)
			AudioManager.play_spatial_sfx("light_flicker_buzz", flicker_light_a.global_position, 14.0, -9.0)

	# Periodic psychological suspense events (distant hull alarm / micro-blackout)
	if _elapsed >= _next_event_time:
		_next_event_time = _elapsed + _rng.randf_range(12.0, 21.0)
		_trigger_ambient_scare()

func _trigger_ambient_scare() -> void:
	if _system_restored or _cinematic_active:
		return
	var roll := _rng.randf()
	if roll < 0.5:
		var src_pos := corridor_light.global_position if corridor_light != null else global_position + Vector3(0, 3, -7)
		AudioManager.play_spatial_sfx("door_alarm_pulse", src_pos, 24.0, -8.5)
		emit_signal("fear_pulse_changed", 0.55)
	else:
		# Brief micro-power dip
		if main_bay_light != null:
			var orig := main_bay_light.light_energy
			main_bay_light.light_energy = orig * 0.18
			var tw := create_tween()
			tw.tween_property(main_bay_light, "light_energy", orig, 0.65)
		AudioManager.play_spatial_sfx("light_flicker_buzz", global_position + Vector3(-3, 4.2, -1), 18.0, -6.5)
		emit_signal("fear_pulse_changed", 0.40)

	var decay := create_tween()
	decay.tween_interval(1.6)
	decay.tween_callback(func(): emit_signal("fear_pulse_changed", 0.15 if not _system_restored else 0.0))

func _apply_lockdown_mood() -> void:
	var high_contrast := bool(GameState.settings.get("high_contrast", false))
	var boost := 1.65 if high_contrast else 1.0
	if main_bay_light != null:
		main_bay_light.light_color = Color(0.72, 0.80, 0.92) if high_contrast else Color(0.45, 0.58, 0.78)
		main_bay_light.light_energy = (_base_main_bay + (0.65 if _backup_breaker_on else 0.0)) * boost
	if flicker_light_a != null:
		flicker_light_a.light_color = Color(0.86, 0.90, 0.98) if high_contrast else Color(0.95, 0.74, 0.48)
	if emergency_beacon != null:
		emergency_beacon.light_color = Color(0.98, 0.24, 0.16)
	emit_signal("fear_pulse_changed", 0.0 if high_contrast else 0.15)
	AudioManager.set_horror_intensity(0.65)

func reset_state() -> void:
	skip_cinematic()
	_system_restored = false
	_backup_breaker_on = false
	_elapsed = 0.0
	_next_event_time = 7.5
	_apply_lockdown_mood()

func set_backup_breaker(enabled: bool) -> void:
	_backup_breaker_on = enabled
	if _system_restored:
		return
	_apply_lockdown_mood()
	if enabled:
		AudioManager.play_sfx("terminal_open")
	else:
		AudioManager.play_sfx("flashlight_click")

func on_failed_attempt(consecutive_fails: int) -> void:
	if _system_restored:
		return
	emit_signal("fear_pulse_changed", clampf(0.35 + consecutive_fails * 0.18, 0.35, 0.9))
	AudioManager.set_horror_intensity(clampf(0.7 + consecutive_fails * 0.1, 0.7, 1.0))
	if consecutive_fails >= 2:
		AudioManager.play_sfx("horror_stinger")

func on_system_restored() -> void:
	_system_restored = true
	AudioManager.set_horror_intensity(0.1)
	emit_signal("fear_pulse_changed", 0.0)
	if flicker_light_a != null:
		var t1 := create_tween()
		t1.tween_property(flicker_light_a, "light_color", Color(0.76, 0.92, 1.0), 0.9)
		t1.parallel().tween_property(flicker_light_a, "light_energy", 2.6, 0.9)
	if flicker_light_b != null:
		var t2 := create_tween()
		t2.tween_property(flicker_light_b, "light_color", Color(0.76, 0.92, 1.0), 0.9)
		t2.parallel().tween_property(flicker_light_b, "light_energy", 2.3, 0.9)
	if main_bay_light != null:
		var t3 := create_tween()
		t3.tween_property(main_bay_light, "light_color", Color(0.84, 0.93, 1.0), 1.0)
		t3.parallel().tween_property(main_bay_light, "light_energy", 2.4, 1.0)
	if corridor_light != null:
		var t4 := create_tween()
		t4.tween_property(corridor_light, "light_color", Color(0.24, 0.92, 0.62), 1.0)
		t4.parallel().tween_property(corridor_light, "light_energy", 2.2, 1.0)
	if emergency_beacon != null:
		emergency_beacon.light_color = Color(0.18, 0.92, 0.54)
		emergency_beacon.light_energy = 1.35

func play_intro_cinematic() -> void:
	if cinematic_camera == null:
		return
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var duration := 0.9 if reduced else 2.8
	_start_cinematic(
		Vector3(7.2, 3.3, -4.6),
		Vector3(-2.0, 1.1, 0.0),
		Vector3(-2.5, 2.5, 4.9),
		Vector3(-4.2, 1.3, 1.8),
		duration
	)
	if not reduced:
		AudioManager.play_sfx("horror_stinger")

func play_restore_cinematic() -> void:
	if cinematic_camera == null:
		return
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var duration := 0.8 if reduced else 2.4
	_start_cinematic(
		Vector3(0.5, 2.9, 5.2),
		Vector3(2.8, 1.1, 0.0),
		Vector3(2.2, 2.5, 3.4),
		Vector3(8.5, 1.8, 0.0),
		duration
	)

func _start_cinematic(start_pos: Vector3, start_look: Vector3, end_pos: Vector3, end_look: Vector3, duration: float) -> void:
	skip_cinematic()
	_cinematic_active = true
	cinematic_camera.global_position = start_pos
	cinematic_camera.look_at(start_look, Vector3.UP)
	cinematic_camera.current = true
	emit_signal("cinematic_state_changed", true)

	_active_tween = create_tween()
	_active_tween.tween_method(
		func(t: float):
			if cinematic_camera == null:
				return
			var eased := smoothstep(0.0, 1.0, t)
			cinematic_camera.global_position = start_pos.lerp(end_pos, eased)
			cinematic_camera.look_at(start_look.lerp(end_look, eased), Vector3.UP),
		0.0,
		1.0,
		duration
	)
	_active_tween.finished.connect(func():
		if _cinematic_active:
			_cinematic_active = false
			emit_signal("cinematic_state_changed", false)
	)

func skip_cinematic() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
		_active_tween = null
	if _cinematic_active:
		_cinematic_active = false
		emit_signal("cinematic_state_changed", false)
