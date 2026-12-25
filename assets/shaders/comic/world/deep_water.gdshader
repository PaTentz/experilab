// Written by tools/comic/writer from res://assets/shaders/deep_water.gdshader: don't change it here. (made from: 5ef1c697ffbe9605ddfc691383fcd950)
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

// Black water in a hole that goes down much further than there is room for, and what looks up out of it. The shaft and
// the eye aren't there: they're worked out from where you look in. Its mesh: a flat round (radius `hole`), y = up out of it.
render_mode cull_back, blend_mix, shadows_disabled;
#include "res://assets/shaders/noise3.gdshaderinc"

uniform float hole = 0.775;                                         // the shaft's radius, in the mesh's metres
uniform vec4 wall : source_color = vec4(0.10, 0.17, 0.17, 1.0);      // its stones, just under the water
uniform vec4 white : source_color = vec4(0.50, 0.45, 0.30, 1.0);     // the white of the eye
uniform vec4 iris : source_color = vec4(0.40, 0.27, 0.07, 1.0);
uniform float eye_size = 0.52;                                      // its radius, in metres
uniform float murk : hint_range(0.0, 3.0) = 0.62;                   // how soon the water goes black
uniform float glow : hint_range(0.0, 4.0) = 1.0;                    // how bright what's down there is
instance uniform float deep = 3.4;                                  // how far down the eye is, in metres
instance uniform float shut : hint_range(0.0, 1.0) = 0.0;           // its lids
instance uniform float swell : hint_range(0.0, 1.0) = 0.0;          // the water bulges: something is coming up
instance uniform float edge = 9.0;                                  // a puddle: how far it has spread (9 = the whole round)
instance uniform float shift = 0.0;

varying vec3 at;
varying flat vec3 from;

void vertex() {
	float r = COLOR.r;
	float hump = swell * 0.42 * pow(1.0 - r * r, 2.0);
	VERTEX.y += hump + swell * 0.025 * sin(r * 19.0 - TIME * 17.0) * (1.0 - r);
	NORMAL = normalize(vec3(VERTEX.x * swell * 1.9 * (1.0 - r * r), 1.0, VERTEX.z * swell * 1.9 * (1.0 - r * r)));
	at = VERTEX;
	from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	float r = length(at.xz) / hole;
	if (edge < 8.0) {
		float ang = atan(at.z, at.x);
		if (r > edge * (0.72 + 0.28 * noise3(vec3(cos(ang) * 2.2, sin(ang) * 2.2, shift)))) {
			discard;
		}
	}
	vec3 p = vec3(at.xz * 5.0, TIME * 0.6 + shift);
	float e = 0.08;
	float h = noise3(p) + swell * 0.4 * noise3(p * vec3(3.0, 3.0, 9.0));
	vec2 slope = vec2(noise3(p + vec3(e, 0, 0)) + swell * 0.4 * noise3((p + vec3(e, 0, 0)) * vec3(3.0, 3.0, 9.0)) - h, noise3(p + vec3(0, e, 0)) + swell * 0.4 * noise3((p + vec3(0, e, 0)) * vec3(3.0, 3.0, 9.0)) - h) / e;
	vec3 n = normalize(vec3(-slope.x * 0.10, 1.0, -slope.y * 0.10));
	vec3 ray = normalize(at - from);
	float facing = clamp(dot(-ray, n), 0.0, 1.0);
	vec3 in_way = refract(ray, n, 0.752);
	in_way.y = min(in_way.y, -0.05);

	// the shaft
	vec2 o = at.xz;
	vec2 d = in_way.xz;
	float a = dot(d, d) + 1e-5;
	float b = dot(o, d);
	float t = (-b + sqrt(max(b * b - a * (dot(o, o) - hole * hole), 0.0))) / a;
	vec3 hit = at + in_way * t;
	float row = hit.y * 2.6;
	float turn = atan(hit.z, hit.x) / 6.28318 * 10.0 + floor(row) * 0.5;
	vec2 joint = abs(fract(vec2(turn, row)) - 0.5);
	float stones = smoothstep(0.5, 0.44, joint.x) * smoothstep(0.5, 0.42, joint.y) * (0.4 + 0.9 * hash3(vec3(floor(turn), floor(row), 3.0)));
	stones *= 0.6 + 0.6 * noise3(hit * 9.0);
	vec3 c = wall.rgb * stones * exp(-t * 1.15) * 0.55;

	// the eye: it fills most of the shaft, and it's always on whoever looks in
	vec2 lean = from.xz / max(length(from), 0.1);   // (it leans to the side it can see you from)
	vec3 mid = vec3(sin(TIME * 0.31 + shift) * 0.08 + lean.x * 0.30, -deep, cos(TIME * 0.23 + shift) * 0.08 + lean.y * 0.30);
	vec3 oc = at - mid;
	float bb = dot(oc, in_way);
	float disc = bb * bb - dot(oc, oc) + eye_size * eye_size;
	if (disc > 0.0) {
		float te = -bb - sqrt(disc);
		if (te > 0.0 && te < t + 0.35) {
			vec3 q = (at + in_way * te - mid) / eye_size;
			vec3 f = normalize(from - mid);
			f = normalize(vec3(f.x * 0.75, max(f.y, 0.4), f.z * 0.75));
			vec3 s = normalize(cross(f, vec3(0.0, 0.0, 1.0)));
			vec3 u = cross(s, f);
			vec2 w = vec2(dot(q, s), dot(q, u));
			float rr = length(w);
			float an = atan(w.y, w.x);
			vec2 vw = w * 9.0 + 1.6 * vec2(noise3(q * 7.0), noise3(q * 7.0 + 5.0));
			float v1 = 1.0 - smoothstep(0.0, 0.11, abs(noise3(vec3(vw, 2.0)) - 0.5));
			float v2 = 1.0 - smoothstep(0.0, 0.14, abs(noise3(vec3(vw * 2.3, 8.0)) - 0.5));
			float veins = clamp(v1 + v2 * 0.6, 0.0, 1.0) * smoothstep(0.5, 0.95, rr);
			vec3 ball = white.rgb * (0.55 + 0.6 * noise3(q * 3.5)) * mix(vec3(1.0), vec3(0.75, 0.42, 0.30), smoothstep(0.62, 1.0, rr));
			ball = mix(ball, vec3(0.20, 0.02, 0.015), veins * 0.8);
			float ring = smoothstep(0.60, 0.55, rr);
			float fan_ = noise3(vec3(cos(an) * 14.0, sin(an) * 14.0, rr * 2.0)) * 0.65 + noise3(vec3(cos(an) * 31.0, sin(an) * 31.0, rr * 4.0)) * 0.35;
			vec3 ir = iris.rgb * (0.15 + 1.5 * fan_ * fan_) * smoothstep(0.60, 0.40, rr) * mix(1.0, 1.5, smoothstep(0.5, 0.3, rr));
			ball = mix(ball, ir, ring);
			float wide = mix(0.15, 0.24, smoothstep(2.6, 1.0, deep));
			float pupil = smoothstep(0.03, -0.03, max(abs(w.y) - wide * (1.0 - pow(abs(w.x) / 0.50, 3.0)), abs(w.x) - 0.48));   // (a bar, like a goat's)
			ball = mix(ball, vec3(0.0), pupil);
			float lid = mix(0.92, -0.04, shut) - 0.22 * w.x * w.x;
			float skin = smoothstep(-0.02, 0.03, abs(w.y) - lid);
			ball = mix(ball, vec3(0.05, 0.07, 0.065) * (0.6 + 0.8 * noise3(q * 8.0)), skin);
			ball *= 0.12 + 0.88 * clamp(dot(q, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
			c = mix(c, ball * 1.5, 1.0) * exp(-te * murk);
		}
	}
	float mirror = pow(1.0 - facing, 4.0);
	ALBEDO = vec3(0.002, 0.004, 0.004);
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * normalize(n + vec3(0.0)), 0.0)).xyz + (NORMAL - normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * vec3(0, 1, 0), 0.0)).xyz)));
	EMISSION = c * glow * (1.0 - mirror * 0.8) + vec3(0.05, 0.09, 0.09) * mirror * 0.3;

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
