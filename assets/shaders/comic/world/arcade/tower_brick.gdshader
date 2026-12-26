// Written by tools/comic/writer from res://assets/shaders/arcade/tower_brick.gdshader: don't change it here. (made from: 05ffe8bfb480b9d7b60ce2c2be27994d)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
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

// The tower machine's round wall, as on its cover: crooked bricks with ink between them, stormy violet up
// high, red further down, embers glowing out of the door at the foot. UV = metres (round it, up it).
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 high : source_color = vec4(0.30, 0.22, 0.42, 1.0);
uniform vec4 low : source_color = vec4(0.34, 0.14, 0.13, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.34, 0.06, 1.0);
uniform float ember_glow : hint_range(0.0, 4.0) = 1.1;
uniform float own_light : hint_range(0.0, 1.0) = 0.16;   // how much of its color shows with no lamp near

const vec2 BRICK = vec2(0.1885, 0.084);   // (20 of them round it)

float height(vec2 p, out vec2 id) {
	p += (vec2(n2(p * 5.0), n2(p * 5.0 + 31.0)) - 0.5) * 0.022;   // (laid by hand)
	float row = floor(p.y / BRICK.y);
	p.x += row * BRICK.x * 0.5;
	id = vec2(mod(floor(p.x / BRICK.x), 20.0), row);
	vec2 m = (fract(p / BRICK) - 0.5) * BRICK;
	float d = sd_box(m, BRICK * 0.5 - 0.006, 0.012);
	return smoothstep(0.004, -0.012, d) * (0.75 + 0.25 * h1(id));
}

void fragment() {
	vec3 st_n = NORMAL;

	vec2 id;
	vec2 no;
	float h = height(UV, id);
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	float keep = clamp(1.4 - px * 90.0, 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, tilted(NORMAL, TANGENT, BINORMAL, h * 0.012, height(UV + vec2(0.004, 0.0), no) * 0.012, height(UV + vec2(0.0, 0.004), no) * 0.012, 0.004), keep));
	float up = smoothstep(0.5, 2.1, UV.y + (n2(UV * 3.0) - 0.5) * 0.5);
	vec3 c = mix(low.rgb, high.rgb, up) * (0.65 + 0.6 * h1(id + 3.0)) * (0.75 + 0.5 * fbm(UV * 22.0));
	c = mix(vec3(0.012, 0.008, 0.016), c, smoothstep(0.15, 0.6, h));
	float wet = smoothstep(0.62, 0.8, n2(vec2(UV.x * 16.0, UV.y * 1.3)));   // rain has run down it

	// The way in: an arch, dark, with the fire behind it.
	float door = sd_arch(UV - vec2(0.0, 0.10), 0.17, 0.56);
	float frame = in_it(abs(door - 0.035) - 0.032, px);
	float seams = step(0.12, fract(atan(UV.x, UV.y - 0.45) * 3.5));
	c = mix(c, vec3(0.20, 0.17, 0.22) * (0.4 + 0.6 * seams), frame);
	float inside = in_it(door, px);
	float fire = smoothstep(0.62, 0.05, UV.y + 0.10 * n2(vec2(UV.x * 9.0, UV.y * 5.0 - TIME * 0.6)));
	vec3 hot = ember.rgb * fire * fire * (0.75 + 0.25 * n2(vec2(TIME * 2.0, 4.0)));
	ALBEDO = mix(c, vec3(0.004), inside);
	ROUGHNESS = mix(mix(0.85, 0.5, wet), 1.0, inside);
	SPECULAR = 0.3 * (1.0 - inside);
	EMISSION = mix(c * own_light + ember.rgb * c * exp(-max(door, 0.0) * 9.0) * 1.2, hot, inside) * mix(1.0, ember_glow, inside);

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

void vertex() {
	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}


void light() {
	float st_s = pow(max(dot(st_true, normalize(LIGHT + VIEW)), 0.0), 30.0) * st_shine;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(st_true, LIGHT), 0.0) + st_s * 2.0) / PI;
}
