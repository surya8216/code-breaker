extends Node3D
## Heavy dual-panel Blast Door 01 airlock controller with spatial hydraulic SFX and beacon state.

signal bay_exited()

@onready var door_panel: MeshInstance3D = $DoorPanel
@onready var door_panel_right: MeshInstance3D = $DoorPanelRight
@onready var door_body: StaticBody3D = $DoorPanel/DoorStaticBody
@onready var door_collider: CollisionShape3D = $DoorPanel/DoorStaticBody/CollisionShape3D
@onready var door_body_right: StaticBody3D = $DoorPanelRight/DoorStaticBodyRight
@onready var door_collider_right: CollisionShape3D = $DoorPanelRight/DoorStaticBodyRight/CollisionShape3D
@onready var beacon_mesh: MeshInstance3D = $BeaconMesh
@onready var exit_zone: Area3D = $ExitZone

var is_open: bool = false
var _closed_z_left: float = -0.82
var _closed_z_right: float = 0.82

func _ready() -> void:
	if door_panel != null:
		_closed_z_left = door_panel.position.z
	if door_panel_right != null:
		_closed_z_right = door_panel_right.position.z
	if exit_zone != null:
		exit_zone.body_entered.connect(_on_exit_zone_body_entered)

func get_interact_prompt() -> String:
	if is_open:
		return Localization.get_text("hud_interact_door_open", "Exit Bay 01")
	return Localization.get_text("hud_interact_door_locked", "Door Locked")

func interact() -> void:
	if is_open:
		emit_signal("bay_exited")
	else:
		AudioManager.play_spatial_sfx("door_alarm_pulse", global_position, 18.0, -5.0)

func set_open_state(open_now: bool, instant: bool = false) -> void:
	is_open = open_now
	if door_collider != null:
		door_collider.set_deferred("disabled", open_now)
	if door_collider_right != null:
		door_collider_right.set_deferred("disabled", open_now)

	if beacon_mesh != null and beacon_mesh.material_override is ShaderMaterial:
		var mat := beacon_mesh.material_override as ShaderMaterial
		mat.set_shader_parameter(
			"base_color",
			Color(0.14, 0.92, 0.48, 1.0) if open_now else Color(0.96, 0.28, 0.16, 1.0)
		)
		mat.set_shader_parameter("corruption_amount", 0.0 if open_now else 0.45)

	if door_panel == null:
		return

	var target_left := (_closed_z_left - 1.65) if open_now else _closed_z_left
	var target_right := (_closed_z_right + 1.65) if open_now else _closed_z_right
	if instant or bool(GameState.settings.get("reduced_motion", false)):
		door_panel.position.z = target_left
		if door_panel_right != null:
			door_panel_right.position.z = target_right
	else:
		if open_now:
			AudioManager.play_spatial_sfx("door_open", global_position, 22.0, -1.0)
		var tween := create_tween()
		tween.tween_property(door_panel, "position:z", target_left, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if door_panel_right != null:
			tween.parallel().tween_property(door_panel_right, "position:z", target_right, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_exit_zone_body_entered(body: Node3D) -> void:
	if is_open and body.is_in_group("player"):
		emit_signal("bay_exited")
