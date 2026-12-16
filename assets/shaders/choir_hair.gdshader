shader_type spatial;
// The wet hair that hangs out of the Choir's mouth. It always hangs down, whichever way the bell is tipped,
// trails behind it as it drifts, and is blown apart as it sings (tools/bodies/choir.js: UV = where it grows,
// colour r = how far down it, g = its own number, b = its length / 4).
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/shaders/choir_common.gdshaderinc"

uniform vec4 hair : source_color = vec4(0.045, 0.038, 0.034, 1.0);
uniform vec4 hair_tip : source_color = vec4(0.13, 0.11, 0.085, 1.0);
uniform vec4 note : source_color = vec4(0.55, 1.0, 0.80, 1.0);
uniform float sway : hint_range(0.0, 2.0) = 1.0;
instance uniform vec3 down = vec3(0.0, -1.0, 0.0);      // which way is down for it (its own space), and behind
instance uniform float shift = 0.0;

void vertex() {
	float k = COLOR.r;
	float long = COLOR.b * 4.0;
	float own = COLOR.g * 6.283;
	vec3 root = swim(vec3(UV.x, 0.22, UV.y));
	vec3 off = vec3(VERTEX.x - UV.x, 0.0, VERTEX.z - UV.y);
	float t = TIME * 1.3 + shift;
	vec3 wave = vec3(sin(t + own + k * 3.0), 0.0, cos(t * 0.83 + own * 1.7 + k * 2.6)) * (0.10 * sway * k * (0.5 + long * 0.35));
	vec2 outward = normalize(UV + vec2(1e-4));
	float blow = lit * lit * k * (0.55 + 0.25 * sin(TIME * 37.0 + own));
	vec3 way = normalize(mix(vec3(0.0, -1.0, 0.0), down, smoothstep(0.0, 0.35, k)) + vec3(outward.x, 0.0, outward.y) * blow);
	VERTEX = root + way * long * k + off + wave;
	NORMAL = normalize(NORMAL + vec3(0.0, 0.0001, 0.0));
}

void fragment() {
	float k = COLOR.r;
	ALBEDO = mix(hair.rgb, hair_tip.rgb, k * COLOR.g);
	ROUGHNESS = 0.22;
	SPECULAR = 0.7;
	EMISSION = note.rgb * lit * lit * 0.35 * pow(1.0 - k, 3.0);
}
