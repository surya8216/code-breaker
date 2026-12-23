extends Node3D
## Articulated sci-fi Bot-01 service unit on the Bay 01 puzzle grid.
## Uses +Z front orientation (east = +PI/2, west = -PI/2), shortest-angle wrapf turns,
## built-in headlamp spotlight, idle sensor head sweep, and spatial servo audio.

signal step_started(step_index: int)
signal execution_animation_finished(passed: bool)

@export var tile_size: float = 2.0
@export var grid_origin: Vector3 = Vector3(-4.0, 0.0, -2.0)

@onready var body_root: Node3D = $BodyRoot
@onready var head_unit: Node3D = $BodyRoot/HeadMesh
@onready var status_lamp: MeshInstance3D = $BodyRoot/StatusLamp
@onready var head_lamp: SpotLight3D = $BodyRoot/HeadLamp

const DIR_YAW := {
	"north": PI,
	"east": PI * 0.5,
	"south": 0.0,
	"west": -PI * 0.5
}

var _idle_time: float = 0.0
var _is_animating: bool = false
var _is_restored: bool = false

func _process(delta: float) -> void:
	if _is_animating or head_unit == null:
		return
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	if reduced:
		return
	_idle_time += delta
	# Subtle eerie head scan while waiting for instructions
	var scan_amp := 0.08 if _is_restored else 0.22
	head_unit.rotation.y = sin(_idle_time * 1.15) * scan_amp

func get_interact_prompt() -> String:
	return Localization.get_text("hud_interact_robot", "Inspect Bot-01")

func interact() -> void:
	AudioManager.play_spatial_sfx("robot_servo_whir", global_position, 12.0, -5.0)
	if body_root != null:
		var tw := create_tween()
		tw.tween_property(body_root, "position:y", 0.08, 0.14)
		tw.tween_property(body_root, "position:y", 0.0, 0.18)

func grid_to_world(pos: Vector2i) -> Vector3:
	return grid_origin + Vector3(float(pos.x) * tile_size, 0.0, float(pos.y) * tile_size)

func reset_to_grid(pos: Vector2i, facing: String) -> void:
	_is_animating = false
	_is_restored = false
	global_position = grid_to_world(pos)
	if body_root != null:
		body_root.rotation.y = float(DIR_YAW.get(facing, PI * 0.5))
		body_root.position.y = 0.0
	if head_unit != null:
		head_unit.rotation.y = 0.0
	_set_lamp_color(Color(0.22, 0.78, 1.0))

func play_execution_trace(steps: Array, passed: bool) -> void:
	_is_animating = true
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var step_duration := 0.16 if reduced else 0.38
	if head_unit != null:
		head_unit.rotation.y = 0.0

	for step_item in steps:
		var step: Dictionary = step_item
		var idx := int(step.get("step_index", 0))
		emit_signal("step_started", idx)

		var target_pos: Vector2i = step.get("pos", Vector2i.ZERO)
		var facing: String = str(step.get("dir", "east"))
		var ev: String = str(step.get("event", "ok"))

		if ev == "moved":
			AudioManager.play_spatial_sfx("robot_step", global_position, 16.0, -4.0)
			var tween := create_tween()
			tween.tween_property(self, "global_position", grid_to_world(target_pos), step_duration).set_trans(Tween.TRANS_SINE)
			await tween.finished
		elif ev == "turned":
			AudioManager.play_spatial_sfx("robot_servo_whir", global_position, 14.0, -6.0)
			if body_root != null:
				var target_yaw := float(DIR_YAW.get(facing, PI * 0.5))
				var shortest_delta := wrapf(target_yaw - body_root.rotation.y, -PI, PI)
				var tween := create_tween()
				tween.tween_property(body_root, "rotation:y", body_root.rotation.y + shortest_delta, step_duration * 0.85)
				await tween.finished
				body_root.rotation.y = wrapf(body_root.rotation.y, -PI, PI)
		elif ev == "switch_activated":
			_set_lamp_color(Color(0.14, 0.92, 0.48))
			AudioManager.play_spatial_sfx("robot_servo_whir", global_position, 16.0, -3.5)
			if body_root != null:
				var tween := create_tween()
				tween.tween_property(body_root, "position:y", -0.14, 0.14)
				tween.tween_property(body_root, "position:y", 0.0, 0.16)
				await tween.finished
		elif ev == "wall_hit" or ev == "obstacle_hit" or ev == "switch_missed":
			_set_lamp_color(Color(0.96, 0.28, 0.18))
			AudioManager.play_spatial_sfx("error_buzz", global_position, 16.0, -3.0)
			await get_tree().create_timer(0.24).timeout
		else:
			await get_tree().create_timer(0.12).timeout

	_is_animating = false
	_is_restored = passed
	if passed:
		_set_lamp_color(Color(0.14, 0.92, 0.48))
	else:
		_set_lamp_color(Color(0.96, 0.42, 0.18))

	emit_signal("execution_animation_finished", passed)

func _set_lamp_color(col: Color) -> void:
	if status_lamp != null and status_lamp.get_surface_override_material(0) is StandardMaterial3D:
		var mat := status_lamp.get_surface_override_material(0) as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col
	if head_lamp != null:
		head_lamp.light_color = col
