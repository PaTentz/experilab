shader_type spatial;
// A body burning away like paper (BurntBody): the fire starts at a few spots and eats across all its
// parts as one; a ragged glowing edge, scorched just ahead of it, nothing left behind it.
render_mode cull_disabled;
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
	float n = noise(p) * 0.55 + noise(p * 2.3) * 0.28 + noise(p * 5.1) * 0.17;
	float wide = ragged * reach;
	float f = d + (n - 0.5) * wide;                              // (metres the fire must go to get here)
	float now = mix(-0.3 * wide - line, reach + 0.4 * wide, burn);
	float ahead = f - now;
	if (ahead < 0.0) {
		discard;
	}
	float hot = 1.0 - smoothstep(0.0, max(line, 0.0001), ahead);
	float dark = 1.0 - smoothstep(line, line + max(scorch, 0.0001), ahead);
	float ember = dark * smoothstep(0.56, 0.78, noise(p * 7.0)) * 0.35;   // (sparks creeping in the scorched strip)
	vec4 own = base * texture(base_tex, UV);
	if (flesh) {
		own.rgb = mix(base.rgb * (0.35 + 0.9 * noise(there * vec3(40.0, 9.0, 40.0))), bone.rgb * 0.8, smoothstep(0.35, 0.65, COLOR.r)) * COLOR.g;
	}
	vec3 light = shine.rgb * shine_power * (1.0 - smoothstep(0.0, 0.5, burn));   // (its own light goes out)
	if (plain) {
		light += own.rgb * (1.0 - smoothstep(0.0, 0.5, burn));
	}
	if (!FRONT_FACING) {   // (through the holes: its burnt inside, lit by the edge)
		own.rgb = burnt.rgb;
		light = fire.rgb * 0.12 * dark;
		NORMAL = -NORMAL;
	}
	ALBEDO = mix(own.rgb, burnt.rgb, dark);
	METALLIC = metal * (1.0 - dark);
	ROUGHNESS = mix(rough, 1.0, dark);
	EMISSION = light * (1.0 - dark) + mix(fire.rgb, vec3(1.0, 0.85, 0.55), hot * hot * 0.7) * glow * hot + fire.rgb * glow * ember;
	if (pixel_look) {
		float shade = pixel_shade(at, many, 0.25);
		ALBEDO *= shade;
		EMISSION *= shade;
	}
}
