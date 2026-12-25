// Written by tools/comic/writer from res://assets/shaders/rose_window.gdshader: don't change it here. (made from: 133278e29546f4b56ee33dce2afe7559)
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

// The round window over the altar (the chapel of the VOW): old glass in petals, cold lite_ behind it, most of it dirty, some of it red.
// UV = from its middle, 1 at its rim. The stone between the panes is real (mouldings); here only the lead.
render_mode blend_mix;
#include "res://assets/shaders/noise2.gdshaderinc"

uniform vec3 cold : source_color = vec3(0.42, 0.55, 0.85);
uniform vec3 pale : source_color = vec3(0.80, 0.80, 0.72);
uniform vec3 red : source_color = vec3(0.75, 0.03, 0.02);
uniform float lite_ : hint_range(0.0, 8.0) = 1.7;

void fragment() {
	vec3 st_n = NORMAL;

	float r = length(UV), a = atan(UV.y, UV.x) / TAU + 0.5;
	float ring = r < 0.25 ? 0.0 : r < 0.62 ? 1.0 : 2.0;
	float many = ring < 0.5 ? 6.0 : ring < 1.5 ? 24.0 : 48.0;
	float bands = ring < 0.5 ? 2.0 : 3.0;
	float r0 = ring < 0.5 ? 0.0 : ring < 1.5 ? 0.25 : 0.62, r1 = ring < 0.5 ? 0.25 : ring < 1.5 ? 0.62 : 1.0;
	float t = (r - r0) / (r1 - r0) * bands;
	vec2 id = vec2(floor(a * many), floor(t) + ring * 7.0);
	vec2 q = vec2(fract(a * many), fract(t));
	float across = r * TAU / many, up = (r1 - r0) / bands;
	float lead = smoothstep(0.004, 0.009, min(min(q.x, 1.0 - q.x) * across, min(q.y, 1.0 - q.y) * up));
	float pick = hash(id + 3.0);
	vec3 c = pick < 0.30 ? red : pick < 0.62 ? pale * 0.8 : cold;
	c *= 0.45 + 0.75 * hash(id + 11.0);
	c *= step(0.10, hash(id + 23.0));                                    // (some are gone, boarded up)
	float dirt = noise(UV * 7.0) * 0.6 + noise(UV * 23.0) * 0.4;
	c *= smoothstep(0.75, 0.30, dirt) * (0.85 + 0.3 * noise(UV * vec2(60.0, 18.0)));
	c *= 0.55 + 0.45 * smoothstep(-1.0, 0.6, UV.y);                    // (the moon is high)
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.4;
	EMISSION = c * lead * lite_;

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
