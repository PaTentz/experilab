// Written by tools/comic/writer from res://assets/shaders/city/arrivals_walls.gdshader: don't change it here. (made from: 1afb1e89d0329c8758a378544941abfa)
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

// Arrivals: where everything lands that was ever flushed. North wall: the gates, somebody just coming out of most of
// them. South wall: who's waiting for them. Off it: passport control and the belt. One end: somebody very big who
// came to meet anyone at all. The other: a goldfish, some years later.
// What Arrivals, the sewer under VERTIGO, shares: where it is, its gates (the pipes), tiles, its ceiling.
// Everything is in the level's own metres: its walls are cut into pieces, the gates aren't.
// What the nine tallest buildings in town share (docs/design/vertigo_look.md): the bright edge, paints, wood, depth behind a pane, digits.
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
const vec3 PAINT[5] = {vec3(0.03, 0.27, 0.28), vec3(0.42, 0.06, 0.22), vec3(0.52, 0.21, 0.02), vec3(0.24, 0.34, 0.03), vec3(0.04, 0.14, 0.42)};
const int SEGMENTS[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111};

// the line along the top of a block: round its roof, and along the top of its walls
float top_line(vec2 p, vec2 whole, float side, float px) {
	if (side > 4.5) {
		return 0.0;
	}
	vec2 e = whole * 0.5 - abs(p);
	float edge = side > 3.5 ? min(e.x, e.y) : whole.y - p.y;
	return in_it(abs(edge - 0.10) - 0.045, px);
}

vec3 boards(vec2 p, float board, vec3 tone, float px) {
	float i = floor(p.y / board);
	float gap = min(fract(p.y / board), 1.0 - fract(p.y / board)) * board;
	return tone * (0.55 + 0.45 * h1(vec2(i, 3.0))) * (0.6 + 0.7 * n2(vec2(p.x * 1.4 + i * 9.0, p.y * 20.0))) * (0.25 + 0.75 * smoothstep(0.0, 0.025 + px, gap));
}

// how far a spot moves when it's that deep behind the pane (look: along the pane, up it, into it)
vec2 behind(vec3 look, float depth) {
	return clamp(look.xy / look.z * depth, vec2(-depth * 1.4), vec2(depth * 1.4));
}

// a lit digit, 1 wide and 2 high round 0
float digit(vec2 p, int n) {
	int on = SEGMENTS[n];
	float d = 9.0;
	if ((on & 1) != 0) d = min(d, sd_line(p, vec2(-0.3, 0.8), vec2(0.3, 0.8)));
	if ((on & 2) != 0) d = min(d, sd_line(p, vec2(0.4, 0.7), vec2(0.4, 0.1)));
	if ((on & 4) != 0) d = min(d, sd_line(p, vec2(0.4, -0.1), vec2(0.4, -0.7)));
	if ((on & 8) != 0) d = min(d, sd_line(p, vec2(-0.3, -0.8), vec2(0.3, -0.8)));
	if ((on & 16) != 0) d = min(d, sd_line(p, vec2(-0.4, -0.1), vec2(-0.4, -0.7)));
	if ((on & 32) != 0) d = min(d, sd_line(p, vec2(-0.4, 0.7), vec2(-0.4, 0.1)));
	if ((on & 64) != 0) d = min(d, sd_line(p, vec2(-0.3, 0.0), vec2(0.3, 0.0)));
	return d - 0.085;
}


const float FLOOR = -6.0;           // how deep
const vec2 LANE = vec2(61.0, 65.0); // the long tunnel, from z to z
const float END = 43.0;             // it goes that far both ways
const float ROOM = 5.0;             // passport control: half as wide, off the tunnel's south side
const float GATE = 5.0;             // a gate every so many metres, one at x = 0
const vec3 GATE_LIGHT[4] = {vec3(1.0, 0.50, 0.13), vec3(0.12, 0.62, 0.72), vec3(0.55, 0.72, 0.10), vec3(1.0, 0.36, 0.20)};

vec3 gate_light(float gate) {
	return GATE_LIGHT[int(h1(vec2(gate, 3.0)) * 3.99)];
}

// old wall tiles, half of them replaced at some point
vec3 tiles(vec2 p, vec2 size, vec3 tone, float px) {
	vec2 cell = vec2(p.x / size.x + 0.5 * mod(floor(p.y / size.y), 2.0), p.y / size.y);
	vec2 f = (0.5 - abs(fract(cell) - 0.5)) * size;
	vec3 c = tone * (0.78 + 0.34 * h1(floor(cell)));
	float seam = smoothstep(0.0, 0.016 + px, min(f.x, f.y));
	return c * mix(1.0, 0.35 + 0.65 * seam, clamp(1.2 - px * 12.0, 0.0, 1.0));
}

// the street from below: ribs, pipes, lamps down the middle. p = the level's x and z; returns its light in `shine`
vec3 ceiling(vec2 p, float px, out vec3 shine) {
	float grime = fbm(p * 0.8);
	vec3 c = vec3(0.060, 0.066, 0.064) * (0.5 + 0.8 * grime);
	vec2 q = vec2(mod(p.x + GATE * 0.5, GATE) - GATE * 0.5, p.y - 0.5 * (LANE.x + LANE.y));
	c *= 0.45 + 0.55 * smoothstep(0.0, 0.10, abs(abs(q.x) - 0.32));   // a rib over every gate
	for (int k = 0; k < 3; k++) {
		float z = q.y + 1.62 - float(k) * 0.34;
		float r = 0.13 - 0.02 * float(k);
		float round_by = sqrt(max(1.0 - z * z / (r * r), 0.0));
		float band = in_it(abs(fract(p.x / 1.7 + float(k) * 0.3) - 0.5) * 1.7 - 0.06, px);
		c = mix(c, (k == 1 ? vec3(0.20, 0.095, 0.045) : vec3(0.085, 0.105, 0.10)) * (0.2 + round_by) * (1.0 + 0.6 * band), in_it(abs(z) - r, px));
	}
	float i = floor(p.x / GATE);
	vec2 m = vec2(p.x - (i + 0.5) * GATE, q.y - 0.35);
	float tube = sd_box(m, vec2(0.95, 0.07), 0.07);
	float on = h1(vec2(i, 8.0)) < 0.16 ? 0.12 : 1.0;   // (some are out)
	c = mix(c, vec3(0.10), in_it(tube - 0.09, px));
	shine = vec3(0.95, 0.70, 0.36) * on * (in_it(tube, px) * 1.2 + 0.10 * exp(-max(tube, 0.0) * 3.0));
	return c;
}


uniform vec4 low_tile : source_color = vec4(0.030, 0.095, 0.085, 1.0);
uniform vec4 high_tile : source_color = vec4(0.205, 0.195, 0.150, 1.0);
uniform vec4 iron : source_color = vec4(0.105, 0.085, 0.070, 1.0);

const float BAND = 1.25;      // dark tiles up to here: whoever fights in front of them shows
const vec2 MOUTH = vec2(2.75, 1.12);   // a gate's middle over the floor, and how wide (half)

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

// a suitcase, 1 wide
void suitcase(inout vec3 c, vec2 p, vec3 tone, float soft) {
	float handle = abs(sd_box(p - vec2(0.0, 0.36), vec2(0.15, 0.10), 0.05)) - 0.025;
	c = mix(c, tone * 0.4, in_it(handle, soft));
	float d = sd_box(p, vec2(0.48, 0.32), 0.07);
	vec3 own = tone * (0.7 + 0.5 * smoothstep(-0.32, 0.32, p.y));
	own = mix(own, tone * 0.35, in_it(min(abs(abs(p.x) - 0.28) - 0.03, abs(d + 0.05) - 0.015), soft));
	own = mix(own, vec3(0.55, 0.50, 0.36), in_it(sd_box(p - vec2(0.05, 0.04), vec2(0.12, 0.08), 0.02), soft));   // stickers
	c = mix(c, own, in_it(d, soft));
}

// a goldfish going right, about 1 long, with a hat on
void goldfish(inout vec3 c, vec2 p, float t, float soft) {
	const vec3 GOLD = vec3(0.95, 0.36, 0.03);
	float wag = 0.10 * sin(t * 6.0);
	vec2 q = p - vec2(-0.42, wag * 0.4);
	float tail = max(abs(q.y - wag * q.x * -2.0) - 0.06 + q.x * 0.75, max(q.x, -q.x - 0.36 - 0.10 * cos(q.y * 14.0)));
	c = mix(c, GOLD * 0.75, in_it(tail, soft));
	c = mix(c, GOLD * 0.7, in_it(length((p - vec2(-0.05, 0.27)) * vec2(1.0, 1.7)) - 0.20, soft));   // the fin on top
	float body = length(p * vec2(0.82, 1.18)) - 0.36;
	vec3 own = GOLD * (0.65 + 0.6 * smoothstep(-0.30, 0.30, p.y));
	own *= 0.85 + 0.15 * step(0.0, sin(p.x * 34.0) * sin(p.y * 34.0 + 1.0)) ;
	c = mix(c, own, in_it(body, soft));
	c = mix(c, vec3(0.75, 0.72, 0.58), in_it(length(p - vec2(0.22, 0.09)) - 0.105, soft));
	c = mix(c, vec3(0.01), in_it(length(p - vec2(0.245, 0.09)) - 0.050, soft));
	c = mix(c, vec3(0.22, 0.04, 0.02), in_it(length((p - vec2(0.405, -0.07)) * vec2(1.3, 1.0)) - 0.035 - 0.02 * sin(t * 3.0), soft));
	vec2 h = p - vec2(0.10, 0.31);
	h = vec2(h.x * 0.98 + h.y * 0.17, h.y * 0.98 - h.x * 0.17);
	c = mix(c, vec3(0.035, 0.030, 0.035), in_it(min(sd_box(h, vec2(0.24, 0.025), 0.02), max(length(h * vec2(1.0, 0.95)) - 0.155, -h.y)), soft));
	float flap = 0.10 * sin(t * 2.0);
	c = mix(c, GOLD * 0.6, in_it(sd_line(p, vec2(0.02, -0.08), vec2(0.04, -0.32 + flap * 0.3)) - 0.05, soft));
}

// a crocodile going right, 1 long: it was small when it was flushed
void crocodile(inout vec3 c, vec2 p, float t, float soft) {
	const vec3 SKIN = vec3(0.12, 0.24, 0.05);
	float open = 0.06 + 0.05 * sin(t * 1.7);
	float d = sd_box(p - vec2(-0.18, 0.0), vec2(0.34, 0.15), 0.13);
	d = melt(d, sd_line(p, vec2(-0.40, 0.0), vec2(-0.85, 0.10 * sin(t * 2.0))) - 0.07, 0.10);
	float jaws = min(sd_line(p, vec2(0.05, 0.06), vec2(0.62, 0.10 + open)), sd_line(p, vec2(0.05, -0.05), vec2(0.58, -0.05 - open))) - 0.06;
	d = melt(d, jaws, 0.05);
	float bumps = length(vec2(mod(p.x, 0.12) - 0.06, p.y - 0.13)) - 0.045;
	d = min(d, max(bumps, abs(p.x + 0.22) - 0.30));
	c = mix(c, SKIN * (0.6 + 0.8 * smoothstep(-0.15, 0.18, p.y)), in_it(d, soft));
	float tooth = max(abs(fract(p.x / 0.09) - 0.5) * 0.09 - 0.022, abs(abs(p.y - 0.01) - 0.04 - open * 0.55) - 0.03);
	c = mix(c, vec3(0.60, 0.56, 0.42), in_it(max(tooth, abs(p.x - 0.38) - 0.20), soft));
	c = mix(c, vec3(0.02, 0.02, 0.025), in_it(sd_box(p - vec2(0.10, 0.17), vec2(0.13, 0.05), 0.03), soft));   // sunglasses
}

// which one's on the sign: 0 fish, 1 sock, 2 key, 3 tooth, 4 a ring
float wanted(vec2 p, int n) {
	if (n == 0) return min(length(p * vec2(0.75, 1.3)) - 0.22, max(abs(p.y) + p.x * 0.9 + 0.12, -p.x - 0.42));
	if (n == 1) return min(sd_box(p - vec2(-0.05, 0.10), vec2(0.10, 0.24), 0.04), sd_box(p - vec2(0.06, -0.16), vec2(0.21, 0.10), 0.09));
	if (n == 2) return min(abs(length(p - vec2(-0.18, 0.0)) - 0.12) - 0.04, min(sd_line(p, vec2(-0.06, 0.0), vec2(0.34, 0.0)), min(sd_line(p, vec2(0.32, 0.0), vec2(0.32, -0.12)), sd_line(p, vec2(0.20, 0.0), vec2(0.20, -0.10)))) - 0.035);
	if (n == 3) return max(melt(length(p - vec2(0.0, 0.10)) - 0.20, min(sd_line(p, vec2(-0.11, 0.05), vec2(-0.13, -0.24)), sd_line(p, vec2(0.11, 0.05), vec2(0.13, -0.24))) - 0.06, 0.06), -length(p - vec2(0.0, 0.34)) + 0.07);
	return min(abs(length(p - vec2(0.0, -0.06)) - 0.17) - 0.03, abs(p.x) + abs(p.y - 0.19) - 0.10);
}

void gates(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float i = floor(p.x / GATE + 0.5);
	vec2 m = vec2(p.x - i * GATE, p.y);
	float a = h1(vec2(i, 1.0));
	vec3 light = gate_light(i);
	vec2 q = m - vec2(0.0, MOUTH.x);
	float r = length(q);
	float d = r - MOUTH.y;
	// what runs out of it
	float run = abs(m.x + 0.05 * sin(p.y * 5.0 + TIME * 3.0)) - 0.20 - 0.05 * n2(vec2(p.y * 2.0 + TIME * 4.0, i));
	float wet = in_it(max(run, m.y - MOUTH.x), max(soft, 0.03));
	float streak = n2(vec2(m.x * 22.0, p.y * 1.6 + TIME * 5.0));
	c = mix(c, mix(vec3(0.02, 0.10, 0.10), vec3(0.16, 0.34, 0.30), streak * streak), wet * 0.8);
	// the rim, its bolts
	float grime = fbm(p * 2.0);
	float rim = abs(d - 0.13) - 0.17;
	c *= 1.0 - 0.45 * in_it(d - 0.42, 0.25);
	c = mix(c, iron.rgb * 1.7 * (0.5 + 0.8 * grime) * (0.5 + 1.2 * smoothstep(0.17, -0.05, abs(d - 0.10))), in_it(rim, soft));
	shine += light * 0.22 * in_it(abs(d - 0.02) - 0.025, soft);   // (its inner edge catches the light)
	float bolt = length(vec2(abs(fract(atan(q.y, q.x) / TAU * 12.0) - 0.5) * r * 0.5236, d - 0.17)) - 0.045;
	c = mix(c, iron.rgb * 4.0, in_it(bolt, soft) * clamp(1.3 - px * 14.0, 0.0, 1.0));
	// its number
	vec2 n = m - vec2(0.0, 4.50);
	float plate = sd_box(n, vec2(0.62, 0.27), 0.06);
	c = mix(c, vec3(0.012, 0.014, 0.016), in_it(plate, soft));
	int number = int(i) + 9;
	float lit = min(digit((n + vec2(0.22, 0.0)) / 0.20, number / 10), digit((n - vec2(0.22, 0.0)) / 0.20, number % 10)) * 0.20;
	shine += light * (0.9 * in_it(lit, soft) + 0.05 * in_it(plate, soft));
	shine += light * 0.07 * exp(-max(d, 0.0) * 1.6) * smoothstep(0.5 * GATE, 1.3, abs(m.x)) * step(0.30, d);
	if (d > 0.0) {
		return;
	}
	// into the pipe: where the look meets its side
	vec2 v = behind(into, 1.0);
	float aa = dot(v, v) + 1e-3;
	float bb = dot(q, v);
	float deep = (-bb + sqrt(max(bb * bb - aa * (dot(q, q) - MOUTH.y * MOUTH.y), 0.0))) / aa;
	vec3 seen = light * (0.11 + 0.10 * fract(deep / 0.7)) * exp(-deep * 0.16);
	seen += light * 0.75 * smoothstep(2.0, 9.0, deep);
	vec2 hit = q + v * deep;
	seen = mix(seen, vec3(0.03, 0.16, 0.15) + light * 0.14 * n2(vec2(hit.x * 6.0, deep * 2.0 + TIME * 4.0)), smoothstep(-0.60, -0.75, hit.y));
	// whoever's landing
	vec2 w = q + v * 0.45;
	float bob = 0.06 * sin(TIME * 1.4 + a * 40.0);
	float near = max(soft, 0.012);
	vec3 with = seen;
	if (a < 0.46) {
		float go = 0.16 * sin(TIME * 0.5 + a * 60.0);
		goldfish(with, (w - vec2(go, 0.10 + bob)) / 1.35, TIME + a * 9.0, near / 1.35);
		suitcase(with, (w - vec2(go + 0.08, -0.60 + bob)) / 0.62, PAINT[int(a * 10.9)] * 1.3, near / 0.62);
	} else if (a < 0.60) {
		crocodile(with, (w - vec2(-0.10, -0.05 + bob)) / 1.25, TIME + a * 9.0, near / 1.25);
		suitcase(with, (w - vec2(-0.30, -0.62 + bob * 0.5)) / 0.62, PAINT[1] * 1.2, near / 0.62);
	} else if (a < 0.76) {   // somebody who went after their ring
		vec2 s = w - vec2(0.0, -0.86);
		with *= 1.0 - 0.94 * in_it(somebody(s / 1.45, fract(a * 17.0), TIME * 0.35) * 1.45, near);
		suitcase(with, (w - vec2(0.55, -0.66)) / 0.50, PAINT[4] * 1.3, near / 0.50);
	} else {                 // only eyes, so far
		with = seen * 0.16;
		vec2 turn = clamp(-v * 0.10, vec2(-0.06), vec2(0.06));
		for (int k = 0; k < 4; k++) {
			float b = h1(vec2(i, float(k) + 5.0));
			vec2 e = w - vec2((float(k) - 1.5) * 0.46, 0.45 * (b - 0.5) + 0.08);
			float lid = mix(9.0, 1.0, step(0.05, abs(fract(TIME * 0.14 + b * 7.0) - 0.5)));
			float eye = length(vec2(abs(e.x) - 0.10, e.y * lid)) - 0.075;
			with = mix(with, vec3(0.75, 0.70, 0.22), in_it(eye, near));
			with = mix(with, vec3(0.01), in_it(length(vec2(abs(e.x) - 0.10, e.y) - turn * 0.6) - 0.030, near) * in_it(eye, near));
		}
	}
	float in_pipe = in_it(d, soft);
	shine = mix(shine, with * 0.95, in_pipe);
	c = mix(c, vec3(0.005), in_pipe);
}

void waiting(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float i = floor(p.x / GATE + 0.5);
	vec2 q = vec2(p.x - i * GATE, p.y - 2.55);
	float d = sd_box(q, vec2(2.08, 1.02), 0.16);
	c *= 1.0 - 0.4 * in_it(d - 0.20, 0.18);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	shine += vec3(0.75, 0.52, 0.22) * 0.05 * exp(-max(d, 0.0) * 2.0);
	if (d > 0.0) {
		return;
	}
	vec2 far = q + behind(into, 1.3);
	vec2 near = q + behind(into, 0.5);
	vec3 seen = vec3(0.62, 0.43, 0.17) * (0.30 + 0.45 * smoothstep(-1.0, 1.1, far.y));
	seen *= 0.86 + 0.14 * step(0.0, sin(far.x * 9.0));
	float clock = length(far - vec2(1.25 * (h1(vec2(i, 2.0)) - 0.5), 0.72)) - 0.17;
	seen = mix(seen, vec3(0.10, 0.07, 0.03), in_it(abs(clock) - 0.02, soft));
	float seats = min(abs(far.y + 0.62) - 0.05, max(abs(abs(mod(far.x, 0.8) - 0.4) - 0.28) - 0.03, far.y + 0.62));
	seen *= 1.0 - 0.6 * in_it(seats, soft);
	for (int k = 0; k < 3; k++) {
		float b = h1(vec2(i * 3.0 + float(k), 12.0 + step(p.x, 0.0)));
		if (b < 0.16) {
			continue;   // gone home
		}
		vec2 s = near - vec2((float(k) - 1.0) * 1.28 + 0.25 * (b - 0.5), -1.12);
		float tall = 1.10 + 0.28 * fract(b * 31.0);
		float who = somebody(s / tall, fract(b * 13.0), TIME * 0.22) * tall;
		seen = mix(seen, vec3(0.030, 0.020, 0.014), in_it(who, max(soft, 0.015)));
		if (b > 0.34) {   // their sign: who they came for
			vec2 g = s - vec2(0.04, tall * 0.60 + 0.03 * sin(TIME * 0.8 + b * 30.0));
			float tip = 0.10 * sin(b * 50.0);
			g += vec2(g.y, -g.x) * tip;
			float board = sd_box(g, vec2(0.36, 0.25), 0.02);
			seen = mix(seen, vec3(0.62, 0.57, 0.42), in_it(board, soft));
			seen = mix(seen, vec3(0.06, 0.04, 0.03), in_it(wanted(g / 0.62, int(fract(b * 57.0) * 4.99)) * 0.62, soft));
		}
	}
	// a reflection, so it's glass
	seen += vec3(0.05, 0.07, 0.06) * smoothstep(0.35, 0.0, abs(fract((q.x + q.y * 0.6 + behind(into, 0.3).x) * 0.23) - 0.5));
	float pane = in_it(d, soft);
	seen *= 1.0 - 0.8 * in_it(abs(abs(q.x) - 0.70) - 0.025, soft);
	shine = mix(shine, seen * vec3(0.62, 0.55, 0.46), pane);
	c = mix(c, vec3(0.005), pane);
}

// the belt, round and round. nobody has ever found theirs
void belt(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	vec2 q = vec2(p.x, p.y - 2.20);
	float d = sd_box(q, vec2(3.45, 0.95), 0.10);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	float stripes = step(0.5, fract((p.x + p.y) / 0.5));
	float edge = in_it(abs(p.y - 1.08) - 0.09, soft) * in_it(abs(p.x) - 3.5, soft);
	c = mix(c, mix(vec3(0.02), vec3(0.50, 0.30, 0.03), stripes), edge);
	if (d > 0.0) {
		return;
	}
	vec2 w = q + behind(into, 0.45);
	vec3 seen = vec3(0.10, 0.27, 0.27) * (0.25 + 0.5 * smoothstep(-0.9, 1.0, w.y));
	float roll = w.x - TIME * 0.7;
	float top = w.y + 0.62;
	seen = mix(seen, vec3(0.035, 0.037, 0.040) * (0.6 + 0.8 * step(0.08, fract(roll / 0.45))), in_it(top, soft));
	float i = floor(roll / 1.5);
	float a = h1(vec2(i, 31.0));
	vec2 b = vec2(roll - (i + 0.5) * 1.5, top);
	if (a < 0.58) {
		float big = 0.80 + 0.35 * fract(a * 9.0);
		suitcase(seen, (b - vec2(0.0, 0.32 * big)) / big, PAINT[int(fract(a * 17.0) * 4.99)] * 1.6 + 0.02, soft / big);
	} else if (a < 0.72) {    // somebody asleep. it's their third time round
		float body = melt(sd_box(b - vec2(-0.08, 0.14), vec2(0.42, 0.13), 0.12), length(b - vec2(0.45, 0.17)) - 0.14, 0.05);
		seen = mix(seen, vec3(0.28, 0.10, 0.20) * (0.8 + 0.4 * step(0.0, sin(b.x * 30.0))), in_it(body, soft));
		seen = mix(seen, vec3(0.24, 0.34, 0.16), in_it(length(b - vec2(0.45, 0.17)) - 0.13, soft));
	} else if (a < 0.86) {    // a coffin, on time
		float box = max(abs(b.y - 0.20) - 0.20, abs(b.x) - 0.62 + 0.35 * abs(b.x - 0.25) * step(0.25, b.x));
		seen = mix(seen, vec3(0.20, 0.105, 0.045) * (0.7 + 0.5 * n2(b * vec2(3.0, 30.0))), in_it(box, soft));
		seen = mix(seen, vec3(0.50, 0.34, 0.08), in_it(min(sd_line(b, vec2(0.16, 0.08), vec2(0.16, 0.32)), sd_line(b, vec2(0.06, 0.24), vec2(0.26, 0.24))) - 0.02, soft));
	} else {                  // a goldfish bowl, unattended
		float bowl = length(b - vec2(0.0, 0.34)) - 0.34;
		seen = mix(seen, vec3(0.06, 0.26, 0.34), in_it(bowl, soft) * 0.8);
		vec3 fish = seen;
		goldfish(fish, (b - vec2(0.0, 0.30)) / 0.42, TIME + a * 20.0, soft / 0.42);
		seen = mix(seen, fish, in_it(bowl, soft));
	}
	float flap = smoothstep(2.75, 2.80, abs(w.x));   // rubber strips at both ends
	seen = mix(seen, vec3(0.030, 0.034, 0.030) * (0.5 + step(0.12, fract((w.x + 0.03 * sin(TIME + w.y)) / 0.22))), flap * step(0.0, top));
	float pane = in_it(d, soft);
	shine = mix(shine, seen * 0.8, pane);
	c = mix(c, vec3(0.005), pane);
}

// passport control: a booth each side of the door
void booths(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - 3.25, p.y - 2.15);
	float d = sd_box(q, vec2(1.05, 0.95), 0.10);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	c = mix(c, vec3(0.15, 0.085, 0.04), in_it(sd_box(q + vec2(0.0, 1.12), vec2(1.25, 0.10), 0.03), soft));
	if (d > 0.0) {
		return;
	}
	vec2 w = vec2((p.x - side * 3.25), q.y) + behind(into, 0.5);
	vec3 seen = vec3(0.16, 0.46, 0.50) * (0.35 + 0.5 * smoothstep(-0.8, 1.0, w.y));
	vec2 s = w - vec2(0.0, -0.95);
	float stamp = abs(fract(TIME * 0.45 + side * 0.2) * 2.0 - 1.0);
	float who = melt(sd_box(s - vec2(0.0, 0.40), vec2(0.42, 0.48), 0.25), length(s - vec2(0.0, 1.10)) - 0.27, 0.05);
	who = melt(who, sd_line(s, vec2(0.30, 0.65), vec2(0.62, 0.28 + 0.45 * stamp * stamp)) - 0.07, 0.06);
	vec3 skin = side > 0.0 ? vec3(0.23, 0.36, 0.14) : vec3(0.36, 0.17, 0.27);
	seen = mix(seen, skin * 0.8, in_it(who, soft));
	seen = mix(seen, vec3(0.03, 0.05, 0.11), in_it(max(who, s.y - 0.80), soft));
	seen = mix(seen, vec3(0.03, 0.05, 0.11), in_it(min(sd_box(s - vec2(0.0, 1.33), vec2(0.34, 0.11), 0.05), sd_box(s - vec2(0.0, 1.22), vec2(0.38, 0.03), 0.02)), soft));
	seen = mix(seen, vec3(0.60, 0.40, 0.08), in_it(length(s - vec2(0.0, 1.33)) - 0.05, soft));
	vec2 turn = clamp(-into.xy / into.z * 0.05, vec2(-0.05), vec2(0.05));
	for (int k = 0; k < 3; k++) {   // three eyes: one for the picture, one for you, one for the clock
		vec2 e = s - vec2((float(k) - 1.0) * 0.16, 1.09 + (k == 1 ? 0.04 : 0.0));
		seen = mix(seen, vec3(0.75, 0.70, 0.45), in_it(length(e) - 0.065, soft));
		seen = mix(seen, vec3(0.01), in_it(length(e - turn) - 0.03, soft));
	}
	seen = mix(seen, vec3(0.02), in_it(sd_line(s, vec2(-0.10, 0.94), vec2(0.10, 0.94)) - 0.012, soft));
	seen = mix(seen, vec3(0.12, 0.07, 0.035), in_it(s.y - 0.20, soft));
	seen *= 1.0 - 0.75 * in_it(abs(p.x - side * 3.25) - 0.02, soft) * step(0.45, q.y);
	float pane = in_it(d, soft);
	shine = mix(shine, seen * 0.85, pane);
	c = mix(c, vec3(0.005), pane);
}

// west: it came to meet anyone. it isn't picky
void big_one(vec2 q, vec2 turn, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.012);
	float breath = 0.03 * sin(TIME * 0.9);
	vec3 skin = vec3(0.075, 0.150, 0.085) * (0.5 + 0.8 * fbm(q * 2.3));
	skin *= 0.55 + 0.6 * smoothstep(-2.0, 1.8, q.y);
	vec3 own = skin;
	vec2 m = vec2(abs(q.x), q.y);
	for (int k = 0; k < 3; k++) {
		vec2 e = q - vec2((float(k) - 1.0) * 1.06, 1.12 + (k == 1 ? 0.30 : 0.0) + breath);
		float r = k == 1 ? 0.50 : 0.38;
		float lid = mix(0.12, 1.0, step(0.035, abs(fract(TIME * 0.09 + float(k) * 0.03) - 0.5)));
		own *= 1.0 - 0.45 * in_it(length(e) - r - 0.06, 0.12);
		float eye = length(vec2(e.x, e.y / lid)) - r;
		own = mix(own, vec3(0.78, 0.70, 0.30) * (0.65 + 0.45 * smoothstep(r, 0.0, length(e))), in_it(eye, soft));
		own = mix(own, vec3(0.01), in_it(max(length((e - turn * r * 0.45) * vec2(1.9, 1.0)) - r * 0.52, eye), soft));
	}
	float curve = q.y + 0.42 - 0.17 * q.x * q.x - breath;   // the smile
	float mouth = max(abs(curve) - 0.52 * sqrt(max(1.0 - q.x * q.x / 2.9, 0.0)), abs(q.x) - 1.68);
	own = mix(own, vec3(0.045, 0.006, 0.014), in_it(mouth, soft));
	float i = floor(q.x / 0.27);
	float x = (fract(q.x / 0.27) - 0.5) * 0.27;
	float long = 0.36 + 0.14 * h1(vec2(i, 2.0));
	float up = max(abs(x) * 2.6 - (curve - 0.52 + long) * 0.9, 0.5 * abs(x) - 0.07);
	float low = max(abs(x) * 2.6 - (long - 0.52 - curve) * 0.9, 0.5 * abs(x) - 0.07);
	float teeth = min(up, low) * 0.4;
	own = mix(own, vec3(0.62, 0.55, 0.36) * (0.55 + 0.5 * smoothstep(0.1, 0.5, abs(curve))), in_it(max(teeth, mouth), soft));
	// its fingers, round the sign
	for (int k = 0; k < 3; k++) {
		float f = sd_line(m, vec2(1.42, -1.42 - float(k) * 0.20), vec2(1.02, -1.40 - float(k) * 0.20)) - 0.095;
		own = mix(own, skin * 2.1, in_it(f, soft));
		own = mix(own, vec3(0.40, 0.36, 0.22), in_it(length((m - vec2(1.00, -1.38 - float(k) * 0.20)) * vec2(1.0, 1.5)) - 0.055, soft));
	}
	c = own;
	shine = own * 0.75;
}

// east: you were six. it wasn't dead
void grown(vec2 q, vec2 turn, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.012);
	vec3 water = vec3(0.02, 0.15, 0.17) * (0.6 + 0.7 * fbm(q * 1.2 + vec2(TIME * 0.1, TIME * 0.3)));
	vec3 own = water;
	vec2 m = vec2(abs(q.x), q.y);
	float fins = length((m - vec2(1.75, -0.55 + 0.10 * sin(TIME * 1.2))) * vec2(0.8, 1.5)) - 0.50;
	own = mix(own, vec3(0.55, 0.17, 0.02) * (0.7 + 0.3 * sin(atan(m.y + 0.5, 1.4 - m.x) * 22.0)), in_it(fins, soft));
	float body = length((q - vec2(0.0, -0.05)) * vec2(1.06, 0.98)) - 1.75;
	vec2 cell = vec2(q.x / 0.42 + 0.5 * mod(floor(q.y / 0.30), 2.0), q.y / 0.30);
	float scale = abs(length((fract(cell) - vec2(0.5, 0.95)) * vec2(0.42, 0.40)) - 0.24) - 0.012;
	vec3 gold = vec3(0.88, 0.31, 0.03) * (0.40 + 0.65 * smoothstep(-1.8, 1.4, q.y)) * (0.85 + 0.3 * fbm(q * 2.0));
	gold *= 1.0 - 0.35 * in_it(scale, soft) * smoothstep(0.4, 1.5, length(q));
	own = mix(own, gold, in_it(body, soft));
	vec2 e = m - vec2(0.98, 0.50);
	own *= 1.0 - 0.4 * in_it(length(e) - 0.66, 0.12);
	own = mix(own, vec3(0.80, 0.74, 0.52), in_it(length(e) - 0.60, soft));
	vec2 look = vec2(turn.x * sign(q.x), turn.y);
	own = mix(own, vec3(0.42, 0.18, 0.02), in_it(length(e - look * 0.24) - 0.36, soft));
	own = mix(own, vec3(0.008), in_it(length(e - look * 0.28) - 0.25, soft));
	float o = 0.13 + 0.13 * (0.5 + 0.5 * sin(TIME * 1.1));   // it's saying something
	vec2 k = q - vec2(0.0, -0.72);
	float lips = length(k * vec2(0.85, 1.0)) - o;
	own = mix(own, vec3(0.80, 0.30, 0.10), in_it(lips - 0.15, soft));
	own = mix(own, vec3(0.06, 0.012, 0.01), in_it(lips, soft));
	vec2 b = vec2(q.x - 1.25 * sin(floor(q.y * 0.4) * 3.0), mod(q.y - TIME * 0.7, 1.6) - 0.8);   // bubbles
	own += vec3(0.10, 0.28, 0.28) * in_it(abs(length(b) - 0.10) - 0.012, soft);
	c = own * 0.6;
	shine = own * 0.75;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec3 c = vec3(0.02);
	vec3 shine = vec3(0.0);
	if (abs(out_of.y) < 0.5) {
		vec3 along = cross(vec3(0.0, 1.0, 0.0), out_of);
		vec2 p = vec2(dot(at, along), at.y - FLOOR);
		float px = max(length(dFdx(at)), length(dFdy(at))) * 0.75;
		float soft = max(px, 0.010);
		vec3 look = normalize(-VIEW);
		vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
		float grime = fbm(p * 0.8 + out_of.xz * 9.0);
		c = p.y < BAND ? tiles(p, vec2(0.5, 0.25), low_tile.rgb, px) : tiles(p, vec2(0.25, 0.25), high_tile.rgb, px);
		c *= 0.45 + 0.85 * grime;
		c *= 1.0 - 0.5 * smoothstep(0.55, 0.75, fbm(vec2(p.x * 2.2, p.y * 0.35) + 4.0));   // it ran down the wall for years
		c = mix(c, vec3(0.42, 0.21, 0.025) * (0.6 + 0.6 * grime), in_it(abs(p.y - BAND) - 0.05, soft));
		c *= 0.35 + 0.65 * smoothstep(0.0, 0.5, p.y);
		float mid = 0.5 * (LANE.x + LANE.y);
		if (abs(out_of.x) > 0.5) {
			if (abs(at.x) > END - 0.5) {
				vec2 q = vec2(p.x - mid * sign(along.z), p.y - 2.5);
				vec3 from = CAMERA_POSITION_WORLD - vec3(at.x, FLOOR + 3.4, mid);
				vec2 turn = vec2(dot(from, along), from.y) / (length(from) * 0.6 + 1.0);
				turn /= max(length(turn), 1.0);
				if (at.x < 0.0) {
					big_one(q, turn, px, c, shine);
				} else {
					grown(q, turn, px, c, shine);
				}
				float rim = sd_box(q, vec2(2.0, 2.5), 0.9);   // the pipe it's in
				float edge = in_it(-rim - 0.12, soft);
				c = mix(c, iron.rgb * (0.4 + 0.7 * grime), edge);
				shine *= 1.0 - edge;
			} else {
				belt(vec2(p.x - 69.0 * sign(along.z), p.y), into, px, c, shine);
			}
		} else if (out_of.z > 0.0) {
			gates(p, into, px, c, shine);
		} else if (at.z < LANE.y + 1.0) {
			waiting(p, into, px, c, shine);
		} else {
			booths(p, into, px, c, shine);
		}
		c *= 1.0 - 0.5 * smoothstep(4.6, 5.0, p.y);
	}
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.15;
	EMISSION = shine + c * 0.12;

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
