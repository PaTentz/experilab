// Written by tools/comic/writer from res://assets/shaders/city/office_walls.gdshader: don't change it here. (made from: 0f2742780a58dbc2ab07020ccd79a6e5)
// sheet: st_sheet = city_wall
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// Afterlife Insurance: outside blinds with people behind them, inside every room its own department. One look
// for all the walls: each face shows the room it looks into (office.gdshaderinc: room_of).
// World-aligned, so the pieces a wall is made of meet.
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
varying vec3 out_of;

// the doors and vents: middle x, middle z, how wide (below 0: in a wall that runs north-south), how high
const vec4 GAP[16] = {
	vec4(-79.0, -16.5, 4.0, 3.0), vec4(-49.0, -16.5, 4.0, 3.0), vec4(-65.0, 16.5, 4.0, 3.0), vec4(-49.0, 16.5, 4.0, 3.0),
	vec4(-84.5, -10.5, -3.0, 1.0), vec4(-27.5, -9.0, -4.0, 3.0), vec4(-27.5, 9.0, -4.0, 3.0),
	vec4(-70.0, -10.5, -3.0, 3.0), vec4(-70.0, 6.5, -3.0, 1.0), vec4(-56.0, -5.5, -3.0, 1.0), vec4(-56.0, 10.5, -3.0, 3.0),
	vec4(-42.0, -9.5, -3.0, 3.0), vec4(-42.0, 4.5, -3.0, 1.0), vec4(-78.5, 0.0, 3.0, 3.0), vec4(-62.5, 0.0, 3.0, 1.0),
	vec4(-35.5, 0.0, 3.0, 1.0)};

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);

	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}

// ---- 0 the archive: drawers to the ceiling. Some have teeth, from some somebody looks out.
vec3 archive(vec2 p, float px, out vec3 c) {
	vec2 cell = vec2(1.36, 0.92);
	vec2 s = vec2(p.x / cell.x, (p.y - 0.20) / cell.y);
	vec2 id = floor(s);
	vec2 q = (fract(s) - 0.5) * cell;
	float a = h1(id + 3.0);
	float b = h1(id + 47.0);
	float box = sd_box(q, cell * 0.5 - 0.04, 0.03);
	c = vec3(0.085, 0.125, 0.070) * (0.6 + 0.5 * b + 0.5 * fbm(p * 1.7));
	c *= 0.15 + 0.85 * in_it(box, px);
	c *= 0.8 + 0.6 * smoothstep(-0.07, 0.0, box) * step(0.0, q.y);
	vec3 shine = vec3(0.0);
	float soft = max(px, 0.008);
	if (a < 0.20) {   // it bites: what you file here stays filed
		float bite = 0.5 + 0.5 * sin(TIME * (1.2 + b) + a * 90.0);
		float open = 0.10 + 0.20 * bite;
		float hole = sd_box(q, vec2(0.56, open), 0.06);
		float tooth = abs(fract(q.x / 0.16) - 0.5) * 0.16;
		float teeth = max(hole, open - abs(q.y) - 0.13 + tooth * 1.5);
		vec3 gum = vec3(0.34, 0.08, 0.12);
		float tongue = max(hole, length((q - vec2(0.10 * sin(TIME * 1.7 + a * 50.0), -open)) * vec2(0.7, 1.5)) - 0.20);
		vec3 mouth = mix(vec3(0.02, 0.005, 0.01), gum, in_it(tongue, soft));
		float paper = max(hole, sd_box(q - vec2(0.12, 0.0), vec2(0.15, 0.30), 0.01));
		mouth = mix(mouth, vec3(0.42, 0.37, 0.24), in_it(paper, soft) * step(0.5, fract(b * 9.0)));
		mouth = mix(mouth, vec3(0.55, 0.49, 0.33), in_it(teeth, soft));
		c = mix(c, gum * 0.8, in_it(hole - 0.05, soft));
		c = mix(c, mouth, in_it(hole, soft));
		shine = mouth * 0.12 * in_it(hole, soft);
	} else if (a < 0.34) {   // somebody in there
		float open = 0.12 * smoothstep(0.1, 0.5, sin(TIME * 0.5 + b * 40.0));
		float hole = max(abs(q.x) - 0.58, abs(q.y - 0.36 + open * 0.5) - open);
		c = mix(c, vec3(0.004), in_it(hole, soft));
		float shut = step(0.96, sin(TIME * 1.1 + b * 70.0));
		vec2 e = vec2(abs(q.x - 0.14 * sin(TIME * 0.4 + a * 60.0)) - 0.11, q.y - 0.30);
		float eye = max(length(e * vec2(1.0, 1.0 + shut * 9.0)) - 0.055, hole);
		float pupil = length(e * vec2(2.6, 1.0)) - 0.04;
		shine = vec3(0.95, 0.70, 0.06) * in_it(eye, soft) * (1.0 - in_it(pupil, soft)) * 1.3;
	} else {
		float name = sd_box(q - vec2(0.0, 0.14), vec2(0.26, 0.10), 0.01);
		c = mix(c, vec3(0.36, 0.33, 0.21), in_it(name, soft));
		float line = max(abs(fract(q.y / 0.07) - 0.5) * 0.07 - 0.012, abs(q.x) - 0.10 - 0.10 * h1(vec2(floor(q.y / 0.07), a)));
		c = mix(c, vec3(0.04), in_it(max(line, name + 0.02), soft));
		c = mix(c, vec3(0.30, 0.26, 0.10), in_it(abs(sd_box(q + vec2(0.0, 0.16), vec2(0.20, 0.05), 0.05)) - 0.018, soft));
	}
	return shine;
}

// ---- 1 the break room: padded, and somebody behind the padding
float padding(vec2 p) {
	vec2 r = vec2(p.x + p.y, p.x - p.y) / 1.5;
	vec2 f = abs(fract(r) - 0.5);
	float seam = 0.5 - max(f.x, f.y);
	float h = 0.16 * sqrt(clamp(seam * 2.4, 0.0, 1.0));
	vec2 cell = vec2(3.1, 2.4);
	vec2 s = vec2(p.x / cell.x + 0.5 * mod(floor(p.y / cell.y), 2.0), p.y / cell.y);
	vec2 id = floor(s);
	float a = h1(id + 12.0);
	vec2 q = (fract(s) - 0.5) * cell;
	q.x += 0.18 * sin(TIME * 0.6 + a * 30.0);
	float push = smoothstep(-0.2, 0.8, sin(TIME * (0.35 + 0.3 * a) + a * 60.0)) * step(0.25, a);
	float face = 1.0 - smoothstep(0.35, 0.95, length(q * vec2(1.15, 0.85)));
	float pits = in_it(length((vec2(abs(q.x), q.y) - vec2(0.23, 0.20)) * vec2(1.0, 1.2)) - 0.10, 0.12);
	float scream = in_it(length((q - vec2(0.0, -0.30)) * vec2(1.4, 0.75)) - 0.17, 0.12);
	float nose = 1.0 - smoothstep(0.0, 0.14, length((q + vec2(0.0, 0.02)) * vec2(1.6, 0.8)));
	float hands = 0.0;
	for (int i = 0; i < 4; i++) {
		hands = max(hands, 1.0 - smoothstep(0.02, 0.09, sd_line(vec2(abs(q.x) - 0.86, q.y + 0.30), vec2(0.0), vec2((float(i) - 1.5) * 0.12, 0.30))));
	}
	float shape = face * 0.42 - (pits + scream) * 0.26 + nose * 0.10 + hands * 0.14;
	return mix(h, h * 0.4 + shape, push * max(face, hands));
}

// ---- 2 I.T.: what keeps the servers running
vec3 servers(vec2 p, float px, out vec3 c) {
	vec2 cell = vec2(1.75, 1.50);
	vec2 s = vec2(p.x / cell.x, (p.y - 0.22) / cell.y);
	vec2 id = floor(s);
	vec2 q = (fract(s) - 0.5) * cell;
	float a = h1(id + 8.0);
	float b = h1(id + 71.0);
	float soft = max(px, 0.008);
	float unit = sd_box(q, cell * 0.5 - 0.06, 0.05);
	c = vec3(0.030, 0.042, 0.060) * (0.7 + 0.6 * fbm(p * 1.3));
	c *= 0.3 + 0.7 * in_it(unit, px);
	vec2 w = q - vec2(-0.26, 0.0);
	float r = length(w);
	vec3 bulb = a < 0.6 ? vec3(0.05, 0.60, 0.95) : (a < 0.82 ? vec3(0.04, 0.85, 0.50) : vec3(1.0, 0.50, 0.06));
	float alive = step(0.10, b);   // (one gave up)
	float hole = in_it(r - 0.56, px);
	float turn = atan(w.y, w.x) + TIME * (2.2 + 2.0 * a) * alive;
	float rim = in_it(abs(r - 0.52) - 0.035, soft);
	float spoke = in_it(abs(sin(turn * 3.0)) * r * 0.33 - 0.010, soft) * step(r, 0.52) * 0.35;
	float rung = in_it(abs(r - 0.47) - 0.03, soft) * step(0.6, abs(fract(turn / TAU * 24.0) - 0.5) * 2.0);
	vec3 room = bulb * (0.20 + 0.45 * exp(-r * 2.2));
	float who;
	if (alive > 0.5) {
		float run = TIME * (7.0 + 5.0 * a) + b * 50.0;
		vec2 u = w + vec2(0.0, 0.42 - 0.03 * abs(sin(run)));
		vec2 hip = vec2(0.0, 0.30);
		vec2 neck = vec2(0.09, 0.52);
		who = sd_line(u, hip, neck) - 0.065;
		who = melt(who, length(u - vec2(0.15, 0.62)) - 0.085, 0.03);
		who = melt(who, sd_line(u, hip, vec2(0.18 * sin(run), 0.05 + 0.07 * max(cos(run), 0.0))) - 0.03, 0.03);
		who = melt(who, sd_line(u, hip, vec2(-0.18 * sin(run), 0.05 + 0.07 * max(-cos(run), 0.0))) - 0.03, 0.03);
		who = melt(who, sd_line(u, neck, neck + vec2(-0.14 * sin(run) + 0.05, -0.13)) - 0.024, 0.03);
		who = min(who, sd_line(u, vec2(0.14, 0.70), vec2(0.10 + 0.02 * sin(run), 0.80)) - 0.01);
	} else {
		who = min(sd_line(w, vec2(-0.30, -0.40), vec2(0.16, -0.43)) - 0.06, length(w - vec2(0.26, -0.36)) - 0.085);
	}
	room = mix(room, vec3(0.0), in_it(who, soft) * 0.95);
	room = mix(room, vec3(0.16, 0.18, 0.20) + bulb * 0.15, max(max(rim, rung), spoke));
	vec3 shine = room * hole * mix(0.35, 1.0, alive);
	c = mix(c, vec3(0.01), hole);
	// its lights
	vec2 ls = vec2((q.x - 0.42) / 0.11, q.y / 0.13);
	vec2 l = (fract(ls) - 0.5) * vec2(0.11, 0.13);
	vec2 li = floor(ls) + id * 17.0;
	float there = step(0.42, q.x) * step(q.x, 0.74) * step(abs(q.y), 0.58);
	float on = step(0.45, h1(li + floor(TIME * (0.6 + 1.5 * h1(li)) * alive)));
	vec3 led = mix(vec3(0.04, 0.85, 0.50), vec3(1.0, 0.48, 0.05), step(0.7, h1(li + 5.0)));
	shine += led * there * mix(in_it(sd_box(l, vec2(0.036, 0.022), 0.01), soft) * on, 0.12, clamp(px * 12.0 - 0.3, 0.0, 1.0)) * mix(0.1, 1.1, alive);
	// cables
	float sag = p.y - 4.82 + 0.22 * abs(sin(p.x * 1.1)) + 0.05 * sin(p.x * 3.0);
	float cable = in_it(min(abs(sag) - 0.03, min(abs(sag + 0.10 * sin(p.x * 0.8)) - 0.022, abs(sag - 0.08 + 0.12 * cos(p.x * 0.6)) - 0.026)), px);
	c = mix(c, vec3(0.015), cable);
	return shine * (1.0 - cable);
}

// ---- 3 accounting: all heads counted
vec3 abacus(vec2 p, float mid, float px, out vec3 c) {
	float soft = max(px, 0.008);
	vec2 q = vec2(p.x - mid, p.y - 0.42);
	c = vec3(0.030, 0.070, 0.052) * (0.7 + 0.6 * fbm(p * 2.0));
	c *= 0.8 + 0.3 * smoothstep(0.0, 0.02, abs(fract(q.x / 0.75) - 0.5) * 0.75 - 0.01);
	float rod = floor(q.y / 0.66);
	float y = (fract(q.y / 0.66) - 0.5) * 0.66;
	if (rod < 0.0 || rod > 6.5) {
		return vec3(0.0);
	}
	c *= 1.0 - 0.5 * smoothstep(0.30, 0.0, abs(y + 0.10));
	float bend = clamp(y / 0.035, -1.0, 1.0);
	c = mix(c, vec3(0.42, 0.25, 0.07) * (0.5 + 0.6 * sqrt(1.0 - bend * bend)), in_it(abs(y) - 0.035, px));
	// 15 heads on a rod; one after the other slides over, and back again
	float half_long = 7.2;
	float wide = 0.60;
	float t = TIME * (0.45 + 0.35 * h1(vec2(rod, mid))) + 40.0 * h1(vec2(rod, mid + 5.0));
	float tri = abs(mod(t, 22.0) - 11.0) + 2.0;       // how many are on the left (2..13)
	float k = floor(tri);
	float slide = smoothstep(0.1, 0.9, tri - k);      // the one that's on its way
	float left = (q.x + half_long) / wide;
	float right = (half_long - q.x) / wide;
	float from = mix(half_long - (15.0 - k) * wide, -half_long + k * wide, slide) + wide * 0.5;
	float x = 10.0;
	float who = 0.0;
	if (left > 0.0 && left < k) {
		x = (fract(left) - 0.5) * wide;
		who = floor(left);
	} else if (right > 0.0 && right < 14.0 - k) {
		x = (0.5 - fract(right)) * wide;
		who = 14.0 - floor(right);
	}
	if (abs(q.x - from) < wide * 0.5) {
		x = q.x - from;
		who = k;
	}
	float dark = 0.0;
	float a = h1(vec2(who, rod + 20.0));
	float d = skull(vec2(x, y - 0.02), dark);
	vec3 bone = a < 0.62 ? vec3(0.62, 0.53, 0.34) : (a < 0.76 ? vec3(0.80, 0.34, 0.04) : (a < 0.90 ? vec3(0.06, 0.42, 0.36) : vec3(0.62, 0.12, 0.28)));
	bone *= 0.45 + 0.65 * smoothstep(0.02, -0.16, d + 0.25 * (0.10 - y));
	float head = in_it(d, soft);
	float hollow = in_it(max(dark, d), soft);
	c = mix(c, bone, head);
	c = mix(c, vec3(0.012, 0.008, 0.005), hollow);
	return bone * 0.10 * head * (1.0 - hollow);
}

// ---- 4 the court: the employee of the month, every month
vec3 portraits(vec2 p, vec3 into, float px, out vec3 c) {
	float soft = max(px, 0.010);
	vec2 cell = vec2(2.5, 2.26);
	vec2 s = vec2(p.x / cell.x + 0.5, (p.y - 0.34) / cell.y);
	vec2 id = floor(s);
	vec2 q = (fract(s) - 0.5) * cell;
	float stripe = abs(fract(p.x / 0.5) - 0.5) * 0.5;
	c = vec3(0.020, 0.085, 0.078) * (0.65 + 0.5 * fbm(p * 1.2)) * mix(0.75, 1.1, in_it(stripe - 0.12, px));
	if (id.y < 0.0 || id.y > 1.0) {
		return vec3(0.0);
	}
	float a = h1(id + 5.0);
	float b = h1(id + 31.0);
	float e = h1(id + 77.0);
	float plate = in_it(sd_box(q + vec2(0.0, 1.06), vec2(0.30, 0.045), 0.01), px);
	float crooked = (a - 0.5) * 0.10;
	q = mat2(vec2(cos(crooked), -sin(crooked)), vec2(sin(crooked), cos(crooked))) * q;
	vec2 half_size = vec2(0.84, 0.86);
	float f = b > 0.72 ? (length(q / half_size) - 1.0) * 0.84 : sd_box(q, half_size, 0.04);
	c *= 1.0 - 0.6 * smoothstep(0.22, 0.0, f - 0.12) * step(q.y, 0.9);
	float ridge = 0.5 + 0.5 * cos(f * 60.0);
	c = mix(c, vec3(0.46, 0.27, 0.06) * (0.35 + 0.75 * ridge) * (0.7 + 0.5 * n2(p * 14.0)), in_it(f - 0.15, px));
	c = mix(c, vec3(0.60, 0.42, 0.12), plate);
	float canvas = in_it(f, px);
	if (canvas <= 0.0) {
		return vec3(0.0);
	}
	vec3 behind = a < 0.25 ? vec3(0.34, 0.15, 0.04) : (a < 0.5 ? vec3(0.05, 0.26, 0.28) : (a < 0.75 ? vec3(0.30, 0.06, 0.17) : vec3(0.17, 0.25, 0.05)));
	vec3 paint = behind * (0.45 + 0.9 * exp(-length(q - vec2(0.0, 0.15)) * 1.3)) * (0.8 + 0.4 * n2(q * 9.0 + a * 40.0));
	vec3 skin = e < 0.25 ? vec3(0.50, 0.58, 0.18) : (e < 0.5 ? vec3(0.64, 0.34, 0.30) : (e < 0.75 ? vec3(0.24, 0.52, 0.54) : vec3(0.60, 0.42, 0.16)));
	vec3 suit = b < 0.5 ? vec3(0.035, 0.040, 0.065) : vec3(0.10, 0.06, 0.035);
	// a suit, a tie
	float body = length((q - vec2(0.0, -1.05)) * vec2(0.82, 1.0)) - 0.62;
	float shirt = max(body, abs(q.x) - 0.16 * clamp((q.y + 1.05) / 0.6, 0.0, 1.0));
	float tie = max(body, abs(q.x) - 0.045 - 0.03 * clamp(-q.y - 0.5, 0.0, 1.0));
	float shape = fract(a * 13.0);
	vec2 hq = q - vec2(0.0, 0.10);
	float head = shape < 0.35 ? length(hq * vec2(1.0, 0.82)) - 0.40
		: (shape < 0.65 ? sd_box(hq, vec2(0.30, 0.44), 0.16) : melt(length(hq - vec2(0.0, 0.16)) - 0.36, length(hq + vec2(0.0, 0.24)) - 0.26, 0.12));
	float neck = max(abs(q.x) - 0.13, abs(q.y + 0.42) - 0.22);
	float horns = fract(e * 11.0) < 0.5 ? sd_line(vec2(abs(hq.x), hq.y), vec2(0.18, 0.36), vec2(0.30, 0.60)) - 0.035 : length(vec2(abs(hq.x) - 0.40, hq.y - 0.02)) - 0.11;
	paint = mix(paint, skin * 0.55, in_it(neck, soft));
	paint = mix(paint, suit, in_it(body, soft));
	paint = mix(paint, vec3(0.52, 0.49, 0.40), in_it(shirt, soft));
	paint = mix(paint, e < 0.5 ? vec3(0.60, 0.28, 0.03) : vec3(0.04, 0.40, 0.34), in_it(tie, soft));
	paint = mix(paint, skin * (0.45 + 0.65 * smoothstep(-0.45, 0.35, hq.y + hq.x * 0.4)), in_it(min(head, horns), soft));
	// one to four eyes, and they know where you are
	float many = 1.0 + floor(fract(b * 23.0) * 3.99);
	float big = many < 1.5 ? 0.19 : (many < 2.5 ? 0.12 : 0.088);
	vec2 see = clamp(-into.xy / into.z, vec2(-1.0), vec2(1.0)) * big * 0.42;
	float shut = step(0.982, sin(TIME * 0.9 + a * 80.0));
	for (int i = 0; i < int(many); i++) {
		vec2 d = hq - vec2((float(i) - (many - 1.0) * 0.5) * big * 2.15, 0.14 + 0.05 * sin(float(i) * 2.4 + a * 9.0));
		float ball = length(d * vec2(1.0, 1.0 + shut * 8.0)) - big;
		paint = mix(paint, vec3(0.70, 0.64, 0.46), in_it(ball, soft));
		paint = mix(paint, vec3(0.01), in_it(max(length(d - see) - big * 0.42, ball), soft));
	}
	float grin = max(abs(length(hq - vec2(0.0, -0.02)) - 0.20) - 0.045, hq.y + 0.10 + 0.04 * b);
	paint = mix(paint, vec3(0.03, 0.01, 0.01), in_it(grin, soft));
	float tooth = max(grin + 0.012, abs(fract(hq.x / 0.07) - 0.5) * 0.07 - 0.026);
	paint = mix(paint, vec3(0.66, 0.58, 0.36), in_it(tooth, soft) * step(0.35, fract(a * 5.0)));
	c = mix(c, paint, canvas);
	return paint * canvas * (0.16 + 0.35 * exp(-length(q - vec2(0.0, 0.95)) * 1.1));
}

// ---- 5 the meeting: behind the glass, and behind that, and behind that
vec3 meeting(vec2 p, vec3 into, float px, out vec3 c, out float glass) {
	vec2 m = vec2((fract(p.x / 3.6) - 0.5) * 3.6, p.y - 2.5);
	float pane = max(abs(m.x) - 1.70, abs(m.y) - 1.85);
	glass = in_it(pane, px);
	c = vec3(0.040, 0.055, 0.050) * (0.6 + 0.8 * fbm(p * 1.4));
	c = mix(c, vec3(0.10, 0.12, 0.10), in_it(abs(pane - 0.05) - 0.05, px));
	if (glass <= 0.0) {
		return vec3(0.0);
	}
	vec2 slip = clamp(into.xy / into.z, vec2(-4.0), vec2(4.0));
	vec3 lamp = LAMP[5];
	// at the far end, the numbers: they go down, then through the floor
	vec2 w = p + slip * 9.0;
	float u = w.x / 2.2;
	float i = floor(u);
	float f0 = 4.6 - mod(i, 6.0) * 0.62 + 0.7 * (h1(vec2(i, 4.0)) - 0.5);
	float f1 = 4.6 - (mod(i, 6.0) + 1.0) * 0.62 + 0.7 * (h1(vec2(i + 1.0, 4.0)) - 0.5);
	float y = mix(f0, f1, fract(u));
	vec3 room = lamp * (0.09 + 0.24 * smoothstep(0.0, 5.5, w.y));
	vec2 grid = (0.5 - abs(fract(w / 1.1) - 0.5)) * 1.1;
	room += lamp * 0.10 * in_it(min(grid.x, grid.y) - 0.015, px * 5.0);
	room = mix(room, vec3(1.0, 0.52, 0.06), in_it(abs(w.y - y) * 0.75 - 0.10, px * 5.0) * 0.9);
	// the tables, one behind the other
	for (int k = 3; k >= 0; k--) {
		float n = float(k);
		vec2 t = p + slip * (0.9 + n * 1.9);
		float soft = px * (1.0 + n * 0.7) + 0.006;
		float fade = 0.10 * n;
		float place = t.x / 1.25 + 0.5 * mod(n, 2.0);
		vec2 q = vec2((fract(place) - 0.5) * 1.25, t.y - 0.62);
		float a = h1(vec2(floor(place), n + 3.0));
		float tall = 1.25 + 0.5 * fract(a * 9.0);
		float who;
		if (a > 0.86) {   // (this one has been here since the start)
			float dark = 0.0;
			who = skull((q - vec2(0.0, 0.92)) * 1.2, dark) / 1.2;
			who = min(max(who, -dark / 1.2), sd_line(q, vec2(0.0), vec2(0.0, 0.7)) - 0.05);
		} else {
			who = somebody(q / tall, a, TIME * 0.10) * tall;
		}
		room = mix(room, lamp * fade * 0.55, in_it(who, soft) * 0.97);
		room = mix(room, lamp * (fade * 0.5 + 0.03), in_it(abs(t.y - 1.02) - 0.07, soft));
		room = mix(room, lamp * fade * 0.4, in_it(max(abs(q.x) - 0.04, t.y - 1.0), soft));
		float cup = sd_box(q - vec2(0.34, 0.54), vec2(0.05, 0.07), 0.015);
		room = mix(room, vec3(0.85, 0.45, 0.08) * (0.5 + fade), in_it(cup, soft) * step(0.4, fract(a * 31.0)));
	}
	c = mix(c, vec3(0.006), glass);
	return room * glass * (1.0 - in_it(abs(m.x) - 0.035, px));
}

// ---- 6 human resources: everything gets a stamp. Then it gets another one.
vec3 stamps(vec2 p, float px, out vec3 c) {
	float soft = max(px, 0.008);
	float row = floor((p.y - 0.15) / 1.6);
	float y = fract((p.y - 0.15) / 1.6) * 1.6;
	float way = mod(row, 2.0) < 0.5 ? 1.0 : -1.0;
	float beat = TIME * 0.85 + row * 0.37;
	float moved = floor(beat) + smoothstep(0.45, 0.95, fract(beat));
	float down = smoothstep(0.0, 0.10, fract(beat)) * smoothstep(0.42, 0.22, fract(beat));
	c = vec3(0.100, 0.082, 0.030) * (0.6 + 0.6 * fbm(p * 1.5));
	c *= 0.8 + 0.3 * step(0.05, abs(fract(p.x / 0.8) - 0.5) * 0.8);
	if (row < 0.0 || row > 2.0) {
		return vec3(0.0);
	}
	float cell = 1.45;
	float x = (fract(p.x / cell) - 0.5) * cell;
	float a = h1(vec2(floor(p.x / cell), row + 7.0));
	// the belt
	float cog = length(vec2((fract(p.x / 0.36) - 0.5) * 0.36, y - 0.14)) - 0.055;
	c = mix(c, vec3(0.018), in_it(abs(y - 0.15) - 0.10, px));
	c = mix(c, vec3(0.30, 0.24, 0.10), in_it(cog, px));
	// what lies on it
	float sx = p.x - moved * cell * way;
	float sn = floor(sx / cell);
	vec2 s = vec2((fract(sx / cell) - 0.5) * cell, y - 0.46);
	float sheet = in_it(sd_box(s, vec2(0.40, 0.21), 0.01), soft);
	vec3 paper = vec3(0.52, 0.46, 0.30) * (0.8 + 0.3 * h1(vec2(sn, row + 50.0)));
	float line = max(abs(fract(s.y / 0.075) - 0.5) * 0.075 - 0.012, abs(s.x + 0.10) - 0.12 - 0.10 * h1(vec2(floor(s.y / 0.075), sn)));
	paper = mix(paper, vec3(0.10, 0.08, 0.05), in_it(line, soft) * 0.8);
	float dark = 0.0;
	float mark = skull((s - vec2(0.22, -0.02)) * 2.2, dark);
	paper = mix(paper, vec3(0.03, 0.30, 0.26), in_it(max(mark, -dark), soft * 2.0));
	c = mix(c, paper, sheet);
	vec3 shine = paper * 0.10 * sheet;
	// the arm: up and down, for ever
	float hand = mix(1.12, 0.78, down * step(0.06, a));
	vec3 skin = a < 0.3 ? vec3(0.62, 0.36, 0.22) : (a < 0.55 ? vec3(0.36, 0.50, 0.14) : (a < 0.8 ? vec3(0.16, 0.42, 0.44) : vec3(0.58, 0.30, 0.38)));
	float arm = max(abs(x) - 0.115, hand - y);
	float fist = sd_box(vec2(x, y - hand), vec2(0.19, 0.13), 0.09);
	float knuckle = max(abs(fract((x + 0.19) / 0.095) - 0.5) * 0.095 - 0.008, max(abs(x) - 0.17, abs(y - hand + 0.05) - 0.07));
	float stamp = min(sd_box(vec2(x, y - hand + 0.19), vec2(0.045, 0.10), 0.02), sd_box(vec2(x, y - hand + 0.28), vec2(0.21, 0.05), 0.02));
	float sleeve = in_it(max(abs(x) - 0.17, hand + 0.30 - y), soft);
	float cuff = max(abs(x) - 0.18, abs(y - hand - 0.30) - 0.035);
	c = mix(c, vec3(0.26, 0.11, 0.03), in_it(stamp, soft));
	vec3 flesh = skin * (0.5 + 0.6 * sqrt(max(0.0, 1.0 - x * x * 22.0)));
	float bare = in_it(min(arm, fist), soft);
	c = mix(c, flesh, bare);
	c = mix(c, flesh * 0.35, in_it(knuckle, soft));
	c = mix(c, (fract(a * 7.0) < 0.5 ? vec3(0.04, 0.05, 0.09) : vec3(0.12, 0.06, 0.04)) * (0.7 + 0.6 * sqrt(max(0.0, 1.0 - x * x * 30.0))), sleeve);
	c = mix(c, vec3(0.55, 0.52, 0.42), in_it(cuff, soft));
	return mix(shine, flesh * 0.08, bare) * (1.0 - sleeve);
}

// ---- 7 outside: blinds, and behind them the late shift (there's no early one)
vec3 blinds(vec2 p, float px, out vec3 c, out float glass) {
	float soft = max(px, 0.02);
	vec2 q = vec2((fract(p.x / 2.9) - 0.5) * 2.9, p.y);
	float a = h1(vec2(floor(p.x / 2.9), 9.0));
	float grime = fbm(p * 0.9);
	c = vec3(0.085, 0.080, 0.105) * (0.5 + 0.9 * grime);
	c *= 0.7 + 0.4 * smoothstep(0.0, 0.03 + px, abs(fract(p.y / 0.62) - 0.5) * 0.62);
	c = mix(c, vec3(0.16, 0.12, 0.08) * (0.6 + 0.5 * grime), in_it(abs(p.y - 0.35) - 0.08, px));
	float w = sd_box(q - vec2(0.0, 2.55), vec2(1.15, 1.55), 0.06);
	glass = in_it(w, px);
	c *= 1.0 - 0.6 * smoothstep(0.35, 0.75, n2(vec2(p.x * 2.1, p.y * 0.2))) * (1.0 - glass);
	c = mix(c, vec3(0.22, 0.16, 0.10) * (0.6 + 0.6 * grime), in_it(abs(w - 0.09) - 0.09, px));
	if (glass <= 0.0) {
		return vec3(0.0);
	}
	vec3 lamp = a < 0.55 ? vec3(1.0, 0.50, 0.10) : (a < 0.80 ? vec3(0.08, 0.80, 0.55) : vec3(1.0, 0.26, 0.46));
	vec3 room = lamp * (0.12 + 0.52 * exp(-length(q - vec2(0.3, 3.1)) * 0.9));
	// somebody at a desk, typing; now and then the head falls on the keys
	float b = fract(a * 37.0);
	vec2 d = q - vec2(-0.25 + 0.2 * b, 1.35);
	float asleep = smoothstep(0.55, 0.75, sin(TIME * 0.23 + b * 50.0));
	float type = sin(TIME * 11.0 + b * 30.0) * 0.03 * (1.0 - asleep);
	vec2 neck = mix(vec2(0.0, 0.92), vec2(0.40, 0.66), asleep);
	float who = sd_line(d, vec2(-0.05, 0.25), neck) - 0.17;
	float top = length(d - neck - mix(vec2(0.06, 0.26), vec2(0.20, 0.0), asleep)) - 0.19;
	if (fract(b * 5.0) < 0.35) {
		top = min(length(d - neck - vec2(-0.12, 0.28)) - 0.14, length(d - neck - vec2(0.18, 0.24)) - 0.14);
	}
	who = melt(who, top, 0.06);
	who = melt(who, sd_line(d, neck - vec2(0.0, 0.12), vec2(0.62, 0.55 + type)) - 0.06, 0.05);
	float desk = min(sd_box(d - vec2(0.75, 0.42), vec2(0.75, 0.05), 0.01), sd_box(d - vec2(1.02, 0.80), vec2(0.06, 0.32), 0.02));
	room = mix(room, lamp * 0.02, in_it(min(who, desk), soft) * 0.96);
	float slat = abs(fract(q.y / 0.13) - 0.5) * 2.0;
	float lit = mix(smoothstep(0.10, 0.26, slat), 0.80, clamp(px * 12.0 - 0.3, 0.0, 1.0));
	// fingers hold the slats apart: somebody checks if you're from the boss
	vec2 e = q - vec2(0.62, 2.35);
	float peek = step(0.62, fract(a * 13.0)) * smoothstep(0.2, 0.5, sin(TIME * 0.4 + a * 60.0));
	float gap = length(e * vec2(0.75, 1.7)) - 0.24 * peek;
	vec2 eye = vec2(abs(e.x) - 0.12, e.y);
	vec3 look_out = mix(vec3(0.01), vec3(0.75, 0.66, 0.36), in_it(length(eye * vec2(1.0, 1.1)) - 0.075, soft));
	look_out = mix(look_out, vec3(0.01), in_it(length(eye) - 0.03, soft));
	room = mix(room * lit, look_out, in_it(gap, soft) * step(0.05, peek));
	c = mix(c, lamp * 0.05, glass);
	return room * glass;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	bool runs_x = abs(out_of.z) > 0.5;                     // this face runs along x
	bool lies = abs(out_of.y) > 0.5;
	vec2 p = vec2(runs_x ? at.x : at.z, at.y);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c = vec3(0.03);
	vec3 shine = vec3(0.0);
	float rough = 0.8;
	vec3 n = NORMAL;
	bool corner = runs_x ? abs(at.z) > 16.95 : (at.x < -84.95 || at.x > -27.05);   // (the end of a wall, seen from outside)
	if (lies || (UV2.x < 1.05 && !corner)) {   // in a doorway, or the top of a wall
		vec2 e = lies ? UV2 * 0.5 - abs(UV) : vec2(UV2.x * 0.5 - abs(UV.x), 9.0);
		float wide = max(length(dFdx(UV)), length(dFdy(UV))) * 0.75;
		c = vec3(0.045, 0.05, 0.055);
		shine = EDGE * (in_it(abs(min(e.x, e.y) - 0.10) - 0.045, wide) * 1.1 + (at.y < 4.9 ? 0.045 : 0.0));
	} else {
		int room = room_of(at.xz + out_of.xz * 0.4);
		vec3 look = normalize(at - CAMERA_POSITION_WORLD);
		vec3 into = vec3(runs_x ? look.x : look.z, look.y, max(-dot(look, out_of), 0.10));
		float glass = 0.0;
		if (room == 0) {
			shine = archive(p, px, c);
		} else if (room == 1) {
			float e = max(px, 0.02);
			float h = padding(p);
			float hu = padding(p + vec2(e, 0.0));
			float hv = padding(p + vec2(0.0, e));
			vec3 u = normalize((VIEW_MATRIX * vec4(runs_x ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0), 0.0)).xyz);
			vec3 v = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
			n = tilted(NORMAL, u, v, h, hu, hv, e);
			float lean = (h - hv) / e;
			c = vec3(0.36, 0.11, 0.17) * (0.35 + 0.65 * smoothstep(-0.12, 0.16, h)) * (0.85 + 0.3 * fbm(p * 3.0));
			shine = c * LAMP[1] * clamp(0.24 + lean * 0.28, 0.02, 0.7);
			vec2 knot = (fract(vec2(p.x + p.y, p.x - p.y) / 1.5 + 0.5) - 0.5) * 1.06;
			c = mix(c, vec3(0.24, 0.05, 0.10), in_it(length(knot) - 0.06, px));
			rough = 0.7;
		} else if (room == 2) {
			shine = servers(p, px, c);
		} else if (room == 3) {
			shine = abacus(p, runs_x ? -63.0 : 8.25, px, c);
		} else if (room == 4) {
			shine = portraits(p, into, px, c);
		} else if (room == 5) {
			shine = meeting(p, into, px, c, glass);
		} else if (room == 6) {
			shine = stamps(p, px, c);
		} else {
			shine = blinds(p, px, c, glass);
		}
		rough = mix(rough, 0.5, glass);
		// round every door and vent: a frame, and the line that says you can go through
		float d = 9.0;
		for (int i = 0; i < 16; i++) {
			if ((GAP[i].z > 0.0) == runs_x && abs(runs_x ? at.z - GAP[i].y : at.x - GAP[i].x) < 0.6) {
				d = min(d, sd_box(vec2(p.x - (runs_x ? GAP[i].x : GAP[i].y), p.y), vec2(abs(GAP[i].z) * 0.5, GAP[i].w), 0.0));
			}
		}
		float frame = in_it(d - 0.26, px);
		c = mix(c, vec3(0.040, 0.045, 0.050) * (0.7 + 0.6 * fbm(p * 3.0)), frame);
		shine *= 1.0 - frame;
		shine += EDGE * in_it(abs(d - 0.09) - 0.045, px) * 1.1;
		if (room != 7) {   // skirting
			float skirt = in_it(p.y - 0.16, px) * (1.0 - frame);
			c = mix(c, vec3(0.022), skirt);
			shine *= 1.0 - skirt;
			n = mix(n, NORMAL, max(frame, skirt));
		}
	}
	NORMAL = normalize(n);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.10;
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
