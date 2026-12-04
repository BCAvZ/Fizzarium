shader_type spatial;
// The sea behind the beach: gentle rolling swell, a little sparkle, and
// paler foam where it meets the sand. Cheap enough for phones.
render_mode cull_disabled;

uniform vec4 deep : source_color = vec4(0.12, 0.45, 0.62, 1.0);
uniform vec4 shallow : source_color = vec4(0.35, 0.78, 0.82, 1.0);

varying float v_wave;
varying float v_shore;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(w.x * 0.15 + TIME * 0.9) * 0.25 + sin(w.z * 0.22 - TIME * 1.3) * 0.2;
	// Calm right at the shore, so the sea doesn't climb up the sand.
	float shore = clamp((-w.z - 30.0) / 25.0, 0.0, 1.0);
	VERTEX.y += wave * shore;
	v_wave = wave;
	v_shore = 1.0 - clamp((-w.z - 30.0) / 6.0, 0.0, 1.0);
}

void fragment() {
	vec3 col = mix(shallow.rgb, deep.rgb, clamp(1.0 - v_shore - 0.3, 0.0, 1.0));
	col += vec3(0.08) * smoothstep(0.25, 0.45, v_wave);
	col = mix(col, vec3(0.95, 0.97, 0.95), v_shore * (0.5 + 0.5 * sin(TIME * 1.5)) * 0.7);
	ALBEDO = col;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
}
