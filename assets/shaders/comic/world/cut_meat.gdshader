// Written by tools/comic/writer from res://assets/shaders/cut_meat.gdshader: don't change it here. (made from: e182b9d4a9a60dc79059a9ae8b3eaea0)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
instance uniform float st_kind : instance_index(15) = 2.0;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
float st_vein(vec2 p) { vec2 q = p + (vec2(st_noise(p * 2.1), st_noise(p * 2.1 + 17.3)) - 0.5) * 0.9 + (vec2(st_noise(p * 7.0), st_noise(p * 7.0 + 5.1)) - 0.5) * 0.16; return st_noise(q) - 0.5; }
// a crack in stone: where a slow noise crosses its middle; `often` a metre; it swells and dies out
float st_crack(vec2 at, float often, float seed) {
	vec2 p = at * often + seed;
	float px = max(length(fwidth(at)), 0.0005), v = st_vein(p), h = 0.03;
	float slope = length(vec2(st_vein(p + vec2(h, 0.0)) - v, st_vein(p + vec2(0.0, h)) - v)) / h * often;
	float away = abs(v) / max(slope, 0.45 * often);
	float wide = (smoothstep(0.46, 0.86, st_noise(p * 0.9 + 40.0)) * (0.30 + 0.9 * st_noise(p * 5.0 + 9.0))) * 0.024 / sqrt(often / 0.42);
	return (1.0 - smoothstep(wide - px * 0.6, wide + px * 0.6, away)) * clamp(wide / px * 1.4, 0.0, 1.0);
}

// The inside of a dead body where your blade went through (DeadCut): skin, meat and its strands, bone in the middle. Hot at the edge right
// after the cut, as in a killing one (cut_face), then it's only meat. UV.x: 0 in the middle, 1 at the skin.
render_mode cull_disabled, specular_disabled;
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 inside_color : source_color = vec4(0.22, 0.008, 0.01, 1.0);
uniform vec4 bone : source_color = vec4(0.62, 0.50, 0.34, 1.0);
uniform float bone_size = 0.17;
uniform float glow = 0.0;
uniform float width = 0.45;
instance uniform float floor_y = -100000.0;   // what's lower than this in the world isn't drawn (it sinks into the floor)

varying vec3 at;
varying float world_y;

void vertex() {
	at = VERTEX;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	if (world_y < floor_y) {
		discard;
	}
	NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL *= dot(NORMAL, VIEW) < 0.0 ? -1.0 : 1.0;
	vec3 here = at;
	float out_at = UV.x;
	if (pixel_look) {   // (each pixel one colour: how far out it is, in small steps, a little uneven)
		here = pixel_middle(at, 48.0);
		out_at = clamp(floor(UV.x * 14.0 + (noise3(here * 61.0) - 0.5) * 1.4 + 0.5) / 14.0, 0.0, 1.0);
	}
	float r = out_at + (noise3(here * 17.0) - 0.5) * 0.10;
	float strands = noise3(here * 38.0) * 0.6 + noise3(here * 90.0) * 0.4;
	vec3 c = inside_color.rgb * mix(0.30, 1.5, strands) * mix(0.55, 1.15, noise3(here * 7.0));
	c = mix(c, vec3(0.36, 0.16, 0.11), smoothstep(0.045, 0.0, abs(noise3(here * 8.0 + 4.0) - 0.5)) * 0.55);   // (fat between the muscles)
	float in_bone = smoothstep(bone_size + 0.025, bone_size, r);
	float marrow = smoothstep(bone_size * 0.62, bone_size * 0.5, r);
	c = mix(c, mix(bone.rgb * mix(0.6, 1.0, strands), vec3(0.16, 0.01, 0.012), marrow), in_bone);
	c *= mix(1.0, 0.25, smoothstep(0.90, 1.0, out_at));   // (the skin's edge)
	if (pixel_look) {
		c = fewer_shades(c, 9.0);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	float rim = smoothstep(1.0 - width, 1.0, out_at);
	EMISSION = mix(glow_color.rgb, vec3(1.0), clamp(glow * 0.12, 0.0, 0.6) * rim) * rim * glow;

	{
		vec3 c = ALBEDO;
		float st_l = max(dot(c, vec3(0.3, 0.6, 0.1)), 0.0001);
		vec3 st_hue = max(mix(vec3(1.0), c / st_l, false ? 0.15 + 1.4 * smoothstep(0.03, 0.12, st_l) : 1.5), 0.0);
		if (!false) { st_hue *= mix(vec3(1.12, 1.0, 0.76), vec3(1.0), smoothstep(0.2, 0.6, length(c / st_l - 1.0))); }   // (what lives is warm)
		else { st_hue *= mix(vec3(0.86, 0.97, 1.05), vec3(1.0), smoothstep(0.35, 0.9, length(c / st_l - 1.0))); }
		float st_v = floor(pow(st_l, 0.5) * 5.0 + 0.5) / 5.0;
		if (!false) { st_v = mix(st_v, pow(st_l, 0.5), 0.65) * 1.12; }
		else { st_v = mix(st_v, pow(st_l, 0.5), 0.35) * 1.15 + 0.10; }
		float st_cut = smoothstep(false ? 0.86 : 0.66, false ? 0.92 : 0.74, dot(normalize(NORMAL), st_n));   // (its dents and scratches: drawn in black)
		if (false) {   // (the big rough stone of the rooms: its thousand little dents are noise. A few long cracks instead, thick and thin, as a pen does them)
			st_cut = smoothstep(0.50, 0.60, dot(normalize(NORMAL), st_n));
			vec3 st_w = abs(st_way);
			vec2 st_p = st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? st_at.zy : st_at.xy;
			st_cut *= 1.0 - st_crack(st_p, 0.42, 3.0) * 1.0;
			st_cut *= 1.0 - st_crack(st_p + 31.7, 1.10, 11.0) * 0.9;
		}
		float st_raw = false ? 0.0 : smoothstep(0.35, 0.75, (c.r - max(c.g, c.b)) / max(c.r, 0.001));   // (raw meat, blood: dark, never the red that says dodge)
		st_v *= mix(1.0, 0.62, st_raw);
		st_hue = mix(st_hue, vec3(1.0), st_raw * 0.30);
		st_v = max(st_v * mix(0.25, 1.0, st_cut), 0.07);
		st_shine = clamp(METALLIC, 0.0, 1.0) * (1.0 - smoothstep(0.25, 0.7, length(fwidth(st_n))));   // (not on what is only a few dots big, a chain's links: there it is a row of white specks)
		ALBEDO = st_hue * st_v * st_v;
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;      // (how light its own colour is: the screen's pass takes it out again; over a half = drawn by hand)
		NORMAL = normalize(mix(st_n, NORMAL, false ? 0.10 : 0.45));
		st_true = NORMAL;
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
}


void light() {
	float st_s = pow(max(dot(st_true, normalize(LIGHT + VIEW)), 0.0), 30.0) * st_shine;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(st_true, LIGHT), 0.0) + st_s * 2.0) / PI;
}
