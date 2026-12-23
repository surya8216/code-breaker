shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.52;
uniform float fear_pulse : hint_range(0.0, 1.0) = 0.0;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float contrast_override : hint_range(0.0, 1.0) = 0.0;

float rand2(vec2 co) {
	return fract(sin(dot(co.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.25, 1.0));
	float vig = smoothstep(0.32, 0.86, dist) * vignette_strength;

	float pulse = (0.5 + 0.5 * sin(TIME * 3.8)) * fear_pulse;
	float red_edge = smoothstep(0.38, 0.90, dist) * pulse * 0.42;

	float grain = (rand2(UV * 320.0 + vec2(TIME * 11.0, TIME * 7.0)) - 0.5) * grain_strength;
	float effective_vig = clamp(vig + grain, 0.0, 0.88) * (1.0 - contrast_override);
	vec3 col = mix(vec3(0.01, 0.02, 0.04), vec3(0.38, 0.04, 0.05), clamp(red_edge / max(effective_vig, 0.001), 0.0, 0.75));
	float alpha = clamp(effective_vig + red_edge * (1.0 - contrast_override), 0.0, 0.78);
	COLOR = vec4(col, alpha);
}
