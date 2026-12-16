shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 base_color : source_color = vec4(0.12, 0.72, 0.96, 1.0);
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;
uniform float scanline_density : hint_range(4.0, 64.0) = 24.0;

void fragment() {
	float pulse = 0.75 + 0.25 * sin(TIME * pulse_speed);
	float scan = 0.85 + 0.15 * sin(UV.y * scanline_density + TIME * 3.0);
	ALBEDO = base_color.rgb * pulse * scan;
}
