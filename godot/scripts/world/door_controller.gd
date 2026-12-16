extends Node3D
## Blast Door 01 controller: locks corridor until Mission 1 succeeds, then visibly slides open.

signal bay_exited()

@onready var door_panel: MeshInstance3D = $DoorPanel
@onready var door_body: StaticBody3D = $DoorPanel/DoorStaticBody
@onready var door_collider: CollisionShape3D = $DoorPanel/DoorStaticBody/CollisionShape3D
@onready var beacon_mesh: MeshInstance3D = $BeaconMesh
@onready var exit_zone: Area3D = $ExitZone

var is_open: bool = false
var _closed_y: float = 1.6

func _ready() -> void:
	if door_panel != null:
		_closed_y = door_panel.position.y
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
		AudioManager.play_sfx("error_buzz")

func set_open_state(open_now: bool, instant: bool = false) -> void:
	is_open = open_now
	if door_collider != null:
		door_collider.set_deferred("disabled", open_now)

	if beacon_mesh != null and beacon_mesh.material_override is ShaderMaterial:
		var mat := beacon_mesh.material_override as ShaderMaterial
		mat.set_shader_parameter(
			"base_color",
			Color(0.13, 0.88, 0.45, 1.0) if open_now else Color(0.95, 0.42, 0.18, 1.0)
		)

	if door_panel == null:
		return

	var target_y := _closed_y + 2.8 if open_now else _closed_y
	if instant or bool(GameState.settings.get("reduced_motion", false)):
		door_panel.position.y = target_y
	else:
		if open_now:
			AudioManager.play_sfx("door_open")
		var tween := create_tween()
		tween.tween_property(door_panel, "position:y", target_y, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func _on_exit_zone_body_entered(body: Node3D) -> void:
	if is_open and body.is_in_group("player"):
		emit_signal("bay_exited")
