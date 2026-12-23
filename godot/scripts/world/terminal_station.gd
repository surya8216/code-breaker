extends StaticBody3D
## Interactive terminal station in Bay 01 with hologram corruption glitch and restoration feedback.

signal terminal_activated()

@onready var screen_mesh: MeshInstance3D = $ScreenMesh
@onready var status_light: OmniLight3D = $StatusLight

var is_restored: bool = false

func _ready() -> void:
	set_restored_visual(false)

func get_interact_prompt() -> String:
	return Localization.get_text("hud_interact_terminal", "Use Terminal")

func interact() -> void:
	AudioManager.play_spatial_sfx("terminal_open", global_position, 14.0, -3.5)
	emit_signal("terminal_activated")

func set_restored_visual(restored: bool) -> void:
	is_restored = restored
	if screen_mesh != null and screen_mesh.material_override is ShaderMaterial:
		var mat := screen_mesh.material_override as ShaderMaterial
		if restored:
			mat.set_shader_parameter("base_color", Color(0.14, 0.90, 0.50, 1.0))
			mat.set_shader_parameter("corruption_amount", 0.0)
		else:
			mat.set_shader_parameter("base_color", Color(0.20, 0.78, 1.0, 1.0))
			mat.set_shader_parameter("corruption_amount", 0.42)
	if status_light != null:
		status_light.light_color = Color(0.18, 0.95, 0.52) if restored else Color(0.22, 0.78, 1.0)
		status_light.light_energy = 1.9 if restored else 1.5
