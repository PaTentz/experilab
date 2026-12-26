// Written by tools/comic/writer from res://assets/shaders/worn_metal.gdshader: don't change it here. (made from: 1b948efc003bc5c151e9d45051177486)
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

// Iron, brass, leather, bone that was used for years: what weapons and the things in dark places are made of.
// It stays on the thing as it moves (its own space, not the world's). Vertex colour: red = how worn (its edges), green = light that reaches it.
#include "res://assets/shaders/triplanar.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform vec4 colour : source_color = vec4(0.085, 0.085, 0.095, 1.0);
uniform vec4 colour_b : source_color = vec4(0.05, 0.045, 0.045, 1.0);   // the other one, in blotches (rust, old oil)
uniform vec4 worn : source_color = vec4(0.55, 0.53, 0.50, 1.0);         // where it's rubbed bare
uniform float worn_amount : hint_range(0.0, 1.0) = 0.75;
uniform float metal : hint_range(0.0, 1.0) = 0.9;
uniform float rough : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.5;
uniform float size : hint_range(0.02, 4.0) = 0.35;                      // metres one picture covers
uniform vec4 grime : source_color = vec4(0.09, 0.006, 0.006, 1.0);      // what's dried on it
uniform float grime_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec4 inner : source_color = vec4(1.0, 0.10, 0.03, 1.0);         // light from something burning inside it (blue = where it falls)
uniform float red_hot : hint_range(0.0, 12.0) = 0.0;                     // above 0: inner_light (0 to 1) heats the metal itself, dark red, orange, nearly yellow where blue is most; this bright
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);   // (one mesh's own colour for it now; alpha 0 = Inner)

varying vec3 at;
varying vec3 way;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	way = NORMAL;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

// How bare it is there. a, b: the picture, big and small.
float bare_at(vec4 a, vec4 b, float edge) {
	float bare = smoothstep(0.45, 0.75, edge * 0.75 + (a.g - 0.5) * 0.9 + (b.g - 0.5) * 0.4) * worn_amount;
	return max(bare, smoothstep(0.80, 0.90, b.g) * worn_amount * 0.5);   // (scratches on the flat)
}

void fragment() {
	vec3 st_n = NORMAL;

	vec3 w = pow(abs(normalize(way)), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 p = at / size;
	vec4 a;
	vec4 b;
	vec4 bumps;
	float bare;
	float bare_light;   // (the light on it, in every dot of the screen)
	float shade = 1.0;
	if (pixel_look) {   // (no bump finer than a pixel; the colours in pixels)
		float blur = max(log2(float(textureSize(stone_normal, 0).x) / size / 90.0) + 1.0, 0.0);
		bare_light = bare_at(tri_blurred(stone, p, w, blur), tri_blurred(stone, p * 3.1 + 0.4, w, blur), COLOR.r);
		bumps = tri_blurred(stone_normal, p, w, blur);
		float many = pixels_here(dFdx(at), dFdy(at), 90.0);
		blur = 1.5 + log2(90.0 / many);
		vec3 in_pixels = pixel_middle(at, many) / size;
		a = tri_blurred(stone, in_pixels, w, blur);
		b = tri_blurred(stone, in_pixels * 3.1 + 0.4, w, blur);
		bare = bare_at(a, b, COLOR.r);
		shade = pixel_shade(at, many, 0.4);
	} else {
		a = tri(stone, p, w);
		b = tri(stone, p * 3.1 + 0.4, w);
		bumps = tri(stone_normal, p, w);
		bare = bare_at(a, b, COLOR.r);
		bare_light = bare;
	}
	float dried = smoothstep(0.60, 0.72, a.r * 0.7 + b.r * 0.3 + (grime_amount - 0.5) * 0.5) * step(0.01, grime_amount);
	vec3 c = mix(colour.rgb, colour_b.rgb, smoothstep(0.38, 0.62, a.r)) * (0.75 + 0.5 * b.g);
	c = mix(c, worn.rgb, bare);
	c = mix(c, grime.rgb, dried * (1.0 - bare * 0.6));
	if (pixel_look) {
		c = fewer_shades(c, 14.0) * shade;
	}
	vec3 n = (bumps.xyz * 2.0 - 1.0) * bump * (1.0 - bare_light * 0.6);
	vec3 bent = normalize(way) + w.x * vec3(0.0, n.y, n.x) + w.y * vec3(n.x, 0.0, n.y) + w.z * vec3(n.x, n.y, 0.0);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = c * mix(0.03, 1.0, pow(max(COLOR.g, 0.0), 0.6));   // (smoothed edges read a little past the triangle: below 0 it would be no number at all, and the glow spreads that)
	EMISSION = mix(inner.rgb, inner_now.rgb, inner_now.a) * (c * 5.0 + 0.04) * COLOR.b * inner_light;
	if (red_hot > 0.0) {
		float t = inner_light * (0.22 + 0.95 * COLOR.b) + (b.g - 0.5) * 0.10 * inner_light;
		EMISSION = red_hot * vec3(pow(smoothstep(0.28, 0.95, t), 1.6), 0.42 * pow(smoothstep(0.50, 1.10, t), 1.7), 0.12 * pow(smoothstep(0.80, 1.15, t), 2.0));
	}
	AO = mix(0.35, 1.0, COLOR.g);
	METALLIC = metal * (1.0 - dried * 0.8);
	ROUGHNESS = clamp(mix(rough + (b.g - 0.5) * 0.35, 0.30, bare) - dried * 0.1, 0.05, 1.0);
	SPECULAR = 0.5 * smoothstep(0.0, 0.5, COLOR.g);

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
