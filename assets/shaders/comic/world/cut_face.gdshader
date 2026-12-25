// Written by tools/comic/writer from res://assets/shaders/cut_face.gdshader: don't change it here. (made from: e0c047c8d48f02528848bf3d59dfa665)
shader_type spatial;
// The inside of a body cut in two (BodyCutter): hot at the skin, darker toward the middle, cooling
// down as `glow` goes to 0. UV.x: 0 in the middle, 1 at the skin.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 inside_color : source_color = vec4(0.03, 0.03, 0.035, 1.0);
uniform float glow = 4.0;
uniform float width = 0.45;

#include "res://assets/shaders/comic/kind.gdshaderinc"
varying vec3 st_at;
float st_h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float st_noise(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(st_h(i), st_h(i + vec3(1, 0, 0)), f.x), mix(st_h(i + vec3(0, 1, 0)), st_h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(st_h(i + vec3(0, 0, 1)), st_h(i + vec3(1, 0, 1)), f.x), mix(st_h(i + vec3(0, 1, 1)), st_h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { st_at = VERTEX; }
void fragment() {
	float st_out = UV.x + (st_noise(st_at * 14.0) - 0.5) * 0.16, st_mark = st_noise(st_at * 26.0 + 5.0) + (st_noise(st_at * 60.0) - 0.5) * 0.4;
	float rim = smoothstep(1.0 - width, 1.0, UV.x);
	if (pixel_look) {
		rim = floor(rim * 4.0 + 0.5) / 4.0;
	}
	float white = clamp(glow * 0.12, 0.0, 0.6) * rim;
	vec3 st_c = st_mark > 0.56 ? vec3(0.155, 0.030, 0.045) : vec3(0.075, 0.012, 0.024);
	bool st_ink = st_mark < 0.30 || (st_out > 0.17 && st_out < 0.24);
	if (st_out <= 0.17) { st_c = st_mark > 0.4 ? vec3(0.80, 0.68, 0.46) : vec3(0.42, 0.32, 0.22); st_ink = false; }
	if (st_out > 0.84) { st_c = glow > 0.8 ? vec3(1.0, 0.42, 0.06) : vec3(0.56, 0.36, 0.26); st_ink = false; }
	if (UV.x > 0.965 && glow <= 0.8) { st_ink = true; }
	ALBEDO = st_ink ? vec3(0.002, 0.0015, 0.0025) : st_c;
	ROUGHNESS = st_ink ? 0.54 : 0.54 + 0.22 * clamp(sqrt(dot(st_c, vec3(0.3, 0.6, 0.1))), 0.10, 1.0);
	NORMAL = kind_said(KIND_ENEMY, normalize(NORMAL));
}
