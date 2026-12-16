extends StaticBody3D
## Interactive terminal station in Bay 01 that opens Mission 1.

signal terminal_activated()

@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var status_light: OmniLight3D = $StatusLight

var is_restored: bool = false

func get_interact_prompt() -> String:
	return Localization.get_text("hud_interact_terminal", "Use Terminal")

func interact() -> void:
	AudioManager.play_sfx("terminal_open")
	emit_signal("terminal_activated")

func set_restored_visual(restored: bool) -> void:
	is_restored = restored
	if screen_mesh != null and screen_mesh.material_override is ShaderMaterial:
		var mat := screen_mesh.material_override as ShaderMaterial
		if restored:
			mat.set_shader_parameter("base_color", Color(0.13, 0.86, 0.45, 1.0))
		else:
			mat.set_shader_parameter("base_color", Color(0.22, 0.74, 0.97, 1.0))
	if status_light != null:
		status_light.light_color = Color(0.2, 0.95, 0.5) if restored else Color(0.25, 0.78, 1.0)
