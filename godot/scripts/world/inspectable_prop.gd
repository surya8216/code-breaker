extends StaticBody3D
## Interactive environmental prop (Data Log Terminal or Emergency Breaker) in Bay 01.

signal prop_interacted(prop_id: String, message: String, active_state: bool)

@export var prop_id: String = "data_log"
@export var prompt_key: String = "hud_interact_log"
@export var fallback_prompt: String = "Read Security Log"
@export var message_key: String = "log_bay01_entry"
@export var fallback_message: String = "LOG 07-A: 'NOVA sealed Bay 01 before power dropped. Bot-01 is still listening.'"
@export var is_toggle: bool = false
@export var trigger_horror_stinger: bool = false

@onready var indicator_mesh: MeshInstance3D = $IndicatorMesh
@onready var indicator_light: OmniLight3D = $IndicatorLight

var is_activated: bool = false

func get_interact_prompt() -> String:
	if is_toggle and is_activated:
		return Localization.get_text("hud_interact_breaker_off", "Reset Backup Breaker")
	return Localization.get_text(prompt_key, fallback_prompt)

func interact() -> void:
	if is_toggle:
		is_activated = not is_activated
		_update_indicator(is_activated)
	else:
		is_activated = true
		_update_indicator(true)
		if trigger_horror_stinger:
			AudioManager.play_sfx("horror_stinger")
		else:
			AudioManager.play_sfx("terminal_open")

	var msg := Localization.get_text(message_key, fallback_message)
	emit_signal("prop_interacted", prop_id, msg, is_activated)

func _update_indicator(active: bool) -> void:
	var col := Color(0.18, 0.92, 0.56) if active else Color(0.96, 0.55, 0.16)
	if indicator_mesh != null and indicator_mesh.get_surface_override_material(0) is StandardMaterial3D:
		var mat := indicator_mesh.get_surface_override_material(0) as StandardMaterial3D
		mat.albedo_color = col
		mat.emission = col
	if indicator_light != null:
		indicator_light.light_color = col
		indicator_light.light_energy = 1.6 if active else 0.9
