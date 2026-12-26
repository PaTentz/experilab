// Written by tools/comic/writer from res://assets/shaders/hide.gdshader: don't change it here. (made from: c467c6fa2858258ed35edc9156a92ce0)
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

// An empty skin (tools/bodies/hide.js): it waves as it flies, folds shut round what it catches, lies
// crumpled on the floor. Baked in: UV = where on the skin (metres, x across, y from head to tail);
// colour r = how far inside its torn edge (0.5 = the edge), g and b = blotches.
render_mode cull_disabled, blend_mix;
#include "res://assets/shaders/noise2.gdshaderinc"

uniform vec4 skin : source_color = vec4(0.46, 0.33, 0.25, 1.0);
uniform vec4 old_skin : source_color = vec4(0.17, 0.10, 0.075, 1.0);   // its blotches, its edges
uniform vec4 raw : source_color = vec4(0.36, 0.028, 0.025, 1.0);       // the inside of it
uniform vec4 blood : source_color = vec4(0.12, 0.004, 0.006, 1.0);
uniform float rim : hint_range(0.0, 2.0) = 0.4;
uniform bool whole = false;                  // claws and teeth: no torn edge, bone
instance uniform float shift = 0.0;
instance uniform float wave = 1.0;           // how much it waves
instance uniform float wrap = 0.0;           // 0 = spread, 1 = folded shut toward its inside
instance uniform float flop = 0.0;           // 1 = lying crumpled

varying vec3 at;

vec3 bend(vec3 p, float t) {
	float side = abs(p.x);
	float out_ = smoothstep(0.1, 1.5, side);
	float tail = smoothstep(-0.9, 1.6, p.z);
	float fly = wave * (1.0 - wrap * 0.8) * (1.0 - flop);
	fly *= mix(0.3, 1.0, smoothstep(-1.1, -0.4, p.z));   // (its face keeps still)
	p.y += fly * (sin(p.z * 2.6 - t * 7.0) * mix(0.05, 0.24, tail) + sin(t * 6.0 - side * 2.2) * 0.34 * out_ + sin(p.z * 8.0 - t * 13.0 + side * 5.0) * 0.035);
	p.y += flop * ((noise(p.xz * 2.3 + shift) - 0.35) * 0.34 + (noise(p.xz * 6.0 + shift) - 0.5) * 0.10 + sin(t * 17.0 + side * 6.0) * 0.015);
	p.xz *= 1.0 - flop * 0.16;
	float k = wrap * 1.5 + 0.0001;
	float a = p.x * k;
	p = vec3(sin(a) / k + sin(a) * p.y, (cos(a) - 1.0) / k + cos(a) * p.y, p.z);
	float kz = wrap * 0.55 + 0.0001;
	float b = p.z * kz;
	return vec3(p.x, (cos(b) - 1.0) / kz + cos(b) * p.y, sin(b) / kz + sin(b) * p.y);
}

void vertex() {
	float t = TIME + shift;
	at = VERTEX + shift;
	vec3 n = NORMAL;
	vec3 x = normalize(cross(vec3(0.0, 0.0, 1.0), n) + vec3(1e-5));
	vec3 z = cross(n, x);
	vec3 p = bend(VERTEX, t);
	vec3 dx = bend(VERTEX + x * 0.03, t) - p;
	vec3 dz = bend(VERTEX + z * 0.03, t) - p;
	vec3 m = normalize(cross(dz, dx));
	NORMAL = dot(m, n) < -0.9 && wrap < 0.1 ? -m : m;
	VERTEX = p;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	float big = noise(UV * 7.0 + shift);
	float small = noise(UV * 31.0 + shift);
	float fine = noise(UV * 120.0);
	if (!whole && COLOR.r < 0.5 + (small - 0.5) * 0.30) {
		discard;
	}
	float edge = whole ? 0.0 : smoothstep(0.95, 0.5, COLOR.r);
	bool in_side = !FRONT_FACING;
	vec3 c;
	float height;
	if (whole) {
		c = mix(vec3(0.62, 0.52, 0.36), blood.rgb, smoothstep(0.5, 0.8, small) * 0.7);
		height = small * 0.002;
	} else if (in_side) {   // raw, with veins
		float vein = smoothstep(0.07, 0.0, abs(noise(UV * 5.0 + noise(UV * 11.0) * 0.8 + 3.0) - 0.5));
		float vein2 = smoothstep(0.05, 0.0, abs(noise(UV * 13.0 + 7.0) - 0.5));
		c = mix(raw.rgb * 0.45, raw.rgb * 1.15, big * 0.6 + small * 0.4);
		c = mix(c, vec3(0.55, 0.34, 0.27), smoothstep(0.45, 0.95, noise(UV * 9.0 + 20.0)) * 0.30);
		c = mix(c, blood.rgb, max(vein, vein2 * 0.6) * 0.85);
		height = big * 0.006 + small * 0.004 + vein * 0.004;
	} else {   // outside: old skin, bristles
		float hair = noise(vec2(UV.x * 150.0 + small * 4.0, UV.y * 22.0));
		c = mix(skin.rgb, old_skin.rgb, clamp(smoothstep(0.35, 0.75, big * 0.6 + COLOR.g * 0.4) + edge, 0.0, 1.0));
		c *= 0.65 + 0.5 * hair;
		c = mix(c, blood.rgb * 1.6, smoothstep(0.66, 0.95, noise(UV * 4.0 + 12.0)) * 0.6);
		height = hair * 0.005 + small * 0.004;
	}
	c = mix(c, blood.rgb, edge * 0.75);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	vec3 n = normalize(abs(det) * NORMAL - g);
	NORMAL = mix(NORMAL, n, step(1e-12, abs(det)));
	ALBEDO = c;
	ROUGHNESS = in_side ? 0.28 : 0.72;
	SPECULAR = 0.5;
	BACKLIGHT = raw.rgb * 0.35;   // (light comes through it, red)
	float e = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.5, 0.08, 0.05) * e * rim * 0.5;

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
