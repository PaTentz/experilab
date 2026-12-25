shader_type spatial;
// A strip of his hide that fell off: pale outside, raw inside, torn at its sides. UV = across, along.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
varying float st_strokes;
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	float side = abs(UV.x - 0.5) * 2.0, end = min(UV.y, 1.0 - UV.y) * 7.0;
	float torn = 1.0 - side - 0.45 * st_noise(vec2(UV.y * 11.0, UV.x > 0.5 ? 3.0 : 8.0)) + 0.18;
	float edge = min(torn, end - 0.5 * st_noise(vec2(UV.x * 6.0, 2.0)));
	if (edge < 0.0) { discard; }
	float ink = max(step(edge, 0.10), step(st_noise(vec2(UV.x * 6.0, UV.y * 1.6 + 5.0)), 0.17));
	float tone = st_noise(vec2(UV.x * 3.0 + 7.0, UV.y * 2.0));
	vec3 c = FRONT_FACING ? (tone > 0.62 ? vec3(0.88, 0.79, 0.62) : tone > 0.34 ? vec3(0.70, 0.55, 0.36) : vec3(0.32, 0.19, 0.15)) : (tone > 0.5 ? vec3(0.42, 0.25, 0.22) : vec3(0.22, 0.10, 0.10));
	st_strokes = st_noise(vec2(UV.x * 9.0, UV.y * 14.0));
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c;
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(st_v, 0.10, 1.0);
	SPECULAR = 0.0;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
