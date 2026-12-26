// Written by tools/comic/writer from res://assets/shaders/city/fossils.gdshader: don't change it here. (made from: 15d7fee4edb4b3471e2cf4f6cde684cd)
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

// The Museum of People Who Stood Still: the dig's two long walls, earth with somebody big in each side. World-aligned.
// North wall: outside a fish that caught the bus, inside somebody still on hold. South wall: inside a queue, outside
// a worm with 22 shoes.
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


const float MIDDLE = 56.0;   // the walls' middle (x), their foot (y) and how high they are
const float FOOT = -6.0;
const float TALL = 13.0;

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

vec3 cloth(float a) {
	return a < 0.3 ? vec3(0.62, 0.24, 0.03) : (a < 0.55 ? vec3(0.03, 0.34, 0.33) : (a < 0.8 ? vec3(0.50, 0.07, 0.26) : vec3(0.36, 0.42, 0.04)));
}

// a spine from x = a to b along the curve y: its discs
float spine(vec2 p, float y, float a, float b, float step_by, float r) {
	float along = (fract(p.x / step_by) - 0.5) * step_by;
	float d = min(sd_box(vec2(along, p.y - y), vec2(step_by * 0.36, r), r * 0.35), sd_box(vec2(along, p.y - y - r), vec2(step_by * 0.12, r * 0.75), 0.05));
	return max(min(d, abs(p.y - y) - r * 0.35), max(a - p.x, p.x - b));
}

void on_hold(vec2 p, vec2 turn, inout float d, inout float holes, inout float eyes, out float light, out float thing, out vec3 hue) {
	vec2 q = (p - vec2(15.2, 7.4)) / 3.6;
	q = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * q;
	float e;
	float h;
	d = skull_at(q, e, h) * 3.6;
	eyes = e * 3.6;
	holes = h * 3.6;
	light = spark(q, turn);
	d = min(d, spine(p, 5.0 + 0.10 * (p.x - 4.0), -4.5, 11.5, 0.95, 0.42));
	float bent = p.x + 0.045 * (p.y - 5.4) * (p.y - 5.4);
	float rib = abs(fract(bent / 1.45) - 0.5) * 1.45 - 0.20;
	d = min(d, max(rib, max(length((p - vec2(5.2, 5.5)) * vec2(0.80, 1.0)) - 4.3, 0.0)));
	d = min(d, abs(length((p - vec2(-5.6, 4.6)) * vec2(1.0, 0.75)) - 1.45) - 0.42);
	d = min(d, min(bone(p, vec2(-6.3, 5.4), vec2(-12.6, 9.6), 0.62), bone(p, vec2(-13.2, 9.4), vec2(-18.8, 3.6), 0.52)));
	d = min(d, min(bone(p, vec2(-6.3, 3.6), vec2(-12.6, 3.3), 0.62), bone(p, vec2(-13.5, 3.2), vec2(-19.6, 1.5), 0.52)));
	for (int i = 0; i < 4; i++) {   // toes, fingers
		float f = float(i);
		d = min(d, min(bone(p, vec2(-19.4, 3.6 + f * 0.32), vec2(-20.6 + f * 0.12, 4.4 + f * 0.42), 0.17), bone(p, vec2(-20.2, 1.2 + f * 0.30), vec2(-21.3 + f * 0.1, 1.5 + f * 0.48), 0.17)));
		d = min(d, min(bone(p, vec2(9.9, 10.1 - f * 0.45), vec2(11.4, 9.7 - f * 0.62), 0.17), bone(p, vec2(-1.9, 1.5 - f * 0.1), vec2(-3.4, 2.2 - f * 0.48), 0.16)));
	}
	d = min(d, min(bone(p, vec2(9.0, 8.4), vec2(4.6, 11.4), 0.52), bone(p, vec2(5.0, 11.7), vec2(9.6, 10.2), 0.42)));
	d = min(d, min(bone(p, vec2(8.6, 2.6), vec2(3.8, 1.2), 0.52), bone(p, vec2(3.2, 1.2), vec2(-1.6, 1.4), 0.42)));
	// the phone: the only thing here that still works
	thing = sd_line(p, vec2(10.9, 9.9), vec2(10.9, 5.8)) - 0.34;
	thing = min(thing, min(sd_box(p - vec2(11.3, 9.9), vec2(0.72, 0.62), 0.30), sd_box(p - vec2(11.3, 5.8), vec2(0.72, 0.62), 0.30)));
	float t = clamp((p.x - 10.9) / 7.0, 0.0, 1.0);
	thing = min(thing, max(abs(p.y - mix(5.2, 1.6, t) + 2.2 * t * (1.0 - t) - 0.30 * sin(t * 62.0)) * 0.36 - 0.07, max(10.9 - p.x, p.x - 17.9)));
	thing = min(thing, max(sd_box(p - vec2(19.2, 1.3), vec2(1.6, 1.0), 0.35), 0.0 - length(p - vec2(19.2, 1.3)) + 0.55));
	hue = vec3(0.66, 0.26, 0.02);
}

void queue(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue) {
	float i = floor(p.x / 3.66);
	float a = h1(vec2(i, 3.0));
	float b = h1(vec2(i, 19.0));
	float s = 0.62 + 0.62 * a;
	vec2 q = vec2((fract(p.x / 3.66) - 0.5) * 3.66 + 0.15 * (b - 0.5), p.y - 0.35) / s;
	float e;
	float h;
	vec2 sk = (q - vec2(0.25 * (b - 0.5), 8.1)) / 1.02;
	d = skull_at(sk, e, h) * 1.02;
	eyes = e;
	holes = h;
	light = spark(sk, turn);
	float up = (fract(q.y / 0.42) - 0.5) * 0.42;
	d = min(d, max(min(sd_box(vec2(q.x, up), vec2(0.20, 0.15), 0.05), abs(q.x) - 0.08), max(3.7 - q.y, q.y - 7.2)));
	float rib = abs(fract((q.y + 0.22 * q.x * q.x) / 0.46) - 0.5) * 0.46 - 0.085;
	d = min(d, max(rib, length((q - vec2(0.0, 5.75)) * vec2(1.0, 0.82)) - 1.12));
	vec2 m = vec2(abs(q.x), q.y);
	d = min(d, abs(length((m - vec2(0.36, 3.65)) * vec2(1.0, 1.15)) - 0.34) - 0.13);
	d = min(d, bone(m, vec2(0.45, 3.4), vec2(0.52, 1.95), 0.21));
	d = min(d, min(bone(m, vec2(0.52, 1.75), vec2(0.45, 0.35), 0.17), bone(m, vec2(0.42, 0.12), vec2(0.88, 0.08), 0.13)));
	d = min(d, min(bone(m, vec2(1.02, 6.7), vec2(1.35, 5.2), 0.17), bone(m, vec2(1.35, 5.05), vec2(1.18, 3.7), 0.14)));
	// what's left of their things
	thing = 99.0;
	float k = floor(b * 5.0);
	if (k < 1.0) {          // a bowler
		thing = min(sd_box(q - vec2(0.0, 9.0), vec2(1.15, 0.09), 0.08), max(length(q - vec2(0.0, 9.05)) - 0.78, 9.0 - q.y));
	} else if (k < 2.0) {   // a top hat
		thing = min(sd_box(q - vec2(0.0, 9.0), vec2(1.1, 0.09), 0.08), sd_box(q - vec2(0.0, 9.7), vec2(0.62, 0.75), 0.05));
	} else if (k < 3.0) {   // a tie
		thing = max(abs(q.x) - 0.10 - 0.07 * (7.0 - q.y), max(q.y - 7.0, 4.4 - q.y + abs(q.x)));
	} else if (k < 4.0) {   // a suitcase
		thing = min(sd_box(q - vec2(1.2, 2.75), vec2(0.42, 0.62), 0.10), abs(length(q - vec2(1.2, 3.45)) - 0.17) - 0.045);
	} else {                // an umbrella, up, to be safe
		vec2 u = q - vec2(1.25, 9.3);
		thing = max(length(u * vec2(1.0, 1.3)) - 1.35, -u.y - 0.10 * abs(sin(u.x * 5.5)));
		thing = min(thing, sd_line(q, vec2(1.25, 3.6), vec2(1.25, 9.4)) - 0.045);
	}
	hue = cloth(fract(a * 7.7));
	d *= s;
	holes *= s;
	eyes *= s;
	thing *= s;
}

void caught_the_bus(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue, inout vec3 c, float px) {
	// the bus, inside
	vec2 q = p - vec2(2.5, 6.6);
	thing = sd_box(q, vec2(6.2, 2.1), 0.5);
	hue = vec3(0.62, 0.34, 0.03);
	vec2 w = vec2((fract((q.x + 6.0) / 2.0) - 0.5) * 2.0, q.y - 0.55);
	float i = floor((q.x + 6.0) / 2.0);
	float pane = max(sd_box(w, vec2(0.80, 0.78), 0.15), abs(q.x) - 5.9);
	float e;
	float h;
	vec2 sk = (w - vec2(0.12 * sin(i * 4.0), -0.10)) / 0.52;
	float head = skull_at(sk, e, h) * 0.52;
	vec3 inside = vec3(0.10, 0.065, 0.02) + vec3(0.30, 0.16, 0.03) * smoothstep(0.8, -0.8, w.y);
	vec3 one = bone_look(head, p, 0.2);
	one *= 1.0 - 0.9 * in_it(min(e, h) * 0.52, max(px, 0.02));
	inside = mix(inside, one, in_it(head, max(px, 0.02)) * step(0.18, h1(vec2(i, 8.0))));
	float wheel = length(vec2(abs(q.x) - 3.8, q.y + 2.1)) - 0.85;
	vec3 bus = hue * (0.6 + 0.6 * fbm(p * 1.3)) * (1.0 - 0.45 * in_it(abs(q.y + 0.75) - 0.10, max(px, 0.02)));
	bus = mix(bus, inside, in_it(pane, max(px, 0.02)));
	c = mix(c, bus, in_it(thing, max(px, 0.03)));
	c = mix(c, vec3(0.02) + vec3(0.10) * in_it(wheel + 0.55, 0.05), in_it(wheel, max(px, 0.03)));
	thing = 99.0;
	// the fish, round it
	float y = 10.6 - 0.016 * (p.x - 1.0) * (p.x - 1.0);
	d = spine(p, y, -9.0, 19.0, 1.15, 0.50);
	float bent = p.x - 0.030 * (p.y - 10.0) * (p.y - 10.0);
	float belly = 1.2 + 0.030 * (p.x - 1.0) * (p.x - 1.0);
	d = min(d, max(abs(fract(bent / 2.0) - 0.5) * 2.0 - 0.20, max(max(p.y - y, belly - p.y), max(-8.5 - p.x, p.x - 15.5))));
	vec2 f = p - vec2(19.0, 5.6);   // the tail
	d = min(d, max(abs(fract(atan(f.y, f.x + 0.6) / 0.31) - 0.5) * 0.31 * length(f) - 0.12, max(length(f) - 4.6, abs(abs(f.y) - 0.9 * f.x - 0.4) - 1.5)));
	// the head: a jaw on either side of nothing, and one eye
	float top = max(length((p - vec2(-10.5, 7.2)) * vec2(0.42, 1.0)) - 4.2, 6.3 + 0.10 * (p.x + 14.0) - p.y);
	float low = max(abs(p.y - 3.4 + 0.10 * (p.x + 20.0) - 0.02 * (p.x + 14.0) * (p.x + 14.0)) - 0.65, max(-20.5 - p.x, p.x + 8.5));
	top = max(top, -20.6 - p.x);
	d = min(d, min(top, low));
	float tooth = abs(fract(p.x / 0.9) - 0.5) * 0.9;
	float gum = 6.4 + 0.10 * (p.x + 14.0);
	d = min(d, max(tooth + 0.05 - 0.43 * clamp((p.y - gum + 1.5) / 1.5, 0.0, 1.0), max(p.y - gum, max(-20.2 - p.x, p.x + 10.0))));
	eyes = length(p - vec2(-11.4, 8.8)) - 1.15;
	light = smoothstep(0.48, 0.36, length(p - vec2(-11.4, 8.8) - turn * 0.6));
	holes = 99.0;
}

void in_shoes(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue) {
	float y = 9.4 + 1.2 * sin(p.x * 0.34 + 0.6);
	d = spine(p, y, -20.0, 17.2, 0.82, 0.46 + 0.012 * p.x);
	float i = floor(p.x / 1.64);
	float mid = (i + 0.5) * 1.64;
	float from = 9.4 + 1.2 * sin(mid * 0.34 + 0.6);
	float legs = step(-11.0, i) * step(i, 10.0);   // 22 of them
	float lift = 4.3 + 0.55 * abs(sin(i * 1.9));
	vec2 q = vec2(p.x - mid, p.y);
	float knee = mix(from, lift + 0.6, 0.45);
	float leg = min(bone(q, vec2(-0.1, from - 0.4), vec2(0.30, knee), 0.17), bone(q, vec2(0.30, knee - 0.15), vec2(-0.20, 0.9 + lift), 0.14));
	float side = min(bone(q, vec2(0.0, from + 0.4), vec2(0.25, from + 1.5), 0.10), 99.0);
	d = mix(99.0, min(d, 99.0), 1.0);
	if (legs > 0.5) {
		d = min(d, min(leg, side));
	}
	vec2 s = q - vec2(-0.05, 0.62 + lift);   // its shoe
	float kind = h1(vec2(i, 31.0));
	float shoe = min(sd_box(s - vec2(-0.22, 0.12), vec2(0.24, 0.30), 0.10), max(length((s - vec2(0.05, -0.12)) * vec2(0.85, 1.6)) - 0.55, -0.16 - s.y));
	if (kind > 0.7) {
		shoe = min(sd_line(s, vec2(-0.40, 0.10), vec2(0.45, -0.22)) - 0.10, sd_line(s, vec2(-0.42, 0.12), vec2(-0.46, -0.30)) - 0.05);   // a heel
	} else if (kind < 0.2) {
		shoe = min(shoe, sd_box(s - vec2(-0.22, 0.55), vec2(0.26, 0.55), 0.05));   // a boot
	}
	thing = legs > 0.5 ? shoe : 99.0;
	hue = cloth(fract(kind * 9.1));
	vec2 lost = (p - vec2(-15.0, 1.7)) / 1.8;   // the 23rd
	float other = min(sd_line(lost, vec2(-0.40, 0.10), vec2(0.45, -0.22)) - 0.12, sd_line(lost, vec2(-0.42, 0.12), vec2(-0.46, -0.30)) - 0.05) * 1.8;
	if (other < thing) {
		thing = other;
		hue = vec3(0.50, 0.07, 0.26);
	}
	vec2 sk = (p - vec2(18.8, 8.9)) / 1.9;
	float e;
	float h;
	d = min(d, skull_at(sk, e, h) * 1.9);
	eyes = e * 1.9;
	holes = h * 1.9;
	light = spark(sk, turn);
	float hat = min(sd_box(sk - vec2(0.0, 0.95), vec2(1.2, 0.09), 0.08), max(length(sk - vec2(0.0, 1.0)) - 0.80, 0.95 - sk.y)) * 1.9;
	if (hat < thing) {
		thing = hat;
		hue = vec3(0.03, 0.30, 0.30);
	}
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec3 c;
	vec3 shine = vec3(0.0);
	float upw = UV2.y - UV.y;
	if (abs(out_of.y) > 0.5) {   // the top: boards to run on
		vec2 p = at.xz;
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float board = fract(p.x / 2.4);
		c = vec3(0.12, 0.065, 0.028) * (0.5 + 0.8 * n2(vec2(p.x * 1.2, p.y * 16.0))) * (0.75 + 0.4 * h1(vec2(floor(p.x / 2.4), 2.0)));
		c *= 0.4 + 0.6 * smoothstep(0.0, 0.02 + px, min(board, 1.0 - board) * 2.4);
		vec2 e = UV2 * 0.5 - abs(UV);
		shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
	} else if (abs(out_of.x) > 0.5) {   // the ends
		vec2 p = vec2(at.z * 1.0 + at.x, at.y);
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		c = earth(p, px);
		shine = fungi(p, px) + EDGE * in_it(abs(FOOT + TALL - at.y - 0.10) - 0.045, px) * 1.1;
	} else {
		vec2 p = vec2((at.x - MIDDLE) * sign(out_of.z), at.y - FOOT);
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float soft = max(px, 0.03);
		c = earth(p + vec2(0.0, sign(out_of.z) * 30.0 + at.z), px);
		shine = fungi(p + vec2(at.z * 7.0, 0.0), px);
		vec3 to_you = normalize(CAMERA_POSITION_WORLD - at);
		vec2 turn = vec2(to_you.x * sign(out_of.z), to_you.y);
		float d = 99.0;
		float holes = 99.0;
		float eyes = 99.0;
		float light = 0.0;
		float thing = 99.0;
		vec3 hue = vec3(0.0);
		vec3 ground = c;
		if (at.z < 0.0) {
			if (out_of.z < 0.0) {
				caught_the_bus(p, turn, d, holes, eyes, light, thing, hue, c, px);
				shine *= 1.0 - in_it(sd_box(p - vec2(2.5, 6.6), vec2(6.2, 2.1), 0.5) - 0.2, soft);   // (nothing grows on the bus)
			} else {
				on_hold(p, turn, d, holes, eyes, light, thing, hue);
			}
		} else if (out_of.z < 0.0) {
			queue(p, turn, d, holes, eyes, light, thing, hue);
		} else {
			in_shoes(p, turn, d, holes, eyes, light, thing, hue);
		}
		float all = min(d, thing);
		c *= 1.0 - 0.60 * smoothstep(0.55, 0.0, all);          // brushed out of the ground: a groove round them
		shine *= smoothstep(0.0, 0.3, all);
		vec3 b = bone_look(d, p, 0.28);
		float dark = in_it(min(holes, eyes), soft);
		b = mix(b, vec3(0.018, 0.012, 0.012), dark);
		float is_bone = in_it(d, soft);
		c = mix(c, b, is_bone);
		shine = mix(shine, b * 0.20, is_bone);
		shine += vec3(1.0, 0.46, 0.05) * light * in_it(eyes, soft) * 1.3;
		float is_thing = in_it(thing, soft);
		vec3 t = hue * (0.55 + 0.5 * smoothstep(0.0, 0.25, -thing)) * (0.75 + 0.4 * n2(p * 3.0));
		c = mix(c, t, is_thing);
		shine = mix(shine, t * 0.22, is_thing);
		// work lamps under the top edge
		float lamp_x = (fract(p.x / 11.0) - 0.5) * 11.0;
		float pool = exp(-length(vec2(lamp_x, (TALL - 0.8 - p.y) * 0.75)) * 0.42);
		c *= vec3(0.80) + vec3(1.5, 1.05, 0.6) * pool;
		shine += c * vec3(1.0, 0.75, 0.45) * pool * 0.30;
		float cage = sd_box(vec2(lamp_x, p.y - TALL + 0.62), vec2(0.34, 0.16), 0.06);
		c = mix(c, vec3(0.02), in_it(cage - 0.06, px));
		shine = mix(shine, vec3(1.0, 0.62, 0.22) * 1.3, in_it(cage, px));
		shine = mix(shine, EDGE * 1.1, in_it(abs(TALL - p.y - 0.10) - 0.045, px));
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.06;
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
