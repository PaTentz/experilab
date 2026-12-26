// Written by tools/comic/writer from res://assets/shaders/choir_hair.gdshader: don't change it here. (made from: 5efc6f5a2626519022065a15bcd104ea)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
// The wet hair that hangs out of the Choir's mouth. It always hangs down, whichever way the bell is tipped,
// trails behind it as it drifts, and is blown apart as it sings (tools/bodies/choir.js: UV = where it grows,
// colour r = how far down it, g = its own number, b = its length / 4).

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


instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	float k = COLOR.r, own = fract(COLOR.g * 7.31), band = st_past(0.10 - abs(k - 0.22 - own * 0.10), 0.0) + st_past(0.05 - abs(k - 0.62 - own * 0.16), 0.0);
	float lit_ = max(step(0.45, own) * min(band, 1.0), over.a * step(0.55, own));
	vec3 c = mix(vec3(0.05, 0.05, 0.09), mix(vec3(0.17, 0.22, 0.30), note.rgb, lit * lit * 0.8), lit_);
	c = mix(c, over.rgb, over.a * lit_);
	ALBEDO = c;
	ROUGHNESS = lit_ < 0.5 ? 0.54 : 0.62;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * (0.03 + lit * lit * 0.6 + over.a * 0.7) * lit_;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
