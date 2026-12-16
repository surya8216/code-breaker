extends CharacterBody3D
## Mobile-first First-Person Player Controller with virtual joystick, touch drag look, and desktop WASD fallback.

signal interact_target_changed(prompt_text: String, target: Node)

@export var move_speed: float = 4.6
@export var gravity: float = 18.0
@export var touch_look_sensitivity: float = 0.0045
@export var max_pitch_deg: float = 70.0

@onready var camera_pivot: Node3D = $CameraPivot
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var interact_ray: RayCast3D = $CameraPivot/Camera3D/InteractRay

var controls_enabled: bool = true
var joystick_vector: Vector2 = Vector2.ZERO
var _pitch_rad: float = 0.0
var _current_target: Node = null

func _ready() -> void:
	_pitch_rad = camera_pivot.rotation.x

func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	if not enabled:
		joystick_vector = Vector2.ZERO
		velocity = Vector3.ZERO

func reset_orientation(yaw_rad: float = 0.0, pitch_rad: float = 0.0) -> void:
	rotation = Vector3(0.0, yaw_rad, 0.0)
	_pitch_rad = clampf(pitch_rad, deg_to_rad(-max_pitch_deg), deg_to_rad(max_pitch_deg))
	if camera_pivot != null:
		camera_pivot.rotation = Vector3(_pitch_rad, 0.0, 0.0)
	joystick_vector = Vector2.ZERO
	velocity = Vector3.ZERO
	_current_target = null
	emit_signal("interact_target_changed", "", null)

func set_joystick_input(vec: Vector2) -> void:
	joystick_vector = vec

func apply_look_delta(delta_px: Vector2) -> void:
	if not controls_enabled:
		return
	var sens_mult := float(GameState.settings.get("camera_sensitivity", 1.0))
	var sens := touch_look_sensitivity * sens_mult
	rotate_y(-delta_px.x * sens)
	_pitch_rad = clampf(
		_pitch_rad - delta_px.y * sens,
		deg_to_rad(-max_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	camera_pivot.rotation.x = _pitch_rad

func trigger_interact() -> void:
	if not controls_enabled:
		return
	if _current_target != null and _current_target.has_method("interact"):
		GameState.trigger_haptic(20)
		_current_target.interact()

func _physics_process(delta: float) -> void:
	if not controls_enabled:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_dir := joystick_vector
	if input_dir.length() < 0.05:
		input_dir = Input.get_vector("move_left", "move_right", "move_backward", "move_forward")

	# joystick_vector uses screen Y (up is negative), keyboard get_vector uses y+ for forward above
	var forward_amount := input_dir.y
	if joystick_vector.length() >= 0.05:
		forward_amount = -joystick_vector.y

	var wish_dir := (transform.basis * Vector3(input_dir.x, 0.0, -forward_amount)).normalized()
	velocity.x = wish_dir.x * move_speed
	velocity.z = wish_dir.z * move_speed

	move_and_slide()
	_update_interact_ray()

	if Input.is_action_just_pressed("interact"):
		trigger_interact()

func _update_interact_ray() -> void:
	var hit_target: Node = null
	if interact_ray != null and interact_ray.is_colliding():
		var collider := interact_ray.get_collider()
		if collider != null:
			if collider.has_method("get_interact_prompt"):
				hit_target = collider
			elif collider.get_parent() != null and collider.get_parent().has_method("get_interact_prompt"):
				hit_target = collider.get_parent()

	if hit_target != _current_target:
		_current_target = hit_target
		var prompt := ""
		if _current_target != null:
			prompt = str(_current_target.get_interact_prompt())
		emit_signal("interact_target_changed", prompt, _current_target)
