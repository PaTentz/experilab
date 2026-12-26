// Written by tools/comic/writer from res://assets/shaders/well_stone.gdshader: don't change it here. (made from: 6a5da895d9592872f191bfc8654a41ba)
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

// Old wet stones out of the water, with barnacles and weed on them. Water runs down them all the time.
// Baked into the mesh: colour r = worn edges, g = light that reaches it, b = 0 stone, 0.5 weed, 1 barnacle.
render_mode cull_back, blend_mix;
#include "res://assets/shaders/noise3.gdshaderinc"

uniform vec4 stone : source_color = vec4(0.30, 0.315, 0.30, 1.0);
uniform vec4 slime : source_color = vec4(0.055, 0.085, 0.05, 1.0);       // what grows low on them and in their joints
uniform vec4 shell : source_color = vec4(0.52, 0.50, 0.44, 1.0);          // the barnacles
uniform vec4 weed : source_color = vec4(0.05, 0.06, 0.025, 1.0);
uniform float wet : hint_range(0.0, 1.0) = 0.6;
uniform float runs : hint_range(0.0, 3.0) = 0.7;                          // how fast the water runs down it
varying vec3 at;

void vertex() {
	at = VERTEX;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	float ao = COLOR.g;
	float barn = smoothstep(0.75, 0.95, COLOR.b);
	float leaf = smoothstep(0.3, 0.45, COLOR.b) * (1.0 - smoothstep(0.6, 0.75, COLOR.b));
	float big = noise3(at * 3.1);
	float fine = noise3(at * 23.0);
	float grain = noise3(at * 61.0);
	float pit = smoothstep(0.62, 0.78, noise3(at * 15.0 + 7.0));   // (holes the sea ate in it)
	float own = noise3(floor(vec3(atan(at.z, at.x) * 1.6, at.y * 2.7, 1.0)) * 3.7);
	vec3 c = stone.rgb * (0.35 + 0.9 * big) * (0.5 + 0.8 * fine) * (0.7 + 0.5 * grain) * (0.75 + 0.5 * own) * (1.0 - pit * 0.7);
	float low = smoothstep(1.0, 0.15, at.y + (big - 0.5) * 0.9);
	c = mix(c, slime.rgb * (0.6 + 0.8 * fine), clamp(low * 0.75 + (1.0 - ao) * 0.6, 0.0, 0.92));
	c = mix(c, stone.rgb * 1.9, COLOR.r * 0.22 * (1.0 - low * 0.6));
	vec3 s = shell.rgb * (0.45 + 0.6 * noise3(at * 34.0)) * mix(vec3(0.62, 0.72, 0.62), vec3(1.0), ao);
	c = mix(c, s, barn);
	c = mix(c, weed.rgb * (0.6 + fine), leaf);
	float a = atan(at.z, at.x);
	float run = noise3(vec3(a * 9.0, at.y * 1.6 + TIME * runs, 3.0)) * noise3(vec3(a * 23.0, at.y * 3.0 + TIME * runs * 1.7, 9.0));   // (runs of water)
	run = smoothstep(0.22, 0.42, run) * (1.0 - barn);
	float e = 0.02;
	vec3 slope = vec3(noise3((at + vec3(e, 0, 0)) * 23.0) - fine, noise3((at + vec3(0, e, 0)) * 23.0) - fine, noise3((at + vec3(0, 0, e)) * 23.0) - fine);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * slope, 0.0)).xyz * mix(1.5, 0.5, run));
	ALBEDO = c * mix(1.0, 0.55, run * wet) * mix(0.35, 1.0, ao);
	ROUGHNESS = mix(mix(0.85, 0.5, wet) + 0.35 * (grain - 0.5), 0.14, run * wet);
	ROUGHNESS = mix(ROUGHNESS, 0.55, barn);
	SPECULAR = 0.45;
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.10, 0.16, 0.17) * side * 0.16 * ao;   // (so it stands out in the dark)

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
