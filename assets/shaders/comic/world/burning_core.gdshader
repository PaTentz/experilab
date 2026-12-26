// Written by tools/comic/writer from res://assets/shaders/burning_core.gdshader: don't change it here. (made from: 71e1b0d071ec419961785c8d842aa98e)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
instance uniform float st_kind : instance_index(15) = 0.0;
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

render_mode blend_mix;
#include "res://assets/shaders/pixels.gdshaderinc"
// The fire in the hand cannon: strands that writhe from the inside (`life`: how much of it is left, `heat`: a shot
// just left), and the twelve cells in its drum (`cells` on): each lit or dark by itself.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 hot : source_color = vec4(1.0, 0.62, 0.36, 1.0);
uniform vec4 deep : source_color = vec4(0.85, 0.035, 0.02, 1.0);
uniform vec4 dead : source_color = vec4(0.030, 0.022, 0.026, 1.0);
uniform float glow : hint_range(0.0, 20.0) = 4.0;
uniform float speed : hint_range(0.0, 5.0) = 0.7;
uniform bool cells = false;
instance uniform float life = 1.0;
instance uniform float heat = 0.0;
instance uniform float dark_from = 0.0;    // (cells) the first dark one
instance uniform float dark_count = 0.0;   // (cells) how many are dark from there on

varying vec3 at;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	if (!cells) {
		VERTEX += NORMAL * (sin(at.z * 70.0 + TIME * 5.0 * speed) * 0.0016 + heat * 0.005);
	}

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	float on = life;
	float own = 0.0;
	if (cells) {
		own = floor(COLOR.b * 12.0);
		on = mod(own - dark_from + 12.0, 12.0) < dark_count - 0.001 ? 0.0 : 1.0;
	}
	float many = pixels_here(dFdx(at), dFdy(at), 90.0);
	vec3 there = pixel_look ? pixel_middle(at, many) : at;
	vec2 at_flow = vec2(atan(there.x, there.y - (cells ? 0.0 : 0.114)) * 0.35 + own * 0.37, there.z * 3.2 + TIME * 0.22 * speed);
	vec2 at_fine = vec2(there.z * 7.0 - TIME * 0.31 * speed + own * 0.21, there.x * 5.0 + there.y * 4.0);
	float blur = 3.0 + log2(90.0 / many);
	float flow = pixel_look ? textureLod(stone, at_flow, blur).r : texture(stone, at_flow).r;
	float fine = pixel_look ? textureLod(stone, at_fine, blur).g : texture(stone, at_fine).g;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float burn = smoothstep(0.25, 0.85, flow * 0.65 + fine * 0.45) * 0.75 + 0.25;
	float beat = 0.86 + 0.14 * sin(TIME * 3.1 + own * 1.7);
	vec3 c = mix(deep.rgb, hot.rgb, smoothstep(0.30, 0.95, burn * pow(face, 3.0) + heat * 0.5));
	ALBEDO = dead.rgb;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	if (cells) {   // (a thread in the middle of the glass, dark towards its edge)
		c = mix(deep.rgb * 0.5, hot.rgb * 1.5, smoothstep(0.62, 1.0, face) * (0.55 + 0.45 * burn));
	}
	if (pixel_look) {
		float shade = pixel_shade(at, many, 0.45);
		c = fewer_shades(c, 7.0) * shade;
		ALBEDO *= shade;
	}
	EMISSION = c * glow * (0.05 + burn * (0.25 * face + pow(face, 4.0) * 1.6)) * beat * on * (1.0 + heat * 1.6);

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
