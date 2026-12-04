shader_type canvas_item;
// Full-screen finishing pass: a soft vignette that pulls the eye to the
// middle, plus a warm wash at dusk. Kept faint on purpose.

uniform float warmth : hint_range(0.0, 1.0) = 0.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.25, 1.0);
	float v = smoothstep(0.38, 0.85, length(d)) * vignette;
	vec3 warm = vec3(1.0, 0.55, 0.25);
	float w = warmth * 0.16;
	float a = v + w;
	vec3 col = (vec3(0.03, 0.05, 0.12) * v + warm * w) / max(a, 0.001);
	COLOR = vec4(col, a);
}
