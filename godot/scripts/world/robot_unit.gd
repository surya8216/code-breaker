extends Node3D
## Low-poly Bot-01 actor that animates tile-by-tile on the Bay 01 puzzle grid.

signal step_started(step_index: int)
signal execution_animation_finished(passed: bool)

@export var tile_size: float = 2.0
@export var grid_origin: Vector3 = Vector3(-4.0, 0.0, -2.0)

@onready var body_root: Node3D = $BodyRoot
@onready var status_lamp: MeshInstance3D = $BodyRoot/StatusLamp

const DIR_YAW := {
	"north": PI,
	"east": PI * 0.5,
	"south": 0.0,
	"west": -PI * 0.5
}

func get_interact_prompt() -> String:
	return Localization.get_text("hud_interact_robot", "Inspect Bot-01")

func interact() -> void:
	AudioManager.play_sfx("ui_click")

func grid_to_world(pos: Vector2i) -> Vector3:
	return grid_origin + Vector3(float(pos.x) * tile_size, 0.0, float(pos.y) * tile_size)

func reset_to_grid(pos: Vector2i, facing: String) -> void:
	global_position = grid_to_world(pos)
	if body_root != null:
		body_root.rotation.y = float(DIR_YAW.get(facing, PI * 0.5))
		body_root.position.y = 0.0
	_set_lamp_color(Color(0.22, 0.74, 0.97))

func play_execution_trace(steps: Array, passed: bool) -> void:
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var step_duration := 0.14 if reduced else 0.36

	for step_item in steps:
		var step: Dictionary = step_item
		var idx := int(step.get("step_index", 0))
		emit_signal("step_started", idx)

		var target_pos: Vector2i = step.get("pos", Vector2i.ZERO)
		var facing: String = str(step.get("dir", "east"))
		var ev: String = str(step.get("event", "ok"))

		if ev == "moved":
			AudioManager.play_sfx("robot_step")
			var tween := create_tween()
			tween.tween_property(self, "global_position", grid_to_world(target_pos), step_duration).set_trans(Tween.TRANS_SINE)
			await tween.finished
		elif ev == "turned":
			AudioManager.play_sfx("ui_click")
			if body_root != null:
				var target_yaw := float(DIR_YAW.get(facing, PI * 0.5))
				var shortest_delta := wrapf(target_yaw - body_root.rotation.y, -PI, PI)
				var tween := create_tween()
				tween.tween_property(body_root, "rotation:y", body_root.rotation.y + shortest_delta, step_duration * 0.8)
				await tween.finished
				body_root.rotation.y = wrapf(body_root.rotation.y, -PI, PI)
		elif ev == "switch_activated":
			_set_lamp_color(Color(0.13, 0.88, 0.45))
			if body_root != null:
				var tween := create_tween()
				tween.tween_property(body_root, "position:y", -0.12, 0.12)
				tween.tween_property(body_root, "position:y", 0.0, 0.14)
				await tween.finished
		elif ev == "wall_hit" or ev == "obstacle_hit" or ev == "switch_missed":
			_set_lamp_color(Color(0.95, 0.35, 0.2))
			AudioManager.play_sfx("error_buzz")
			await get_tree().create_timer(0.22).timeout
		else:
			await get_tree().create_timer(0.12).timeout

	if passed:
		_set_lamp_color(Color(0.13, 0.88, 0.45))
	else:
		_set_lamp_color(Color(0.95, 0.45, 0.18))

	emit_signal("execution_animation_finished", passed)

func _set_lamp_color(col: Color) -> void:
	if status_lamp != null and status_lamp.get_surface_override_material(0) is StandardMaterial3D:
		var mat := status_lamp.get_surface_override_material(0) as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col
