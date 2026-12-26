// Written by tools/comic/writer from res://assets/shaders/city/dig_things.gdshader: don't change it here. (made from: 724409b93906b7b5303ee667e7ca2e3d)
// sheet: st_sheet = city_wood
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// The dig's smaller pieces: 0 = crates on top of each other (somebody's in there), 1 = the diggers' toilet, occupied,
// 2 = the planks down into the hole.
// What the museum in the dig shares: the earth it's dug in, bones, skulls, what grows down there.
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


const vec3 EDGE = vec3(0.04, 0.90, 0.50);
const vec3 BONE = vec3(0.56, 0.48, 0.31);

// the ground, cut through: layers, stones
vec3 earth(vec2 p, float px) {
	float s = (p.y + 0.45 * sin(p.x * 0.17 + 1.0) + 1.1 * (n2(vec2(p.x * 0.22, p.y * 0.3)) - 0.5)) / 1.15;
	float a = h1(vec2(floor(s), 7.0));
	vec3 c = a < 0.22 ? vec3(0.085, 0.046, 0.028) : (a < 0.45 ? vec3(0.130, 0.066, 0.026) : (a < 0.65 ? vec3(0.036, 0.052, 0.054)
		: (a < 0.85 ? vec3(0.150, 0.092, 0.040) : vec3(0.060, 0.034, 0.040))));
	c *= 0.5 + 0.9 * fbm(p * vec2(0.9, 1.7));
	c *= 1.0 - 0.45 * smoothstep(0.10 + px, 0.0, fract(s));
	vec2 cell = p / 0.62;
	vec2 id = floor(cell);
	vec2 q = (fract(cell) - 0.5 - (h2(id) - 0.5) * 0.4) * 0.62;
	float stone = length(q * vec2(0.8, 1.25)) - 0.05 - 0.13 * h1(id + 5.0);
	c = mix(c, c * 1.5 + vec3(0.012), in_it(stone, max(px, 0.01)) * step(0.62, h1(id + 9.0)) * clamp(1.2 - px * 3.0, 0.0, 1.0));
	return c;
}

// little caps that glow, in patches
vec3 fungi(vec2 p, float px) {
	float patch = smoothstep(0.64, 0.74, n2(p * 0.33 + 9.0));
	vec2 cell = p / 0.46;
	vec2 id = floor(cell);
	vec2 q = (fract(cell) - 0.5 - (h2(id + 3.0) - 0.5) * 0.35) * 0.46;
	float r = 0.05 + 0.09 * h1(id + 21.0);
	float cap = max(length(q) - r, -q.y - r * 0.15);
	float stem = max(abs(q.x) - r * 0.22, max(q.y, -q.y - r * 1.2));
	vec3 hue = h1(id + 2.0) < 0.7 ? vec3(0.03, 0.42, 0.72) : vec3(0.50, 0.62, 0.05);
	float on = patch * step(0.35, h1(id + 14.0));
	return hue * on * (in_it(cap, px) * (0.75 + 0.25 * sin(TIME * 1.3 + p.x)) + 0.25 * in_it(stem, px) + 0.12 * smoothstep(0.17, 0.0, length(q)));
}

float bone(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float k = abs(2.0 * h - 1.0);
	return length(pa - ba * h) - r * (0.62 + 0.75 * k * k * k * k * k * k);
}

// a skull looking at you, 1 from its middle to its crown; holes: its eyes, nose and the gaps between its teeth
float skull_at(vec2 p, out float eyes, out float holes) {
	vec2 m = vec2(abs(p.x), p.y);
	float d = melt(length(p - vec2(0.0, 0.18)) - 0.95, sd_box(p - vec2(0.0, -0.80), vec2(0.50, 0.42), 0.14), 0.35);
	eyes = length((m - vec2(0.40, 0.08)) * vec2(1.0, 1.1)) - 0.27;
	holes = max(abs(p.x) - 0.11 - 0.35 * (-0.28 - p.y), max(p.y + 0.22, -0.46 - p.y));
	holes = min(holes, max(abs(p.y + 0.82) - 0.022, m.x - 0.42));
	holes = min(holes, max(abs(fract(p.x / 0.17) - 0.5) * 0.17 - 0.014, max(abs(p.y + 0.82) - 0.20, m.x - 0.40)));
	return d;
}

// the light of a skull's eyes: it looks where you are (turn: which way that is, -1..1)
float spark(vec2 p, vec2 turn) {
	return max(smoothstep(0.10, 0.05, length(p - vec2(0.40, 0.08) - turn * 0.13)), smoothstep(0.10, 0.05, length(p - vec2(-0.40, 0.08) - turn * 0.13)));
}

// how a bone that's that far inside its edge looks
vec3 bone_look(float d, vec2 p, float thick) {
	return BONE * (0.42 + 0.68 * smoothstep(0.0, thick, -d)) * (0.72 + 0.5 * fbm(p * 2.2));
}


uniform int kind = 0;

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}

vec3 wood(vec2 p, float board, float px) {
	float i = floor(p.y / board);
	vec3 c = mix(vec3(0.17, 0.092, 0.036), vec3(0.10, 0.052, 0.024), h1(vec2(i, 3.0))) * (0.5 + 0.8 * n2(vec2(p.x * 1.6 + i * 9.0, p.y * 24.0)));
	float gap = min(fract(p.y / board), 1.0 - fract(p.y / board)) * board;
	return c * (0.25 + 0.75 * smoothstep(0.0, 0.022 + px, gap));
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	int side = int(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	vec3 c;
	vec3 shine = vec3(0.0);
	vec2 e = UV2 * 0.5 - abs(p);
	float rim = in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px);
	vec3 to_you = normalize(CAMERA_POSITION_WORLD - at);
	vec2 turn = vec2(dot(to_you, cross(vec3(0, 1, 0), out_of)), to_you.y);
	if (kind == 2) {
		c = side > 3 ? (UV2.x > UV2.y ? wood(p.yx, 0.55, px) : wood(p, 0.55, px)) : vec3(0.06, 0.034, 0.018);
		shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
	} else if (kind == 0) {
		if (side > 3) {
			c = wood(p, 0.30, px);
			shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
		} else {
			float tall = UV2.y / floor(UV2.y / 1.95);      // how high one crate is
			float i = floor(p.y / tall);
			float a = h1(vec2(i + at.y * 0.0, float(side) + UV2.y));
			float lean = (h1(vec2(i, UV2.y)) - 0.5) * 0.22;
			vec2 q = vec2(p.x - lean, (fract(p.y / tall) - 0.5) * tall);
			vec2 half_size = vec2(1.36, tall * 0.5 - 0.01);
			float box = sd_box(q, half_size, 0.01);
			c = wood(q + vec2(0.0, i * 3.0), 0.26, px);
			// a gap between two boards, and who's behind it
			float slit = sd_box(q - vec2(0.0, 0.13), vec2(1.0, 0.085), 0.01);
			if (a > 0.35) {
				vec3 dark = vec3(0.008);
				vec2 m = vec2(abs(q.x - 0.25 * sin(TIME * 0.4 + a * 30.0)) - 0.17, q.y - 0.13);
				float blink = step(0.05, abs(fract(TIME * 0.17 + a * 7.0) - 0.5));
				float ball = length(m * vec2(1.0, mix(8.0, 1.0, blink))) - 0.085;
				float pupil = length(m - turn * 0.05) - 0.034;
				vec3 eye = vec3(0.75, 0.62, 0.20) * in_it(ball, soft) * (1.0 - in_it(pupil, soft));
				float is_slit = in_it(slit, soft);
				c = mix(c, dark, is_slit);
				shine += eye * 0.8 * is_slit;
			}
			// the frame, nailed on
			float frame = -box - 0.16;
			float brace = abs((q.x * half_size.y * (a < 0.5 ? 1.0 : -1.0) - q.y * half_size.x)) / length(half_size) - 0.11;
			float is_frame = max(in_it(frame, soft), in_it(brace, soft) * step(0.75, a));
			vec3 f = vec3(0.21, 0.12, 0.050) * (0.55 + 0.6 * n2(vec2(q.x * 3.0, q.y * 3.0) + i)) * (1.0 - 0.8 * in_it(length(abs(q) - half_size + 0.08) - 0.028, soft));
			c = mix(c, f, is_frame);
			shine *= 1.0 - is_frame;
			c *= 1.0 - 0.45 * smoothstep(0.10, 0.0, abs(frame)) * (1.0 - is_frame);
			c = mix(vec3(0.010), c, in_it(box, soft));
			shine *= in_it(box, soft);
			shine = mix(shine, EDGE * 1.1, in_it(abs(UV2.y - p.y - 0.10) - 0.045, px));
		}
	} else {
		vec3 plastic = vec3(0.025, 0.21, 0.25);
		if (side > 3) {
			c = vec3(0.30, 0.31, 0.27) * (0.5 + 0.6 * fbm(p * 1.5));
			c *= 0.8 + 0.2 * smoothstep(0.0, 0.06, abs(fract(p.x / 0.8) - 0.5) * 0.8);
			shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
		} else {
			float shake = 0.025 * sin(TIME * 37.0) * step(0.80, n2(vec2(TIME * 0.8, float(side))));   // busy
			c = plastic * (0.65 + 0.45 * fbm(p * 0.8)) * (0.85 + 0.15 * smoothstep(0.0, 0.05, abs(fract(p.x / 0.5) - 0.5) * 0.5));
			vec2 q = p - vec2(shake, 0.0);
			float door = sd_box(q - vec2(0.0, 1.83), vec2(1.15, 1.58), 0.05);
			c = mix(c, vec3(0.35, 0.36, 0.31) * (0.5 + 0.5 * fbm(p * 1.2)), in_it(abs(p.y - 3.68) - 0.17, soft));
			c *= 1.0 - 0.7 * in_it(abs(door) - 0.025, soft);
			vec3 leaf = plastic * vec3(1.5, 1.35, 1.25) * (0.65 + 0.45 * fbm(q * 1.0 + 5.0));
			leaf *= 1.0 - 0.35 * in_it(abs(sd_box(q - vec2(0.0, 1.35), vec2(0.85, 0.75), 0.06)) - 0.02, soft);
			c = mix(c, leaf, in_it(door, soft));
			// under the door: light, and whose feet they are
			float gap = sd_box(q - vec2(0.0, 0.36), vec2(1.02, 0.17), 0.02);
			vec3 glow = vec3(0.95, 0.62, 0.20) * 0.75;
			for (int i = 0; i < 5; i++) {
				float x = (float(i) - 2.0) * 0.34 + 0.05 * sin(TIME * 2.0 + float(i) * 2.0);
				glow *= 1.0 - 0.95 * in_it(min(abs(q.x - x) - 0.05, length((q - vec2(x + 0.04, 0.22)) * vec2(0.8, 1.4)) - 0.11), soft);
			}
			float is_gap = in_it(gap, soft);
			c = mix(c, vec3(0.01), is_gap);
			shine = mix(shine, glow, is_gap);
			// the moon in the door, and an eye in the moon
			vec2 m = q - vec2(0.0, 2.75);
			float moon = max(length(m) - 0.36, -(length(m - vec2(0.17, 0.08)) - 0.28));
			vec3 in_moon = vec3(0.95, 0.62, 0.20) * 0.8;
			in_moon = mix(in_moon, vec3(0.01), in_it(length(m + vec2(0.21, 0.04) - turn * 0.05) - 0.075, soft));
			float is_moon = in_it(moon, soft);
			c = mix(c, vec3(0.01), is_moon);
			shine = mix(shine, in_moon, is_moon);
			float lock = length(q - vec2(0.88, 1.75)) - 0.12;
			c = mix(c, vec3(0.30, 0.28, 0.20), in_it(lock, soft));
			shine = mix(shine, vec3(1.0, 0.45, 0.05) * 0.8, in_it(max(lock + 0.04, q.y - 1.75), soft));
			shine = mix(shine + c * 0.10, EDGE * 1.1, in_it(abs(UV2.y - p.y - 0.10) - 0.045, px));
		}
	}
	ALBEDO = c;
	ROUGHNESS = kind == 1 ? 0.6 : 0.85;
	SPECULAR = kind == 1 ? 0.15 : 0.06;
	EMISSION = shine;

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
			vec2 st_p = (st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? vec2(st_at.z, -st_at.y) : vec2(st_at.x, -st_at.y)) / 6.0;
			vec4 st_t = texture(st_sheet, st_p);
			float st_foot = length(fwidth(st_at)), st_calm = smoothstep(0.016, 0.040, st_foot), st_simple = smoothstep(0.020, 0.075, st_foot);
			float st_k = clamp(fwidth(st_t.r) * 0.8, 0.004, 0.45);
			st_ink = smoothstep(0.5 - st_k, 0.5 + st_k, st_t.r) * (1.0 - st_simple);
			float st_dark = 0.02 + 0.14 * smoothstep(-0.25, -0.7, st_n3.y) + 0.14 * smoothstep(0.1, -0.5, dot(st_n3, vec3(0.45, 0.60, 0.66))) + st_more;
			if (true && st_w.y < 0.62) {   // (a wall: darker at its foot, under its top edge and along its corners)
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
