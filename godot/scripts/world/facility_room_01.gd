extends Node3D
## Bay 01 (ORBIT-7 Research Facility) third-person sci-fi horror orchestrator.
## Connects third-person Player, TerminalStation, articulated Bot-01, twin Blast Airlock Doors,
## interactive Security Log & Emergency Breaker, HorrorDirector cinematics, AudioManager, and Mission 01 UI.

signal return_to_dashboard()

const MISSION_ID := "m01_robot_route"

@onready var player: CharacterBody3D = $Player
@onready var terminal_station: StaticBody3D = $TerminalStation
@onready var robot_unit: Node3D = $RobotUnit
@onready var door_controller: Node3D = $DoorController
@onready var switch_mesh: MeshInstance3D = $FloorSwitch/SwitchPad
@onready var main_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var horror_director: Node3D = $HorrorDirector
@onready var data_log_terminal: StaticBody3D = $DataLogTerminal
@onready var emergency_breaker: StaticBody3D = $EmergencyBreaker

@onready var hud: Control = $CanvasLayer/HUD
@onready var briefing_overlay: Control = $CanvasLayer/BriefingOverlay
@onready var terminal_ui: Control = $CanvasLayer/MissionTerminalUI
@onready var result_overlay: Control = $CanvasLayer/ResultOverlay
@onready var pause_overlay: Control = $CanvasLayer/PauseOverlay

var mission_data: Dictionary = {}
var _is_running_sequence: bool = false
var _last_blocks: Array = []
var _initial_player_transform: Transform3D

func _ready() -> void:
	GameState.set_landscape_mode()
	_initial_player_transform = player.global_transform
	mission_data = MissionLoader.load_mission(MISSION_ID)
	GameState.begin_mission_run(MISSION_ID)

	_apply_graphics_preset()
	_reset_world_objects()
	AudioManager.start_facility_atmosphere()

	player.interact_target_changed.connect(_on_player_interact_target_changed)
	player.flashlight_changed.connect(_on_flashlight_changed)
	player.movement_stance_changed.connect(_on_movement_stance_changed)

	terminal_station.terminal_activated.connect(_on_terminal_activated)
	door_controller.bay_exited.connect(_on_bay_exited)
	robot_unit.step_started.connect(_on_robot_step_started)
	robot_unit.execution_animation_finished.connect(_on_robot_animation_finished)

	if data_log_terminal != null:
		data_log_terminal.prop_interacted.connect(_on_prop_interacted)
	if emergency_breaker != null:
		emergency_breaker.prop_interacted.connect(_on_prop_interacted)

	if horror_director != null:
		horror_director.cinematic_state_changed.connect(_on_cinematic_state_changed)
		horror_director.fear_pulse_changed.connect(_on_fear_pulse_changed)

	hud.virtual_joystick.joystick_moved.connect(player.set_joystick_input)
	hud.touch_look_pad.look_dragged.connect(player.apply_look_delta)
	hud.interact_pressed.connect(player.trigger_interact)
	hud.pause_pressed.connect(_on_pause_pressed)
	hud.sprint_toggled.connect(player.toggle_sprint)
	hud.crouch_toggled.connect(player.toggle_crouch)
	hud.flashlight_toggled.connect(player.toggle_flashlight)
	hud.skip_cinematic_pressed.connect(_on_skip_cinematic)

	briefing_overlay.briefing_finished.connect(_on_briefing_finished)
	terminal_ui.run_requested.connect(_on_run_requested)
	terminal_ui.hint_requested.connect(_on_hint_requested)
	terminal_ui.closed.connect(_on_terminal_closed)

	result_overlay.retry_pressed.connect(_on_result_retry)
	result_overlay.watch_world_pressed.connect(_on_result_watch_world)

	pause_overlay.resume_pressed.connect(_on_pause_resumed)
	pause_overlay.restart_pressed.connect(_on_pause_restart)
	pause_overlay.dashboard_pressed.connect(_on_pause_dashboard)

	GameState.settings_updated.connect(_apply_graphics_preset)

	# Restore already-completed bay state if player re-enters after saving
	var m_state := GameState.get_mission_state(MISSION_ID)
	if str(m_state.get("status", "")) == "completed":
		_apply_solved_world_state(true)
	else:
		hud.set_objective(Localization.get_text("hud_objective_m1_walk"))
		if horror_director != null:
			horror_director.play_intro_cinematic()

func _exit_tree() -> void:
	AudioManager.stop_facility_atmosphere()

func _apply_graphics_preset() -> void:
	var preset := str(GameState.settings.get("graphics_preset", "Medium"))
	var high_contrast := bool(GameState.settings.get("high_contrast", false))
	if main_light != null:
		main_light.shadow_enabled = (preset == "High")
		main_light.light_energy = 0.95 if high_contrast else 0.28
	if player != null and player.flashlight != null:
		player.flashlight.shadow_enabled = (preset != "Low")
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = not high_contrast
		world_env.environment.ambient_light_energy = 0.95 if high_contrast else 0.42
	if hud != null:
		hud.refresh_accessibility_and_layout()
	var ui_theme := GameState.build_ui_theme()
	for overlay in [hud, briefing_overlay, terminal_ui, result_overlay, pause_overlay]:
		if overlay != null:
			overlay.theme = ui_theme

func _reset_world_objects() -> void:
	var grid: Dictionary = mission_data.get("grid", {})
	var start_arr: Array = grid.get("start", [0, 1])
	var start_pos := Vector2i(int(start_arr[0]), int(start_arr[1]))
	var start_dir := str(grid.get("start_dir", "east"))
	robot_unit.reset_to_grid(start_pos, start_dir)
	door_controller.set_open_state(false, true)
	terminal_station.set_restored_visual(false)
	_set_switch_visual(false)

func _apply_solved_world_state(instant: bool) -> void:
	var grid: Dictionary = mission_data.get("grid", {})
	var sw_arr: Array = grid.get("switch_pos", [3, 1])
	robot_unit.reset_to_grid(Vector2i(int(sw_arr[0]), int(sw_arr[1])), str(grid.get("start_dir", "east")))
	_set_switch_visual(true)
	terminal_station.set_restored_visual(true)
	door_controller.set_open_state(true, instant)
	if horror_director != null:
		horror_director.on_system_restored()
	hud.set_objective(Localization.get_text("hud_objective_m1_done"))

func _set_switch_visual(active: bool) -> void:
	if switch_mesh != null and switch_mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := switch_mesh.get_surface_override_material(0) as StandardMaterial3D
		var col := Color(0.14, 0.92, 0.48) if active else Color(0.95, 0.68, 0.18)
		mat.albedo_color = col
		mat.emission = col

func _on_player_interact_target_changed(prompt_text: String, _target: Node) -> void:
	hud.set_interact_prompt(prompt_text)

func _on_flashlight_changed(enabled: bool) -> void:
	hud.update_flashlight_button(enabled)

func _on_movement_stance_changed(sprinting: bool, crouching: bool) -> void:
	hud.update_stance_buttons(sprinting, crouching)

func _on_cinematic_state_changed(active: bool) -> void:
	player.set_cinematic_override(active)
	hud.set_cinematic_mode(active)

func _on_fear_pulse_changed(intensity: float) -> void:
	hud.set_fear_pulse(intensity)

func _on_skip_cinematic() -> void:
	if horror_director != null:
		horror_director.skip_cinematic()

func _on_prop_interacted(prop_id: String, message: String, active_state: bool) -> void:
	hud.show_log_message(message)
	if prop_id == "emergency_breaker" and horror_director != null:
		horror_director.set_backup_breaker(active_state)

func _on_terminal_activated() -> void:
	player.set_controls_enabled(false)
	hud.visible = false
	hud.set_objective(Localization.get_text("hud_objective_m1_code"))
	briefing_overlay.show_briefing(mission_data)

func _on_briefing_finished() -> void:
	briefing_overlay.visible = false
	terminal_ui.open_terminal(mission_data, _last_blocks)

func _on_terminal_closed() -> void:
	terminal_ui.visible = false
	hud.visible = true
	player.set_controls_enabled(true)

func _on_hint_requested() -> void:
	GameState.record_hint_used(MISSION_ID)

func _on_run_requested(blocks: Array) -> void:
	if _is_running_sequence:
		return
	_is_running_sequence = true
	_last_blocks = blocks.duplicate()

	var grid: Dictionary = mission_data.get("grid", {})
	var start_arr: Array = grid.get("start", [0, 1])
	robot_unit.reset_to_grid(Vector2i(int(start_arr[0]), int(start_arr[1])), str(grid.get("start_dir", "east")))

	var result := BlockRunner.execute_sequence(blocks, mission_data)
	terminal_ui.set_running_state(true)

	await robot_unit.play_execution_trace(result.get("steps", []), bool(result.get("passed", false)))
	terminal_ui.set_running_state(false)
	_is_running_sequence = false

	var passed := bool(result.get("passed", false))
	var reward_xp := int(mission_data.get("reward", {}).get("xp", 50))
	var score_summary := GameState.record_mission_attempt(MISSION_ID, str(mission_data.get("concept", "sequence")), passed, reward_xp)

	if passed:
		AudioManager.play_sfx("success_chime")
		_set_switch_visual(true)
		terminal_station.set_restored_visual(true)
		door_controller.set_open_state(true, false)
		if horror_director != null:
			horror_director.on_system_restored()
		hud.set_objective(Localization.get_text("hud_objective_m1_done"))
	else:
		AudioManager.play_sfx("error_buzz")
		if horror_director != null:
			horror_director.on_failed_attempt(int(score_summary.get("consecutive_fails", 1)))

	terminal_ui.visible = false
	result_overlay.show_result(passed, str(result.get("plain_message", "")), score_summary)

func _on_robot_step_started(step_index: int) -> void:
	terminal_ui.highlight_step(step_index)

func _on_robot_animation_finished(_passed: bool) -> void:
	terminal_ui.highlight_step(-1)

func _on_result_retry() -> void:
	result_overlay.visible = false
	var grid: Dictionary = mission_data.get("grid", {})
	var start_arr: Array = grid.get("start", [0, 1])
	robot_unit.reset_to_grid(Vector2i(int(start_arr[0]), int(start_arr[1])), str(grid.get("start_dir", "east")))
	terminal_ui.open_terminal(mission_data, _last_blocks)

func _on_result_watch_world() -> void:
	result_overlay.visible = false
	hud.visible = true
	player.set_controls_enabled(true)
	if horror_director != null:
		horror_director.play_restore_cinematic()

func _on_bay_exited() -> void:
	AudioManager.play_sfx("ui_click")
	AudioManager.stop_facility_atmosphere()
	emit_signal("return_to_dashboard")

func _on_pause_pressed() -> void:
	player.set_controls_enabled(false)
	pause_overlay.visible = true

func _on_pause_resumed() -> void:
	pause_overlay.visible = false
	player.set_controls_enabled(true)

func _on_pause_restart() -> void:
	pause_overlay.visible = false
	_last_blocks.clear()
	GameState.begin_mission_run(MISSION_ID)
	_reset_world_objects()
	if horror_director != null:
		horror_director.reset_state()
	AudioManager.start_facility_atmosphere()
	player.global_transform = _initial_player_transform
	player.reset_orientation(0.0, 0.0)
	player.set_controls_enabled(true)
	hud.visible = true
	hud.set_objective(Localization.get_text("hud_objective_m1_walk"))

func _on_pause_dashboard() -> void:
	pause_overlay.visible = false
	AudioManager.stop_facility_atmosphere()
	emit_signal("return_to_dashboard")
