// Written by tools/comic/writer from res://assets/shaders/burn_away.gdshader: don't change it here. (made from: 958b9d7bf8e18e573becbf71df165a21)
shader_type spatial;
// A body burning away like paper (BurntBody): the fire starts at a few spots and eats across all its
// parts as one; a ragged glowing edge, scorched just ahead of it, nothing left behind it.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform mat4 to_body;                  // this part's own space -> the body's (metres)
uniform vec3 starts[8];                // where it catches fire (body space)
uniform int start_count = 1;
uniform float reach = 1.0;             // how far the fire has to go (m)
uniform float burn = 0.0;              // 0 = whole, 1 = gone
uniform float ragged = 0.35;
uniform float grain = 5.0;             // bites per metre
uniform vec3 shift = vec3(0.0);        // (so no two burn alike)
uniform float line = 0.035;            // the glowing edge (m)
uniform float scorch = 0.16;           // the black strip ahead of it (m)
uniform float glow = 6.0;
uniform vec4 fire : source_color = vec4(1.0, 0.36, 0.06, 1.0);
uniform vec4 burnt : source_color = vec4(0.012, 0.01, 0.01, 1.0);

uniform vec4 base : source_color = vec4(0.5, 0.5, 0.5, 1.0);   // the part's own look
uniform sampler2D base_tex : source_color, hint_default_white;
uniform float metal = 0.0;
uniform float rough = 0.7;
uniform vec4 shine : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float shine_power = 0.0;
uniform bool plain = false;            // unshaded: its colour is its light

uniform bool flesh = false;            // sculpted meat (flesh.gdshader): the mesh's colours say what is bone and what is in shadow
uniform vec4 bone : source_color = vec4(0.66, 0.53, 0.35, 1.0);

varying vec3 at;
varying float st_strokes;
vec3 st_tone(vec3 a, vec3 b, vec3 c, float t) { float k = clamp(fwidth(t), 0.004, 0.4); return mix(mix(a, b, smoothstep(0.36 - k, 0.36 + k, t)), c, smoothstep(0.66 - k, 0.66 + k, t)); }
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int st_drawn = 0;      // 1: a body with up to 8 paints (which one: COLOR.a), 2: one paint, 3: raw flesh (enemies/raw: meat, tendon, bone, dark)
uniform vec3 st_low[8] : source_color;
uniform vec3 st_mid[8] : source_color;
uniform vec3 st_high[8] : source_color;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = (to_body * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float many = pixels_here(dFdx(at), dFdy(at), 40.0);
	vec3 there = pixel_look ? pixel_middle(at, many) : at;
	float d = 1e9;
	for (int i = 0; i < start_count; i++) {
		d = min(d, distance(there, starts[i]));
	}
	vec3 p = there * grain + shift;
	float n = noise(p * 0.7) * 0.76 + noise(p * 1.9) * 0.24;   // (one ragged edge, no lace of little holes)
	float wide = ragged * reach;
	float f = d + (n - 0.5) * wide;                              // (metres the fire must go to get here)
	float now = mix(-0.3 * wide - line, reach + 0.4 * wide, burn);
	float ahead = f - now;
	if (ahead < 0.0) {
		discard;
	}
	vec4 own = base * texture(base_tex, UV);
	vec3 c = flesh ? mix(base.rgb, bone.rgb * 0.8, step(0.5, COLOR.r)) : own.rgb;
	float left = 1.0, st_g = 0.5;
	if (st_drawn > 0) {
		vec4 s = texture(st_sheet, UV);
		int i = st_drawn == 1 ? clamp(int(COLOR.a * 10.0 + 0.5), 0, 7) : 0;
		float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
		c = st_tone(st_low[i], st_mid[i], st_high[i], s.b);
		if (st_drawn == 3) {
			c = mix(c, st_tone(st_low[1], st_mid[1], st_high[1], s.b), step(0.62, COLOR.b + (s.b - 0.5) * 0.6));
			c = mix(c, st_tone(st_low[3], st_mid[3], st_high[3], s.b), step(0.5, COLOR.a));
			c = mix(c, st_tone(st_low[2], st_mid[2], st_high[2], s.b), step(0.5, COLOR.r));
		}
		left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
		st_g = s.g;
	}
	st_strokes = st_g;
	float st_k = max(fwidth(ahead), 0.0004), st_w = max(line, st_k * 1.5);
	float st_in = 1.0 - smoothstep(st_w - st_k, st_w + st_k, ahead), st_out = 1.0 - smoothstep(st_w * 2.2 - st_k, st_w * 2.2 + st_k, ahead);
	float st_black = st_w * 2.2 + scorch * (0.35 + 0.9 * st_g);
	left *= FRONT_FACING || st_drawn == 2 ? smoothstep(st_black - st_k, st_black + st_k, ahead) : 0.0;   // (the inside of a body is burnt; a skin has two sides)
	vec3 a = c * max(left * left, 0.0001);
	float r = 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0) * left;
	vec3 st_fire = mix(vec3(1.0, 0.34, 0.03), vec3(1.0, 0.82, 0.42), st_in);
	ALBEDO = mix(a, st_fire, st_out);
	ROUGHNESS = mix(r, 0.76, step(0.5, st_out));
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = mix(c * left * 0.05, st_fire * 0.95, st_out);
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.12);   // (its own fire would turn it into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
