// Written by tools/comic/writer from res://assets/shaders/city/office_floor.gdshader: don't change it here. (made from: cef80565290bb913b24968a7f5ae367e)
// sheet: st_sheet = city_stone
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// The offices' floors: each department's own, dark and calm (you fight on it). In the court: the firm's sign.
// What the offices' walls, floors and roof share (Afterlife Insurance): which room a spot is in, and its light.
// What VERTIGO's city looks share: chance, soft edges, somebody behind a curtain, a look into a room.
// Everything is drawn in metres. `px` is always how many metres one pixel covers there: edges are that
// soft, and what's smaller than a pixel fades into its average, so nothing shimmers while you run.

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = n2(p) * 0.66 + n2(p * 2.03 + 7.1) * 0.34, k = clamp(fwidth(v) * 0.7, 0.004, 0.2);
	return 0.40 + 0.12 * smoothstep(0.40 - k, 0.40 + k, v) + 0.12 * smoothstep(0.62 - k, 0.62 + k, v);
}

float sd_box(vec2 p, vec2 half_size, float round_by) {
	vec2 q = abs(p) - half_size + round_by;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_by;
}

float sd_line(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// a window with a round top: half width w, from y = 0 up to h
float sd_arch(vec2 p, float w, float h) {
	p.y -= h - w;
	return p.y > 0.0 ? length(p) - w : max(abs(p.x) - w, -p.y - (h - w));
}

// how much of the pixel is inside (d < 0)
float in_it(float d, float px) {
	return clamp(0.5 - d / max(px, 1e-4), 0.0, 1.0);
}

float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

// Somebody, 1 high, standing at 0: how far p is from their shadow. who = which of them (0..1).
float somebody(vec2 p, float who, float t) {
	float k = floor(who * 7.0);
	float beat = t * (3.0 + who * 2.5) + who * 40.0;
	float s = sin(beat);
	float c = cos(beat * 0.5);
	if (k < 2.0) {   // dancing
		vec2 hip = vec2(0.05 * s, 0.45);
		vec2 neck = hip + vec2(-0.04 * s, 0.30);
		float d = sd_line(p, hip, neck) - 0.075;
		d = melt(d, length(p - neck - vec2(0.02 * s, 0.14)) - 0.085, 0.03);
		d = melt(d, sd_line(p, hip, vec2(-0.10, 0.0)) - 0.035, 0.04);
		d = melt(d, sd_line(p, hip, vec2(0.11, 0.04 * max(s, 0.0))) - 0.035, 0.04);
		d = melt(d, sd_line(p, neck, neck + vec2(-0.20, 0.12 + 0.12 * s)) - 0.027, 0.03);
		return melt(d, sd_line(p, neck, neck + vec2(0.20, 0.12 - 0.12 * s)) - 0.027, 0.03);
	}
	if (k < 3.0) {   // too many arms
		float d = sd_box(p - vec2(0.0, 0.40), vec2(0.10, 0.38), 0.10);
		d = melt(d, length(p - vec2(0.0, 0.86)) - 0.10, 0.03);
		for (int i = 0; i < 4; i++) {
			float y = 0.36 + float(i) * 0.11;
			float w = sin(beat + float(i) * 1.3) * 0.12;
			d = melt(d, sd_line(p, vec2(0.0, y), vec2(-0.27, y + w)) - 0.02, 0.03);
			d = melt(d, sd_line(p, vec2(0.0, y), vec2(0.27, y - w)) - 0.02, 0.03);
		}
		return d;
	}
	if (k < 4.0) {   // two heads, not agreeing
		float d = sd_box(p - vec2(0.0, 0.34), vec2(0.15, 0.32), 0.12);
		vec2 a = vec2(-0.13 + 0.03 * s, 0.82 + 0.02 * c);
		vec2 b = vec2(0.13 + 0.03 * s, 0.82 - 0.02 * c);
		d = melt(d, sd_line(p, vec2(0.0, 0.6), a) - 0.035, 0.05);
		d = melt(d, sd_line(p, vec2(0.0, 0.6), b) - 0.035, 0.05);
		d = min(d, min(length(p - a) - 0.085, length(p - b) - 0.095));
		return melt(d, sd_line(p, vec2(0.1, 0.5), vec2(0.30, 0.62 + 0.10 * s)) - 0.025, 0.03);
	}
	if (k < 5.0) {   // a bag of tentacles with one big head
		float d = length((p - vec2(0.0, 0.66)) * vec2(1.0, 0.85)) - 0.24;
		for (int i = 0; i < 5; i++) {
			float x = (float(i) - 2.0) * 0.10;
			float sway = sin(p.y * 9.0 + beat + float(i) * 1.7) * 0.05 * (1.0 - p.y);
			d = melt(d, max(abs(p.x - x - sway) - 0.028, max(p.y - 0.6, -p.y)), 0.06);
		}
		return d;
	}
	if (k < 6.0) {   // hammering on the wall
		float hit = abs(fract(beat * 0.16) * 2.0 - 1.0);
		hit = hit * hit;
		float d = sd_line(p, vec2(-0.04, 0.45), vec2(0.0, 0.76)) - 0.085;
		d = melt(d, length(p - vec2(0.02, 0.91)) - 0.085, 0.02);
		d = melt(d, min(sd_line(p, vec2(-0.04, 0.45), vec2(-0.13, 0.0)), sd_line(p, vec2(-0.04, 0.45), vec2(0.09, 0.0))) - 0.038, 0.04);
		vec2 hand = mix(vec2(0.30, 0.72), vec2(0.10, 1.02), hit);
		d = melt(d, sd_line(p, vec2(0.0, 0.73), hand) - 0.028, 0.03);
		vec2 way = normalize(mix(vec2(0.9, 0.3), vec2(-0.2, 1.0), hit));
		d = min(d, sd_line(p, hand, hand + way * 0.16) - 0.012);
		vec2 q = p - hand - way * 0.16;
		return min(d, sd_box(vec2(dot(q, way), dot(q, vec2(-way.y, way.x))), vec2(0.03, 0.07), 0.01));
	}
	// a very long neck, looking about
	float d = length((p - vec2(0.0, 0.20)) * vec2(0.8, 1.0)) - 0.19;
	vec2 head = vec2(0.22 * c, 0.86 + 0.03 * s);
	vec2 mid = vec2(-0.10 * c, 0.58);
	d = melt(d, min(sd_line(p, vec2(0.0, 0.3), mid), sd_line(p, mid, head)) - 0.032, 0.05);
	d = melt(d, length((p - head) * vec2(0.8, 1.2)) - 0.075, 0.03);
	return min(d, sd_line(p, head, head + vec2(0.03, 0.13)) - 0.008);
}

// A curtained window's light: p = metres from the middle of its bottom edge, wide and high as said.
vec3 curtain(vec2 p, vec2 size, vec3 light, float chance, float t, float px) {
	float folds = 0.5 + 0.5 * sin(p.x * 31.0 / size.x + 3.0 * n2(vec2(p.x * 4.0, chance * 50.0)) + 0.6 * sin(p.y * 1.5));
	float gap = abs(p.x + size.x * (chance - 0.5) * 0.3);   // where the two halves meet
	float open = smoothstep(0.02 + 0.06 * chance, 0.0, gap - 0.02) * 0.5;
	float bulb = exp(-dot(p - vec2(0.0, size.y * 0.72), p - vec2(0.0, size.y * 0.72)) / (size.y * size.y * 0.35));
	vec3 c = light * (0.42 + 0.22 * folds + 0.75 * bulb + open);
	float walk = sin(t * 0.23 + chance * 60.0) * size.x * 0.26;
	float tall = size.y * 0.86;
	float d = somebody(vec2(p.x - walk, p.y) / tall, fract(chance * 7.31), t) * tall;
	float soft = max(px, size.y * 0.025);
	float shadow = clamp(0.5 - d / soft, 0.0, 1.0) * step(0.22, fract(chance * 13.7));   // (some are empty)
	return c * (1.0 - 0.88 * shadow);
}

// Looking through a pane into a box of a room: p = where on the pane (0..room), look = the way you look
// (z = into the wall). How far until a wall; `at` = where on it; `side` = which (0 walls, 1 floor or ceiling, 2 back).
float room_hit(vec2 p, vec3 look, vec3 room, out vec3 at, out float side) {
	look += vec3(1e-4);
	vec3 far = (step(vec3(0.0), look) * room - vec3(p, 0.0)) / look;
	float d = min(far.z, min(far.x, far.y));
	side = d == far.z ? 2.0 : (d == far.y ? 1.0 : 0.0);
	at = vec3(p, 0.0) + look * d;
	return d;
}

// the surface tilted by a height (metres) that's known three times: here, a step along u, a step along v
vec3 tilted(vec3 n, vec3 u, vec3 v, float h, float hu, float hv, float stp) {
	return normalize(n - u * (hu - h) / stp - v * (hv - h) / stp);
}


const vec3 LAMP[8] = {
	vec3(0.50, 0.82, 0.08),    // 0 the archive
	vec3(1.00, 0.24, 0.46),    // 1 the break room
	vec3(0.06, 0.66, 0.95),    // 2 I.T.
	vec3(1.00, 0.42, 0.05),    // 3 accounting
	vec3(1.00, 0.62, 0.20),    // 4 the court
	vec3(0.42, 0.50, 0.30),    // 5 the meeting
	vec3(0.95, 0.66, 0.08),    // 6 human resources
	vec3(1.00, 0.50, 0.10)};   // 7 outside
const vec3 EDGE = vec3(0.04, 0.90, 0.50);   // where you can go: doors, vents, edges

int room_of(vec2 q) {
	if (abs(q.y) > 16.6 || q.x < -84.6 || q.x > -27.4) {
		return 7;
	}
	int south = q.y > 0.0 ? 1 : 0;
	return q.x < -70.0 ? south : (q.x < -56.0 ? 2 + south : (q.x < -42.0 ? 4 : 5 + south));
}

// a skull about half a metre wide; dark = its eyes, nose and teeth
float skull(vec2 q, out float dark) {
	float d = length(q * vec2(1.0, 1.08) - vec2(0.0, 0.05)) - 0.25;
	d = melt(d, sd_box(q + vec2(0.0, 0.17), vec2(0.13, 0.12), 0.04), 0.05);
	float eyes = length((vec2(abs(q.x), q.y) - vec2(0.105, 0.02)) * vec2(1.0, 1.1)) - 0.066;
	float nose = max(abs(q.x) - 0.035 + (q.y + 0.09) * 0.4, abs(q.y + 0.10) - 0.035);
	float teeth = max(abs(fract(q.x / 0.065) - 0.5) * 0.065 - 0.008, max(abs(q.x) - 0.11, abs(q.y + 0.23) - 0.05));
	dark = min(min(eyes, nose), teeth);
	return d;
}


uniform float brightness : hint_range(0.0, 4.0) = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}

// a skull under an umbrella, 6 m wide
float firm(vec2 g) {
	float ring = min(abs(length(g) - 3.2) - 0.10, abs(length(g) - 2.9) - 0.04);
	float dome = max(length(g - vec2(0.0, 0.3)) - 2.2, 0.55 + 0.22 * abs(sin(g.x * 2.15)) - g.y);
	float bow = 0.75 * sqrt(max(0.0, 1.0 - (g.y - 0.3) * (g.y - 0.3) / 4.84));
	float rib = min(abs(abs(g.x) - bow) - 0.03, abs(g.x) - 0.03);
	float stick = max(abs(g.x) - 0.06, abs(g.y - 0.3) - 0.6);
	float dark = 0.0;
	float head = skull((g + vec2(0.0, 1.15)) / 3.2, dark) * 3.2;
	return min(min(ring, max(dome, -rib)), min(stick, max(head, -dark * 3.2)));
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = at.xz;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	int room = room_of(p);
	vec3 lamp = LAMP[room];
	float dirt = fbm(p * 0.8);
	vec3 c = vec3(0.04);
	vec3 shine = vec3(0.0);
	float rough = 0.75;
	if (room == 0) {          // boards, and paper everywhere
		float plank = floor(p.x / 0.5);
		vec2 s = vec2(p.x / 0.5, p.y / 2.0 + 0.5 * mod(plank, 2.0));
		vec2 b = 0.5 - abs(fract(s) - 0.5);
		c = vec3(0.070, 0.058, 0.030) * (0.7 + 0.5 * h1(floor(s)));
		c *= 0.5 + 0.5 * smoothstep(0.0, 0.03 + px, min(b.x * 0.5, b.y * 2.0));
		for (int i = 0; i < 2; i++) {
			vec2 t = p / 1.3 + float(i) * vec2(0.37, 0.61);
			vec2 id = floor(t) + float(i) * 31.0;
			vec2 q = (fract(t) - 0.5) * 1.3 - (h2(id) - 0.5) * 0.5;
			float a = h1(id + 2.0) * 6.0;
			q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * q;
			float sheet = sd_box(q, vec2(0.15, 0.21), 0.0);
			float line = max(abs(fract(q.y / 0.06) - 0.5) * 0.06 - 0.010, abs(q.x) - 0.10);
			c = mix(c, mix(vec3(0.26, 0.24, 0.16), vec3(0.07), in_it(line, px)), in_it(sheet, px) * step(0.55, h1(id + 9.0)));
		}
	} else if (room == 1) {   // padded too
		vec2 r = vec2(p.x + p.y, p.x - p.y) / 1.5;
		vec2 f = abs(fract(r) - 0.5);
		float seam = 0.5 - max(f.x, f.y);
		c = vec3(0.17, 0.055, 0.085) * (0.35 + 0.7 * smoothstep(0.0, 0.22, seam));
		c = mix(c, vec3(0.06, 0.02, 0.03), in_it(length((fract(r + 0.5) - 0.5) * 1.06) - 0.05, px));
	} else if (room == 2) {   // raised tiles, light in the gaps
		vec2 tile = floor(p / 1.2);
		vec2 q = abs(fract(p / 1.2) - 0.5) * 1.2;
		float gap = 0.6 - max(q.x, q.y);
		c = vec3(0.036, 0.045, 0.058) * (0.6 + 0.7 * h1(tile));
		float holes = length((fract(p / 0.15) - 0.5) * 0.15) - 0.035;
		c *= 1.0 - 0.6 * in_it(holes, px) * step(0.6, h1(tile + 5.0)) * clamp(1.0 - px * 12.0, 0.0, 1.0);
		float pulse = smoothstep(0.85, 1.0, sin((p.x + p.y) * 0.5 - TIME * 2.5));
		shine = lamp * in_it(gap - 0.025, px) * (0.12 + 0.35 * pulse);
		rough = 0.55;
	} else if (room == 3) {   // a ledger
		c = vec3(0.028, 0.060, 0.044) * (0.7 + 0.5 * dirt);
		float row = (0.5 - abs(fract(p.y / 0.8) - 0.5)) * 0.8;
		float column = (0.5 - abs(fract((p.x + 63.0) / 3.2) - 0.5)) * 3.2;
		c = mix(c, vec3(0.16, 0.10, 0.035), max(in_it(row - 0.015, px), in_it(abs(column - 0.05) - 0.015, px)) * 0.8);
		vec2 s = vec2(p.x / 0.28, p.y / 0.8);
		float tally = max(abs(fract(s.x) - 0.5) * 0.28 - 0.018, abs(fract(s.y) - 0.5) * 0.8 - 0.24);
		float counted = step(0.55, h1(vec2(floor(s.x / 5.0), floor(s.y)) + 3.0)) * step(mod(floor(s.x), 5.0), 3.5);
		c = mix(c, vec3(0.13, 0.12, 0.08), in_it(tally, px) * counted);
	} else if (room == 4) {   // stone, and the firm in brass
		vec2 q = abs(fract(p / 2.0) - 0.5) * 2.0;
		float odd = mod(floor(p.x / 2.0) + floor(p.y / 2.0), 2.0);
		c = mix(vec3(0.040, 0.046, 0.052), vec3(0.085, 0.078, 0.064), odd) * (0.6 + 0.8 * fbm(p * 1.6 + 3.0 * fbm(p * 0.5)));
		c *= 0.5 + 0.5 * smoothstep(0.0, 0.03 + px, 1.0 - max(q.x, q.y));
		vec2 g = vec2(p.x + 49.0, abs(p.y) - 9.5);         // one by each door, read as you come in
		g.x *= sign(p.y);
		g.y = -g.y;
		float inlay = in_it(firm(g), px) * (0.65 + 0.35 * smoothstep(0.35, 0.6, fbm(p * 2.5)));
		c = mix(c, vec3(0.40, 0.24, 0.07), inlay);
		shine = lamp * inlay * 0.06;
		rough = 0.6;
	} else if (room == 5) {   // the carpet from a hotel you shouldn't stay in
		vec2 r = vec2(1.0, 1.7320508);
		vec2 s = p / 1.5;
		vec2 a = mod(s, r) - r * 0.5;
		vec2 b = mod(s - r * 0.5, r) - r * 0.5;
		vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
		float hex = 0.5 - max(g.x, dot(g, vec2(0.5, 0.8660254)));
		c = mix(vec3(0.018, 0.060, 0.042), vec3(0.100, 0.052, 0.016), in_it(0.12 - hex, px));
		c = mix(c, vec3(0.020, 0.026, 0.022), in_it(abs(hex - 0.20) - 0.04, px));
		c = mix(c, vec3(0.10, 0.085, 0.03), in_it(0.40 - hex, px));
		c *= 0.7 + 0.5 * dirt;
	} else {                  // rubber, arrows: this way to the next stamp
		c = vec3(0.050, 0.044, 0.026) * (0.7 + 0.5 * dirt);
		c *= 0.8 + 0.3 * step(0.05, abs(fract(p.x / 0.4) - 0.5) * 0.4);
		vec2 q = vec2(fract(p.x / 3.0) * 3.0 - 1.5, abs(fract(p.y / 3.0) - 0.5) * 3.0);
		float arrow = max(abs(q.x + q.y * 0.9 - 0.3) - 0.14, q.y - 0.7);
		c = mix(c, vec3(0.20, 0.14, 0.025), in_it(arrow, px) * smoothstep(0.3, 0.6, fbm(p * 2.0)));
	}
	ALBEDO = c * (0.75 + 0.45 * dirt);
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine * brightness;

	{
		const vec3 LUM = vec3(0.3, 0.6, 0.1);
		// what shines by itself is paint too, always lit
		float st_lp = dot(ALBEDO, LUM), st_lg = dot(EMISSION, LUM);
		float st_g = st_lg / max(st_lp * 0.45 + st_lg, 0.0005) * smoothstep(0.004, 0.012, st_lg), st_kg = clamp(fwidth(st_g) * 0.7, 0.01, 0.3);
		float st_on = smoothstep(0.5 - st_kg, 0.5 + st_kg, st_g);
		vec3 st_c = mix(ALBEDO + EMISSION * 0.5, EMISSION, st_on);
		float st_l = max(dot(st_c, LUM), 0.0002);
		float st_far = min(fwidth(st_lg) * 0.8, 0.8) * st_on * smoothstep(0.03, 0.08, length(fwidth(st_at)));   // (a thin light from far stays as strong as from near)
		vec3 st_hue = max(mix(vec3(1.0), st_c / st_l, mix(1.18, 0.92, smoothstep(0.25, 0.55, st_l))), 0.0);
		float st_red = smoothstep(2.2, 4.0, st_c.r / max(max(st_c.g, st_c.b), 0.0005)) * (1.0 - st_on);   // (red paint: darker and wine, bright red is only for "dodge")
		st_l = st_l * mix(1.0, 0.62, st_red) + st_far;
		st_hue = mix(st_hue, st_hue * vec3(0.80, 1.0, 1.0) + vec3(0.0, 0.10, 0.22), st_red);
		// flat steps, each a little lighter than the last (never enough for a line between two)
		float st_s = log2(max(sqrt(st_l), 0.03)) / 0.34, st_f = floor(st_s), st_ks = clamp(fwidth(st_s) * 0.7, 0.02, 0.5);
		float st_v = exp2((st_f + smoothstep(0.5 - st_ks, 0.5 + st_ks, st_s - st_f)) * 0.34);
		st_v = mix(st_v * 1.12 + 0.09, clamp(st_v * 1.08, 0.30, 1.0), st_on);
		// the pen
		float st_ink = 0.0;
		st_hatch = 0.5;
		if (true) {
			vec3 st_n3 = normalize(st_way), st_w = abs(st_n3);
			vec2 st_p = (st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? vec2(st_at.z, -st_at.y) : vec2(st_at.x, -st_at.y)) / 8.0;
			vec4 st_t = texture(st_sheet, st_p);
			float st_foot = length(fwidth(st_at)), st_calm = smoothstep(0.016, 0.040, st_foot), st_simple = smoothstep(0.020, 0.075, st_foot);
			float st_k = clamp(fwidth(st_t.r) * 0.8, 0.004, 0.45);
			st_ink = smoothstep(0.5 - st_k, 0.5 + st_k, st_t.r) * (1.0 - st_simple);
			float st_dark = 0.02 + 0.14 * smoothstep(-0.25, -0.7, st_n3.y) + 0.14 * smoothstep(0.1, -0.5, dot(st_n3, vec3(0.45, 0.60, 0.66))) + st_more;
			if (false && st_w.y < 0.62) {   // (a wall: darker at its foot, under its top edge and along its corners)
				st_dark += 0.42 * smoothstep(min(1.5, UV2.y * 0.4), 0.0, UV.y) + 0.26 * smoothstep(0.9, 0.1, UV2.y - UV.y) * step(1.6, UV2.y) + 0.22 * smoothstep(0.7, 0.0, UV2.x * 0.5 - abs(UV.x)) * step(2.0, UV2.x);
			}
			st_dark *= mix(0.25, 1.0, smoothstep(0.62, 0.46, st_v));   // (light paint is a face, a sign, a tooth: hardly a stroke on it)
			float st_kh = clamp(fwidth(st_t.a) * 0.7, 0.02, 0.5);
			st_ink = max(st_ink, (1.0 - smoothstep(st_dark - st_kh, st_dark + st_kh, st_t.a)) * smoothstep(0.04, 0.10, st_dark) * (1.0 - st_calm));
			st_v *= mix(1.0, 0.72, smoothstep(0.12, 0.7, st_dark) * st_calm * (1.0 - st_on));      // (far away: a darker tone instead of strokes)
			float st_kt = clamp(fwidth(st_t.b) * 0.7, 0.01, 0.12), st_kp = clamp(fwidth(st_t.g) * 0.8, 0.004, 0.45);
			st_v *= mix(1.0, mix(0.93, 1.07, smoothstep(0.5 - st_kt, 0.5 + st_kt, st_t.b)), 1.0 - st_on);
			st_v *= mix(1.0, 1.22, smoothstep(0.5 - st_kp, 0.5 + st_kp, st_t.g) * (1.0 - st_simple) * (1.0 - st_on));
			st_ink *= 1.0 - st_on;
			st_hatch = st_t.a;
		}
		float st_left = 1.0 - st_ink;
		vec3 st_out = st_hue * st_v * st_v;
		st_shine = 0.0;
		ALBEDO = st_out * (1.0 - st_on) * st_left * st_left;
		EMISSION = st_out * max(st_on, 0.36 * smoothstep(0.10, 0.16, st_g) * st_left * st_left);   // (light that falls on it from something the game paints there: the lava)
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;
		st_true = normalize(st_n);
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
}


void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.70, 1.30, st_hatch);
}
