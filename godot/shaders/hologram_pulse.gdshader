shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 base_color : source_color = vec4(0.12, 0.72, 0.96, 1.0);
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.5;
uniform float scanline_density : hint_range(4.0, 64.0) = 28.0;
uniform float corruption_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float t = TIME;
	float row_band = floor(UV.y * 18.0);
	float glitch_hash = fract(sin(row_band * 91.7 + floor(t * 9.0) * 17.3) * 43758.5453);
	float glitch_shift = (glitch_hash > 0.82 ? (glitch_hash - 0.5) * 0.14 : 0.0) * corruption_amount;

	vec2 uv = vec2(UV.x + glitch_shift, UV.y);
	float pulse = 0.72 + 0.28 * sin(t * pulse_speed);
	float scan = 0.80 + 0.20 * sin(uv.y * scanline_density + t * 4.5);
	float flicker = 1.0 - (corruption_amount * step(0.91, fract(sin(t * 27.0) * 1234.5)) * 0.55);
	vec3 tint = mix(base_color.rgb, vec3(0.96, 0.22, 0.18), corruption_amount * step(0.88, glitch_hash));
	ALBEDO = tint * pulse * scan * flicker * 1.25;
}
