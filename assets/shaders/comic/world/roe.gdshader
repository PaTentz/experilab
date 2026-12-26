// Written by tools/comic/writer from res://assets/shaders/roe.gdshader: don't change it here. (made from: f474880cbd15a77ed91841403f6a999b)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
// Eggs you can see into, each with something dark in it that keeps moving. Colour r = 1: the slime they hang in
// (b = how far along the string), g = light that reaches it.
#include "res://assets/shaders/noise3.gdshaderinc"

uniform vec4 egg : source_color = vec4(0.95, 0.36, 0.06, 1.0);
uniform vec4 thick : source_color = vec4(0.20, 0.02, 0.005, 1.0);      // where they lie deep on each other
uniform float glow : hint_range(0.0, 6.0) = 1.0;                      // how bright they are, so you see it coming
uniform float twitch : hint_range(0.0, 4.0) = 1.0;                    // how much what's inside moves
varying vec3 at;

void vertex() {
	at = VERTEX;
	float go = sin(TIME * 9.0 + VERTEX.x * 11.0 + VERTEX.y * 7.0) * 0.5 + sin(TIME * 15.0 - VERTEX.z * 13.0) * 0.5;
	VERTEX += NORMAL * go * 0.016 * twitch * (1.0 - COLOR.r);
	VERTEX.xz += vec2(sin(TIME * 6.0 + VERTEX.y * 5.0), cos(TIME * 5.0 + VERTEX.y * 6.0)) * 0.07 * COLOR.b * COLOR.r;
}


instance uniform float st_kind : instance_index(15) = 2.0;   // (one he throws flies: ComicWorld)
instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0), kick = noise3(at * 4.0 + vec3(0.0, TIME * 2.6 * twitch, 0.0));
	float young = st_past(face + (kick - 0.5) * 0.34, 0.90) * step(0.45, COLOR.g), slime = step(0.5, COLOR.r);
	vec3 c = mix(vec3(0.50, 0.13, 0.02), mix(vec3(0.86, 0.36, 0.05), vec3(1.0, 0.66, 0.20), st_past(face, 0.72)), st_past(face, 0.36));
	c = mix(c, mix(vec3(0.30, 0.22, 0.15), vec3(0.55, 0.42, 0.28), st_past(face, 0.5)), slime);
	float ink = max(young, max(1.0 - st_past(COLOR.g, 0.30), 1.0 - st_past(face, 0.16))) * (1.0 - slime * 0.5);
	ALBEDO = c;
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	c = mix(c, over.rgb, over.a);
	EMISSION = c * 0.55 * max(glow, over.a) * (1.0 - ink) * (1.0 - slime * (1.0 - over.a));
	st_true = normalize(NORMAL);
	NORMAL = kind_said(st_kind, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
