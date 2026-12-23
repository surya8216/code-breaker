extends "res://addons/gut/test.gd"
## Automated GDScript unit tests for Milestone 1 BlockRunner & Progress Passport scoring.
## Run with GUT inside Godot 4 Editor or headless CI: godot4 --headless -s addons/gut/gut_cmdln.gd

func test_mission_01_loads_valid_json() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	assert_false(mission.is_empty(), "Mission 1 JSON should load cleanly")
	assert_eq(str(mission.get("id", "")), "m01_robot_route")
	assert_eq(str(mission.get("concept", "")), "sequence")

func test_valid_sequence_passes() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	var seq := ["move_forward", "move_forward", "move_forward", "press_switch"]
	var res := BlockRunner.execute_sequence(seq, mission)
	assert_true(bool(res.get("passed", false)), "3 forward + press_switch should solve Mission 1")
	assert_true(bool(res.get("switch_pressed", false)))
	assert_eq(res.get("final_pos"), Vector2i(3, 1))

func test_empty_sequence_fails_gracefully() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	var res := BlockRunner.execute_sequence([], mission)
	assert_false(bool(res.get("passed", true)))
	assert_eq(str(res.get("reason_code", "")), "empty_sequence")

func test_forgot_press_switch_explains_plainly() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	var seq := ["move_forward", "move_forward", "move_forward"]
	var res := BlockRunner.execute_sequence(seq, mission)
	assert_false(bool(res.get("passed", true)))
	assert_eq(str(res.get("reason_code", "")), "forgot_press")

func test_wall_collision_stops_safely() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	var seq := ["move_forward", "move_forward", "move_forward", "move_forward", "move_forward", "press_switch"]
	var res := BlockRunner.execute_sequence(seq, mission)
	assert_false(bool(res.get("passed", true)))
	assert_eq(str(res.get("reason_code", "")), "out_of_bounds")

func test_obstacle_crate_blocks_robot() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	# Crate at (1, 0): move_forward -> (1, 1), turn_left -> north, move_forward -> (1, 0) crate
	var seq := ["move_forward", "turn_left", "move_forward"]
	var res := BlockRunner.execute_sequence(seq, mission)
	assert_false(bool(res.get("passed", true)))
	assert_eq(str(res.get("reason_code", "")), "blocked_tile")

func test_step_limit_prevents_hang() -> void:
	var mission := MissionLoader.load_mission("m01_robot_route")
	var huge: Array = []
	for i in range(40):
		huge.append("move_forward")
	var res := BlockRunner.execute_sequence(huge, mission)
	assert_false(bool(res.get("passed", true)))
	assert_eq(str(res.get("reason_code", "")), "step_limit_exceeded")

func test_mastery_level_rules() -> void:
	assert_eq(GameState.compute_mastery_level(15, 1), "Novice")
	assert_eq(GameState.compute_mastery_level(35, 1), "Learning")
	assert_eq(GameState.compute_mastery_level(70, 1), "Skilled")
	# Mastered requires >= 85 AND >= 3 different tasks!
	assert_eq(GameState.compute_mastery_level(92, 1), "Skilled")
	assert_eq(GameState.compute_mastery_level(90, 3), "Mastered")

func test_progress_passport_scoring_precedence() -> void:
	# First-try solve with 0 fails and 0 hints -> +15, 3 stars
	assert_eq(GameState.calculate_concept_delta(true, 0, 0, false), 15)
	assert_eq(GameState.calculate_stars(0, 0), 3)

	# 1 fail (no hints) -> +8, 2 stars
	assert_eq(GameState.calculate_concept_delta(true, 1, 0, false), 8)
	assert_eq(GameState.calculate_stars(1, 0), 2)

	# 0 fails + hint -> +8, 2 stars
	assert_eq(GameState.calculate_concept_delta(true, 0, 1, false), 8)
	assert_eq(GameState.calculate_stars(0, 1), 2)

	# 2+ fails must take precedence over hint -> +5, 1 star
	assert_eq(GameState.calculate_concept_delta(true, 2, 0, false), 5)
	assert_eq(GameState.calculate_concept_delta(true, 2, 1, false), 5)
	assert_eq(GameState.calculate_stars(2, 1), 1)

	# First-time failure applies -2; replay after completion changes score by 0
	assert_eq(GameState.calculate_concept_delta(false, 0, 0, false), -2)
	assert_eq(GameState.calculate_concept_delta(true, 0, 0, true), 0)
	assert_eq(GameState.calculate_concept_delta(false, 0, 0, true), 0)

func test_robot_unit_facing_directions() -> void:
	const RobotScript := preload("res://scripts/world/robot_unit.gd")
	assert_almost_eq(float(RobotScript.DIR_YAW["east"]), PI * 0.5, 0.001)
	assert_almost_eq(float(RobotScript.DIR_YAW["west"]), -PI * 0.5, 0.001)
	assert_almost_eq(float(RobotScript.DIR_YAW["north"]), PI, 0.001)
	assert_almost_eq(float(RobotScript.DIR_YAW["south"]), 0.0, 0.001)

func test_primary_scenes_load_cleanly() -> void:
	for scene_path in [
		"res://scenes/main/AppRoot.tscn",
		"res://scenes/world/FacilityRoom01.tscn",
		"res://scenes/player/Player.tscn",
		"res://scenes/ui/MissionTerminalUI.tscn"
	]:
		var packed := ResourceLoader.load(scene_path)
		assert_not_null(packed, "Expected scene to load cleanly: " + scene_path)
		assert_true(packed is PackedScene, "Expected PackedScene for: " + scene_path)

func test_third_person_and_horror_assets_present() -> void:
	for path in [
		"res://scripts/player/third_person_controller.gd",
		"res://scripts/world/horror_director.gd",
		"res://scripts/world/inspectable_prop.gd",
		"res://shaders/horror_vignette.gdshader",
		"res://assets/textures/floor_albedo.png",
		"res://assets/textures/wall_albedo.png",
		"res://audio/ambient_facility_hum.wav",
		"res://audio/horror_music_tension.wav",
		"res://audio/footstep_metal_1.wav",
		"res://audio/horror_stinger.wav"
	]:
		assert_true(ResourceLoader.exists(path), "Missing third-person/horror resource: " + path)


