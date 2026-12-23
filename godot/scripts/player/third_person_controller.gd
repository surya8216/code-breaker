extends CharacterBody3D
## Third-person sci-fi horror player controller for CODE BREAKER.
## Features over-the-shoulder SpringArm3D camera rig, mobile virtual joystick + touch orbit,
## procedural character animations (idle breathing, walk, sprint, crouch, turn lean),
## shoulder tactical flashlight, footstep SFX timing, and dual-sensor interaction.

signal interact_target_changed(prompt_text: String, target: Node)
signal flashlight_changed(enabled: bool)
signal movement_stance_changed(sprinting: bool, crouching: bool)

@export var walk_speed: float = 3.8
@export var sprint_speed: float = 6.2
@export var crouch_speed: float = 2.1
@export var acceleration: float = 12.0
@export var rotation_speed: float = 10.0
@export var gravity: float = 18.0
@export var touch_look_sensitivity: float = 0.0048
@export var min_pitch_deg: float = -48.0
@export var max_pitch_deg: float = 55.0

@onready var visual_root: Node3D = $CharacterVisual
@onready var body_pivot: Node3D = $CharacterVisual/BodyPivot
@onready var torso_node: Node3D = $CharacterVisual/BodyPivot/Torso
@onready var head_node: Node3D = $CharacterVisual/BodyPivot/Torso/Head
@onready var left_arm: Node3D = $CharacterVisual/BodyPivot/Torso/LeftArm
@onready var right_arm: Node3D = $CharacterVisual/BodyPivot/Torso/RightArm
@onready var left_leg: Node3D = $CharacterVisual/BodyPivot/LeftLeg
@onready var right_leg: Node3D = $CharacterVisual/BodyPivot/RightLeg
@onready var flashlight: SpotLight3D = $CharacterVisual/BodyPivot/Torso/ShoulderLamp/FlashlightSpot
@onready var lamp_mesh: MeshInstance3D = $CharacterVisual/BodyPivot/Torso/ShoulderLamp/LampLens
@onready var camera_rig: Node3D = $CameraRig
@onready var spring_arm: SpringArm3D = $CameraRig/SpringArm3D
@onready var camera: Camera3D = $CameraRig/SpringArm3D/Camera3D
@onready var interact_ray: RayCast3D = $CameraRig/SpringArm3D/Camera3D/InteractRay
@onready var interact_sensor: Area3D = $InteractSensor

var controls_enabled: bool = true
var cinematic_override: bool = false
var joystick_vector: Vector2 = Vector2.ZERO
var is_sprinting: bool = false
var is_crouching: bool = false
var flashlight_enabled: bool = true

var _yaw_rad: float = 0.0
var _pitch_rad: float = -0.14
var _current_target: Node = null
var _nearby_interactables: Array[Node] = []
var _anim_time: float = 0.0
var _step_accum: float = 0.0
var _interact_anim_timer: float = 0.0
var _base_body_y: float = 0.0
var _default_arm_length: float = 3.25
var _default_rig_y: float = 1.62

func _ready() -> void:
	if spring_arm != null:
		_default_arm_length = spring_arm.spring_length
		spring_arm.add_excluded_object(get_rid())
	if camera_rig != null:
		_default_rig_y = camera_rig.position.y
		_yaw_rad = rotation.y
		camera_rig.rotation = Vector3(_pitch_rad, 0.0, 0.0)
	if body_pivot != null:
		_base_body_y = body_pivot.position.y
	if interact_sensor != null:
		interact_sensor.body_entered.connect(_on_sensor_body_entered)
		interact_sensor.body_exited.connect(_on_sensor_body_exited)
		interact_sensor.area_entered.connect(_on_sensor_area_entered)
		interact_sensor.area_exited.connect(_on_sensor_area_exited)
	_apply_flashlight_state()

func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		joystick_vector = Vector2.ZERO
		velocity.x = 0.0
		velocity.z = 0.0

func set_cinematic_override(active: bool) -> void:
	cinematic_override = active
	if not active and camera != null:
		camera.current = true

func reset_orientation(yaw_rad: float = 0.0, pitch_rad: float = -0.14) -> void:
	rotation = Vector3(0.0, yaw_rad, 0.0)
	_yaw_rad = yaw_rad
	_pitch_rad = clampf(pitch_rad, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	if camera_rig != null:
		camera_rig.rotation = Vector3(_pitch_rad, 0.0, 0.0)
		camera_rig.position.y = _default_rig_y
	if visual_root != null:
		visual_root.rotation = Vector3.ZERO
	joystick_vector = Vector2.ZERO
	velocity = Vector3.ZERO
	is_sprinting = false
	is_crouching = false
	emit_signal("movement_stance_changed", is_sprinting, is_crouching)
	_current_target = null
	emit_signal("interact_target_changed", "", null)

func set_joystick_input(vec: Vector2) -> void:
	joystick_vector = vec

func set_sprinting(active: bool) -> void:
	is_sprinting = active and not is_crouching
	if active and is_crouching:
		is_crouching = false
	emit_signal("movement_stance_changed", is_sprinting, is_crouching)

func toggle_sprint() -> void:
	set_sprinting(not is_sprinting)

func set_crouching(active: bool) -> void:
	is_crouching = active
	if active:
		is_sprinting = false
	emit_signal("movement_stance_changed", is_sprinting, is_crouching)

func toggle_crouch() -> void:
	set_crouching(not is_crouching)

func toggle_flashlight() -> void:
	set_flashlight_enabled(not flashlight_enabled)

func set_flashlight_enabled(enabled: bool) -> void:
	flashlight_enabled = enabled
	AudioManager.play_sfx("flashlight_click")
	_apply_flashlight_state()
	emit_signal("flashlight_changed", flashlight_enabled)

func _apply_flashlight_state() -> void:
	if flashlight != null:
		flashlight.visible = flashlight_enabled
	if lamp_mesh != null and lamp_mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := lamp_mesh.get_surface_override_material(0) as StandardMaterial3D
		var col := Color(0.88, 0.96, 1.0) if flashlight_enabled else Color(0.18, 0.22, 0.26)
		mat.albedo_color = col
		mat.emission = col
		mat.emission_energy_multiplier = 2.6 if flashlight_enabled else 0.0

func apply_look_delta(delta_px: Vector2) -> void:
	if not controls_enabled or cinematic_override:
		return
	var sens_mult := float(GameState.settings.get("camera_sensitivity", 1.0))
	var sens := touch_look_sensitivity * sens_mult
	_yaw_rad -= delta_px.x * sens
	rotation.y = _yaw_rad
	_pitch_rad = clampf(
		_pitch_rad - delta_px.y * sens,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	if camera_rig != null:
		camera_rig.rotation.x = _pitch_rad

func trigger_interact() -> void:
	if not controls_enabled or cinematic_override:
		return
	if _current_target != null and _current_target.has_method("interact"):
		_interact_anim_timer = 0.45
		GameState.trigger_haptic(22)
		_current_target.interact()

func _physics_process(delta: float) -> void:
	if not controls_enabled or cinematic_override:
		_animate_character(delta, 0.0)
		return

	if Input.is_action_just_pressed("flashlight"):
		toggle_flashlight()
	if Input.is_action_just_pressed("crouch"):
		toggle_crouch()
	if Input.is_action_just_pressed("sprint"):
		set_sprinting(true)
	elif Input.is_action_just_released("sprint") and Input.is_key_pressed(KEY_SHIFT) == false:
		set_sprinting(false)

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_dir := joystick_vector
	var using_joystick := input_dir.length() >= 0.06
	if not using_joystick:
		input_dir = Input.get_vector("move_left", "move_right", "move_backward", "move_forward")

	var forward_amount := -input_dir.y if using_joystick else input_dir.y
	var move_local := Vector3(input_dir.x, 0.0, -forward_amount)
	if move_local.length() > 1.0:
		move_local = move_local.normalized()

	var target_speed := walk_speed
	if is_crouching:
		target_speed = crouch_speed
	elif is_sprinting and move_local.length() > 0.15:
		target_speed = sprint_speed

	var wish_dir := (transform.basis * move_local)
	var target_vel_x := wish_dir.x * target_speed
	var target_vel_z := wish_dir.z * target_speed
	velocity.x = lerpf(velocity.x, target_vel_x, clampf(acceleration * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel_z, clampf(acceleration * delta, 0.0, 1.0))

	move_and_slide()

	# Smoothly rotate visible character mesh toward movement heading relative to camera rig
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if visual_root != null and move_local.length() > 0.08:
		var target_local_yaw := atan2(-move_local.x, -move_local.z)
		var delta_yaw := wrapf(target_local_yaw - visual_root.rotation.y, -PI, PI)
		visual_root.rotation.y += delta_yaw * clampf(rotation_speed * delta, 0.0, 1.0)
	elif visual_root != null and absf(visual_root.rotation.y) > 0.01:
		# Gently realign character toward camera forward when idle
		visual_root.rotation.y = lerpf(visual_root.rotation.y, 0.0, clampf(1.8 * delta, 0.0, 1.0))

	# Smooth camera height & arm zoom for crouch/sprint tension
	if camera_rig != null:
		var desired_rig_y := _default_rig_y - (0.42 if is_crouching else 0.0)
		camera_rig.position.y = lerpf(camera_rig.position.y, desired_rig_y, clampf(8.0 * delta, 0.0, 1.0))
	if spring_arm != null:
		var desired_len := _default_arm_length + (0.28 if (is_sprinting and horiz_speed > 3.5) else (-0.22 if is_crouching else 0.0))
		spring_arm.spring_length = lerpf(spring_arm.spring_length, desired_len, clampf(6.0 * delta, 0.0, 1.0))

	_animate_character(delta, horiz_speed)
	_update_interact_target()

	if Input.is_action_just_pressed("interact"):
		trigger_interact()

func _animate_character(delta: float, horiz_speed: float) -> void:
	var reduced := bool(GameState.settings.get("reduced_motion", false))
	var moving := horiz_speed > 0.22
	var cycle_rate := 10.2 if (is_sprinting and moving) else (6.6 if moving else 1.8)
	_anim_time += delta * cycle_rate

	var amp := 0.0
	if moving:
		amp = 0.72 if is_sprinting else (0.34 if is_crouching else 0.50)
	if reduced:
		amp *= 0.45

	var swing := sin(_anim_time) * amp
	if left_leg != null:
		left_leg.rotation.x = swing
	if right_leg != null:
		right_leg.rotation.x = -swing

	if _interact_anim_timer > 0.0:
		_interact_anim_timer -= delta
		if right_arm != null:
			right_arm.rotation.x = lerpf(right_arm.rotation.x, -1.1, clampf(14.0 * delta, 0.0, 1.0))
	else:
		if right_arm != null:
			right_arm.rotation.x = swing * 0.75

	if left_arm != null:
		left_arm.rotation.x = -swing * 0.75

	if body_pivot != null:
		var crouch_drop := -0.34 if is_crouching else 0.0
		var bob := (absf(sin(_anim_time)) * 0.065 if moving else sin(_anim_time) * 0.015) * (0.3 if reduced else 1.0)
		body_pivot.position.y = lerpf(body_pivot.position.y, _base_body_y + crouch_drop + bob, clampf(12.0 * delta, 0.0, 1.0))

	if torso_node != null:
		var forward_lean := 0.22 if (is_crouching or (is_sprinting and moving)) else (0.06 if moving else 0.0)
		torso_node.rotation.x = lerpf(torso_node.rotation.x, -forward_lean, clampf(10.0 * delta, 0.0, 1.0))
		torso_node.rotation.z = sin(_anim_time) * 0.035 * (1.0 if moving else 0.0) * (0.3 if reduced else 1.0)

	if head_node != null:
		var look_follow := clampf(_pitch_rad * 0.42, -0.32, 0.32)
		head_node.rotation.x = lerpf(head_node.rotation.x, look_follow, clampf(8.0 * delta, 0.0, 1.0))

	# Footstep cadence tied to real horizontal movement speed
	if moving and is_on_floor():
		var stride_interval := 0.31 if is_sprinting else (0.58 if is_crouching else 0.44)
		_step_accum += delta
		if _step_accum >= stride_interval:
			_step_accum = 0.0
			var vol := -14.0 if is_crouching else (-4.0 if is_sprinting else -8.5)
			AudioManager.play_footstep(vol)
	else:
		_step_accum = 0.18

func _extract_interactable(node: Node) -> Node:
	if node == null or node == self:
		return null
	if node.has_method("get_interact_prompt"):
		return node
	if node.get_parent() != null and node.get_parent().has_method("get_interact_prompt"):
		return node.get_parent()
	return null

func _on_sensor_body_entered(body: Node3D) -> void:
	var target := _extract_interactable(body)
	if target != null and not _nearby_interactables.has(target):
		_nearby_interactables.append(target)

func _on_sensor_body_exited(body: Node3D) -> void:
	var target := _extract_interactable(body)
	if target != null:
		_nearby_interactables.erase(target)

func _on_sensor_area_entered(area: Area3D) -> void:
	var target := _extract_interactable(area)
	if target != null and not _nearby_interactables.has(target):
		_nearby_interactables.append(target)

func _on_sensor_area_exited(area: Area3D) -> void:
	var target := _extract_interactable(area)
	if target != null:
		_nearby_interactables.erase(target)

func _update_interact_target() -> void:
	var hit_target: Node = null
	if interact_ray != null and interact_ray.is_colliding():
		hit_target = _extract_interactable(interact_ray.get_collider() as Node)

	# Fallback to nearest proximity interactable for effortless Android third-person UX
	if hit_target == null and not _nearby_interactables.is_empty():
		var best_dist := 999.0
		for cand in _nearby_interactables:
			if not is_instance_valid(cand) or not (cand is Node3D):
				continue
			var d := global_position.distance_to((cand as Node3D).global_position)
			if d < best_dist:
				best_dist = d
				hit_target = cand

	if hit_target != _current_target:
		_current_target = hit_target
		var prompt := ""
		if _current_target != null:
			prompt = str(_current_target.get_interact_prompt())
		emit_signal("interact_target_changed", prompt, _current_target)
