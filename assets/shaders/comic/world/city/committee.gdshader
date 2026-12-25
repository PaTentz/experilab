// Written by tools/comic/writer from res://assets/shaders/city/committee.gdshader: don't change it here. (made from: 87e758b00f6c966c76e52188a451bac8)
// sheet: st_sheet = city_flesh
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// The Welcome Committee: the spire, a stack of faces with their tongues out. The tongues are the ledges (tongue.gdshader):
// each side has three, 10 m apart, and every face has its mouth at one. They look at you; stand on a tongue and
// its owner stares. Where a side has no room for a whole face, one looks out over the collar.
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


global uniform vec3 camera_to_you;   // (third person: from the camera behind you to your own eyes; else nothing)
uniform float glow : hint_range(0.0, 1.0) = 0.24;   // how much they can be seen by themselves, at night

const float FIRST[4] = {4.6, 9.6, 2.1, 7.1};        // each side's lowest tongue, metres above the tower's foot (+x, -x, +z, -z)
const float FOOT = 7.2;                             // the tower's foot, metres above the street
const vec3 EDGE = vec3(0.04, 0.90, 0.50);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}

vec3 skin_of(int i) {
	i = i % 6;
	return i == 0 ? vec3(0.38, 0.50, 0.11) : (i == 1 ? vec3(0.62, 0.27, 0.31) : (i == 2 ? vec3(0.13, 0.43, 0.43)
		: (i == 3 ? vec3(0.66, 0.36, 0.10) : (i == 4 ? vec3(0.19, 0.31, 0.56) : vec3(0.55, 0.47, 0.25)))));
}

vec3 hair_of(float b) {
	return b < 0.3 ? vec3(0.50, 0.17, 0.03) : (b < 0.6 ? vec3(0.045, 0.035, 0.045) : (b < 0.8 ? vec3(0.04, 0.34, 0.30) : vec3(0.42, 0.38, 0.30)));
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	int side = int(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.02);
	vec3 c;
	vec3 shine = vec3(0.0);
	if (side > 3) {   // the top: somebody's head, with what's left of the hair combed over
		c = skin_of(3) * (0.6 + 0.5 * fbm(p * 1.3));
		float comb = abs(fract((p.y + 0.5 * sin(p.x * 0.7)) / 0.42) - 0.5) * 0.42 - 0.05;
		c = mix(c, hair_of(0.1), in_it(max(comb, abs(p.x + 0.4 * sin(p.y * 3.0)) - 2.5), px));
		c = mix(c, c * 0.5, in_it(length(p - vec2(1.4, -1.6)) - 0.22, 0.1));
		vec2 e = UV2 * 0.5 - abs(p);
		shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1 + c * glow;
	} else {
		float tall = UV2.y;
		float k = floor((p.y - FIRST[side] + 3.0) / 10.0);
		float mouth_at = FIRST[side] + k * 10.0;
		float y = p.y - mouth_at;                        // 0 = its tongue's underside; -3 its chin, 7 its forehead
		float room = clamp(tall - mouth_at, 2.5, 7.0);          // (the last one is squashed under the top)
		bool tongue = k > -0.5 && k < 2.5;
		int who = side * 3 + int(k) + 3;
		float a = h1(vec2(float(who), 3.0));
		float b = h1(vec2(float(who), 17.0));
		float e = h1(vec2(float(who), 41.0));
		vec3 n = side == 0 ? vec3(1, 0, 0) : (side == 1 ? vec3(-1, 0, 0) : (side == 2 ? vec3(0, 0, 1) : vec3(0, 0, -1)));
		vec3 u = cross(vec3(0, 1, 0), n);
		vec3 eye = CAMERA_POSITION_WORLD + camera_to_you;
		float above = eye.y - FOOT - mouth_at - 0.4;
		float stood = tongue && abs(dot(eye, u)) < 2.9 && dot(eye, n) > 2.8 && dot(eye, n) < 6.6 ? step(0.0, above) * step(above, 3.4) : 0.0;
		y += stood * 0.04 * sin(TIME * 31.0) * step(0.5, y);
		float x = p.x;

		// the skin: round, creased where the next one sits on top
		vec3 skin = skin_of(who * 5 + side);
		c = skin * (0.62 + 0.55 * fbm(vec2(x, y) * 1.1 + a * 40.0));
		float wart = length(fract(vec2(x, p.y) * 0.8 + a) - 0.5) - 0.10 * step(0.72, h1(floor(vec2(x, p.y) * 0.8 + a)));
		c *= 1.0 - 0.35 * in_it(wart, 0.08) * step(0.4, b);
		float round_by = pow(abs(x) / 3.0, 3.0);
		c *= (1.0 - 0.72 * round_by) * mix(0.30, 1.0, smoothstep(-3.0, -2.1, y)) * mix(0.40, 1.0, smoothstep(0.0, 0.9, max(room, tall - mouth_at) - y));
		c *= 0.82 + 0.38 * smoothstep(-2.0, room, y);
		c = mix(c, skin * vec3(1.25, 0.75, 0.70), 0.45 * (1.0 - smoothstep(0.2, 0.9, length(vec2(abs(x) - 2.3, y - 2.0)))));   // cheeks

		// eyes
		float small = clamp(room / 7.0, 0.0, 1.0);
		float many = room < 5.0 ? 1.0 : 1.0 + floor(e * 2.99);
		float big = (many < 1.5 ? 1.35 : (many < 2.5 ? 1.02 : 0.74)) * small;
		float eyes_y = room * 0.66 + (7.0 - room) * 0.10;
		float blink = step(0.975, sin(TIME * (0.7 + 0.5 * b) + a * 70.0)) * (1.0 - stood);
		float lid = mix(0.15 + 0.50 * fract(a * 7.0), 0.02, stood);
		lid = mix(lid, 1.0, blink);
		float brow = 10.0;
		float frames = 10.0;
		for (int i = 0; i < int(many); i++) {
			vec2 m = vec2((float(i) - (many - 1.0) * 0.5) * big * 2.22, eyes_y + (many > 2.5 && i == 1 ? 0.35 : 0.0));
			vec2 q = vec2(x, y) - m;
			float ball = length(q) - big;
			c *= 1.0 - 0.40 * in_it(abs(length(q + vec2(0.0, big * 0.25)) - big * 1.12) - 0.05, 0.12) * step(q.y, 0.0);   // bags under it
			c *= 1.0 - 0.45 * in_it(ball - 0.10, 0.22);
			vec3 to_you = normalize(eye - (at + u * (m.x - x) + vec3(0.0, m.y - y, 0.0)));
			vec2 turn = vec2(dot(to_you, u), to_you.y) * big * 0.48;
			vec3 white = vec3(0.72, 0.64, 0.43) * (1.0 - 0.45 * smoothstep(0.4, 1.0, length(q) / big));
			float vein = abs(sin(atan(q.y, q.x) * 7.0 + 2.0 * n2(q * 4.0))) * length(q) - 0.05;
			white = mix(white, vec3(0.55, 0.20, 0.12), in_it(vein, 0.05) * smoothstep(0.55, 1.0, length(q) / big) * 0.5);
			float iris = length(q - turn) - big * 0.44;
			vec3 hue = b < 0.4 ? vec3(0.85, 0.42, 0.04) : (b < 0.7 ? vec3(0.05, 0.50, 0.40) : vec3(0.50, 0.58, 0.06));
			white = mix(white, hue * (0.6 + 0.5 * n2(vec2(atan(q.y - turn.y, q.x - turn.x) * 9.0, 1.0))), in_it(iris, soft));
			white = mix(white, vec3(0.006), in_it(length((q - turn) * vec2(fract(a * 3.0) < 0.4 ? 2.4 : 1.0, 1.0)) - big * mix(0.22, 0.14, stood), soft));
			float closed = big * (1.0 - 2.0 * lid) - q.y + 0.10 * big * cos(q.x / big * 1.5);    // below 0 = under the lid
			vec3 lid_c = skin * (0.55 + 0.25 * q.y / big);
			lid_c = mix(lid_c, skin * 0.15, in_it(abs(closed) - 0.045, soft));
			float covered = in_it(closed, soft);
			float in_eye = in_it(ball, soft);
			c = mix(c, mix(white, lid_c, covered), in_eye);
			shine += white * 0.28 * in_eye * (1.0 - covered);
			float tip = (float(i) - (many - 1.0) * 0.5) * (a - 0.3) * 0.5 + 0.25 * stood;
			brow = min(brow, sd_line(q, vec2(-big * 0.8, big * 1.30 + tip * 0.5), vec2(big * 0.8, big * 1.30 - tip * 0.5)) - 0.15 * small);
			frames = min(frames, abs(length(q) - big * 1.12) - 0.08);
		}
		vec3 hair = hair_of(b);
		float strands = 0.55 + 0.6 * n2(vec2(x * 16.0 + 2.0 * sin(y * 2.0), y * 1.5));
		c = mix(c, hair * strands, in_it(brow - 0.05 * n2(vec2(x * 14.0, 1.0)), soft) * step(0.25, e));
		if (who == 7 || who == 10) {   // glasses, for looking down on you
			frames = min(frames, max(abs(y - eyes_y) - 0.06, max(big * 1.1 * many - abs(x), abs(x) - 3.0)));
			c = mix(c, vec3(0.03), in_it(frames, soft));
			shine *= 1.0 - in_it(frames, soft);
		}

		// the nose
		float nose_y = room * 0.40 + 0.15;
		vec2 q = vec2(x - 0.2 * (a - 0.5), y - nose_y);
		float nose = fract(b * 5.0) < 0.5 ? length(q * vec2(0.85, 1.0)) - 0.62 * small
			: melt(sd_line(q, vec2(0.0, 1.0 * small), vec2(0.15, -0.1)) - 0.24 * small, length(vec2(abs(q.x - 0.1) - 0.28, q.y + 0.15)) - 0.28 * small, 0.2);
		c *= 1.0 - 0.45 * in_it(nose - 0.06, 0.20);
		c = mix(c, skin * vec3(1.2, 0.95, 0.9) * (0.75 + 0.45 * clamp((q.y - q.x) / 0.9, -1.0, 1.0)), in_it(nose, soft));
		c = mix(c, skin * 0.10, in_it(length(vec2(abs(q.x - 0.05) - 0.24 * small, (q.y + 0.30 * small) * 1.4)) - 0.11 * small, soft));

		// the mouth
		if (tongue) {
			float hole = sd_box(vec2(x, y - 0.80), vec2(2.72, 0.95), 0.62);
			c = mix(c, skin * vec3(0.95, 0.42, 0.40) * (0.5 + 0.5 * smoothstep(-0.6, 1.9, y)), in_it(hole - 0.17, soft));
			vec3 in_c = vec3(0.045, 0.006, 0.014) + vec3(0.10, 0.015, 0.03) * smoothstep(1.4, 0.3, y);
			float cell = 0.62 + 0.16 * a;
			float t = floor(x / cell);
			vec2 tq = vec2((fract(x / cell) - 0.5) * cell, y - 1.80);
			float tooth = sd_box(tq, vec2(cell * 0.5 - 0.03, 0.42 + 0.28 * h1(vec2(t, float(who)))), 0.10);
			float there = step(0.16, h1(vec2(t + 9.0, float(who))));
			vec3 bone = vec3(0.60, 0.53, 0.32) * (0.5 + 0.5 * smoothstep(2.0, 1.0, y)) * (h1(vec2(t, 5.0)) > 0.9 ? vec3(1.1, 0.7, 0.15) : vec3(1.0));
			in_c = mix(in_c, vec3(0.62, 0.16, 0.24) * (0.5 + 0.5 * smoothstep(0.9, 0.3, y)) * (1.0 - 0.4 * in_it(abs(x) - 0.05, 0.1)), in_it(max(abs(x) - 2.5, y - 0.75 + 0.10 * x * x * 0.4), soft));
			in_c = mix(in_c, bone, in_it(tooth, soft) * there);
			c = mix(c, in_c, in_it(hole, soft));
		} else {
			float line = abs(y - 1.15 + 0.10 * x * x * 0.5 - 0.06 * sin(x * 4.0 + TIME * 2.0)) - 0.06;
			c = mix(c, skin * 0.12, in_it(max(line, abs(x) - 1.7), soft));
		}
		if ((who == 4 || who == 9 || who == 11) && tongue) {   // a moustache
			vec2 mq = vec2(abs(x), y - 2.02 + 0.12 * x * x * 0.35);
			float tache = max(sd_line(mq, vec2(0.15, 0.10), vec2(1.75, 0.05)) - 0.26 + 0.09 * mq.x, 0.0 - y + 1.6);
			c = mix(c, hair * strands, in_it(tache, soft));
		}

		// hair over the forehead; the top of the tower ends in it
		float fringe = (k > 2.5 ? 99.0 : (fract(a * 17.0) < 0.6 ? 0.75 + 0.55 * h1(vec2(floor(x / 0.45), a)) * (1.0 - abs(fract(x / 0.45) - 0.5)) : 0.0)) * max(small, 0.5);
		float into_hair = k > 2.5 ? -9.0 : (room - y) - fringe;
		if (fringe > 0.0) {
			vec3 locks = hair_of(k > 2.5 ? h1(vec2(float(side), 8.0)) : fract(b + 0.35));
			float lock_s = 0.45 + 0.7 * n2(vec2(x * 12.0 + 1.5 * sin(p.y * 1.3 + x), p.y * 0.9));
			c = mix(c, locks * lock_s * (1.0 - 0.6 * round_by), in_it(into_hair, soft));
			shine *= 1.0 - in_it(into_hair, soft);
		}
		shine += c * glow;
		float top = in_it(abs(tall - p.y - 0.10) - 0.045, px);
		shine = mix(shine, EDGE * 1.1, top);
	}
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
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
