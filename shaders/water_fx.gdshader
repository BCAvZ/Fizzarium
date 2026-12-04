shader_type canvas_item;
// Light inside the water, drawn on a polygon that matches the water shape:
// depth tint, swaying light shafts from the surface, a shimmer band just
// under the surface, caustics dancing on the sand, and sand grain.
// Everything is math (no textures), so it is cheap on phones.

uniform float surface_y = 100.0;
uniform float floor_y = 600.0;
uniform float daylight : hint_range(0.0, 1.0) = 1.0;
uniform vec3 deep_color : source_color = vec3(0.02, 0.16, 0.32);
uniform vec3 light_color : source_color = vec3(1.0, 0.97, 0.82);
uniform float sand_grain = 1.0;

varying vec2 wpos;

void vertex() {
	wpos = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Three wobbly wave fronts; where their sum crosses zero we get the thin
// bright web that light makes on a pool floor.
float caustic(vec2 p, float t) {
	vec2 q = p * 0.022;
	float w1 = sin(q.x * 1.0 + sin(q.y * 1.3 + t) * 1.4 + t * 0.6);
	float w2 = sin(q.y * 1.15 + sin(q.x * 1.7 - t * 0.8) * 1.2 - t * 0.5);
	float w3 = sin((q.x + q.y) * 0.8 + sin(q.x * 0.9 + t * 0.7) * 1.1);
	float c = 1.0 - abs(w1 + w2 + w3) / 3.0;
	return pow(c, 7.0);
}

void fragment() {
	float t = TIME;
	float depth = clamp((wpos.y - surface_y) / max(floor_y - surface_y, 1.0), 0.0, 1.0);
	bool sand = wpos.y > floor_y;

	// Slanted shafts: two sine bands multiplied so they come and go.
	float sx = wpos.x + (wpos.y - surface_y) * 0.28;
	float r1 = sin(sx * 0.011 + t * 0.13) * 0.5 + 0.5;
	float r2 = sin(sx * 0.027 - t * 0.21 + 1.7) * 0.5 + 0.5;
	float rays = pow(r1 * r2, 2.5) * (1.0 - depth) * 0.42;

	// Bright shimmer right under the surface.
	float shimmer = exp(-(wpos.y - surface_y) / 22.0) * 0.22 * (0.8 + 0.2 * sin(wpos.x * 0.05 + t * 2.0));

	// Caustics on the lower water and strongest on the sand.
	float cmask = sand ? 1.0 - clamp((wpos.y - floor_y) / 90.0, 0.0, 0.7) : smoothstep(0.55, 1.0, depth) * 0.4;
	float caus = caustic(wpos, t) * cmask * 0.55;

	float light = (rays + shimmer + caus) * mix(0.18, 1.0, daylight);

	// Deeper water is darker; the sand gets its own gentle shading.
	float dark = sand ? 0.06 + clamp((wpos.y - floor_y) / 160.0, 0.0, 1.0) * 0.12 : depth * depth * 0.32;
	vec3 dark_col = deep_color;
	if (sand) {
		// Grain: a sprinkle of darker and lighter specks.
		float g = hash(floor(wpos / 3.0));
		if (g > 0.94) {
			dark += 0.10 * sand_grain;
		} else if (g < 0.04) {
			light += 0.10 * sand_grain;
		}
		dark_col = vec3(0.35, 0.24, 0.10);
		// A soft dark lip where water meets sand.
		dark += exp(-(wpos.y - floor_y) / 4.0) * 0.18;
	}

	float a = clamp(dark + light, 0.0, 0.85);
	vec3 col = (dark_col * dark + light_color * light) / max(dark + light, 0.001);
	COLOR = vec4(col, a);
}
