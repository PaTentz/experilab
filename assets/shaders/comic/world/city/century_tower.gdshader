// Written by tools/comic/writer from res://assets/shaders/city/century_tower.gdshader: don't change it here. (made from: 879e0e7cdf11c04e4cd866023f802359)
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

// One of the nine tallest buildings in town: they add a floor every age, and nobody ever moved out. Cave, castle,
// steam, today, some day.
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


uniform float brightness : hint_range(0.0, 4.0) = 1.0;

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float grime = fbm(p * 0.8 + side * 9.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.8;
	if (side > 3.5) {   // white plates, with a light running between them
		vec2 f = abs(fract(p / 2.0) - 0.5) * 2.0;
		float gap = 1.0 - max(f.x, f.y);
		c = vec3(0.17, 0.19, 0.21) * (0.7 + 0.4 * grime) * (0.3 + 0.7 * smoothstep(0.0, 0.05 + px, gap));
		shine = vec3(0.03, 0.40, 0.50) * in_it(gap - 0.025, px) * smoothstep(0.75, 1.0, sin(p.x * 0.5 + p.y * 0.35 - TIME * 0.8));
	} else {
		float age = clamp(floor(p.y / 3.0), 0.0, 4.0);
		float y = p.y - age * 3.0;
		float i = floor(p.x / 3.2 + 0.5);
		vec2 q = vec2(p.x - i * 3.2, y - 1.35);
		float a = h1(vec2(i + side * 7.0, age + 2.0));
		float hole = 9.0;       // the window
		float frame = 0.10;
		vec3 frame_c;
		vec3 lamp;
		float beat = 0.35;
		if (age < 0.5) {   // rock, and what they thought was worth painting
			float lump = fbm(p * 1.3 + side * 4.0);
			c = mix(vec3(0.060, 0.050, 0.045), vec3(0.155, 0.115, 0.085), lump);
			c *= 0.45 + 0.55 * smoothstep(0.02, 0.10, abs(lump - 0.5));
			float edge = 0.16 * (n2(vec2(atan(q.y, q.x) * 2.0 + a * 9.0, a)) - 0.5);
			if (mod(i + side, 2.0) < 0.5) {
				hole = sd_arch(q + vec2(0.0, 1.35), 0.85, 1.9) + edge;
			} else {   // a hunt: a beast, and them after it
				vec2 b = q * vec2(1.0, 1.0) + vec2(0.35, -0.2);
				float beast = length(b * vec2(1.0, 1.9)) - 0.48;
				beast = min(beast, sd_line(b, vec2(-0.40, 0.10), vec2(-0.72, 0.34)) - 0.07);
				for (int k = 0; k < 5; k++) {
					float x = (float(k) - 2.0) * 0.17;
					beast = min(beast, sd_line(b, vec2(x, -0.1), vec2(x + 0.06 * sin(TIME * 3.0 + float(k) * 2.0), -0.58)) - 0.03);
				}
				vec2 m = q - vec2(0.85, -0.35);
				beast = min(beast, somebody(m / 0.75, 0.93, TIME * 0.3) * 0.75);
				beast = min(beast, sd_line(q, vec2(0.55, 0.35), vec2(1.15, 0.12)) - 0.02);
				float worn = smoothstep(0.30, 0.50, n2(p * 9.0));
				c = mix(c, vec3(0.42, 0.16, 0.03), in_it(beast, soft) * worn);
				shine += vec3(0.42, 0.16, 0.03) * 0.25 * in_it(beast, soft) * worn;
			}
			frame_c = vec3(0.035, 0.028, 0.025);
			lamp = vec3(1.0, 0.36, 0.06) * (0.75 + 0.35 * n2(vec2(TIME * 5.0, a * 40.0)));
		} else if (age < 1.5) {   // a castle
			float row = floor(y / 0.5);
			vec2 b = vec2(p.x / 1.1 + 0.5 * mod(row, 2.0), y / 0.5);
			vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(1.1, 0.5);
			c = vec3(0.115, 0.125, 0.145) * (0.55 + 0.7 * h1(floor(b) + side)) * (0.7 + 0.5 * grime);
			c *= 0.3 + 0.7 * smoothstep(0.0, 0.04 + px, min(f.x, f.y));
			if (mod(i + side, 2.0) < 0.5) {   // a flag with who they think they are
				float flag = max(abs(q.x) - 0.62, max(q.y - 1.05, -q.y - 0.75 - 0.35 * abs(q.x) / 0.62));
				vec3 cloth = (q.x * (mod(floor((q.y + 2.0) / 0.9), 2.0) - 0.5) > 0.0 ? PAINT[0] : PAINT[2]) * 0.75;
				cloth *= 0.75 + 0.25 * sin(q.x * 7.0 + TIME * 0.8 + q.y);
				vec2 s = q - vec2(0.0, 0.15);
				float snail = min(abs(length(s - vec2(0.08, 0.08)) - 0.20) - 0.06, sd_line(s, vec2(0.28, -0.20), vec2(-0.34, -0.20)) - 0.07);
				snail = min(snail, min(length(s - vec2(0.08, 0.08)) - 0.06, sd_line(s, vec2(-0.32, -0.18), vec2(-0.40, 0.16)) - 0.04));
				cloth = mix(cloth, vec3(0.55, 0.45, 0.20), in_it(snail, soft));
				c = mix(c * (1.0 - 0.5 * in_it(flag - 0.08, 0.10)), cloth, in_it(flag, soft));
			} else {
				hole = sd_arch(q + vec2(0.0, 0.85), 0.48, 1.85);
			}
			frame_c = vec3(0.20, 0.21, 0.23);
			lamp = vec3(1.0, 0.55, 0.14) * (0.85 + 0.2 * n2(vec2(TIME * 3.0, a * 40.0)));
		} else if (age < 2.5) {   // steam: bricks, pipes, round windows, wheels
			float row = floor(y / 0.20);
			vec2 b = vec2(p.x / 0.52 + 0.5 * mod(row, 2.0), y / 0.20);
			vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(0.52, 0.20);
			c = vec3(0.21, 0.085, 0.045) * (0.6 + 0.6 * h1(floor(b) + side * 3.0)) * (0.5 + 0.8 * grime);
			c = mix(c, c * 0.45, (1.0 - smoothstep(0.0, 0.02, min(f.x, f.y))) * clamp(1.0 - px * 9.0, 0.0, 1.0));
			hole = length(q) - 0.80;
			frame = 0.16;
			float pipe = min(abs(y - 2.72), abs(p.x - (i + (q.x > 0.0 ? 0.5 : -0.5)) * 3.2)) - 0.10;
			vec3 brass = vec3(0.34, 0.20, 0.05);
			c = mix(c, brass * (0.35 + 0.9 * smoothstep(0.0, -0.10, pipe)), in_it(pipe, soft));
			frame_c = brass;
			lamp = vec3(1.0, 0.42, 0.08);
		} else if (age < 3.5) {   // today: one telly each
			c = vec3(0.125, 0.130, 0.135) * (0.55 + 0.8 * grime);
			c *= 0.75 + 0.25 * smoothstep(0.0, 0.04, abs(fract(p.x / 1.6) - 0.5) * 1.6);
			hole = sd_box(q, vec2(1.05, 0.78), 0.03);
			frame = 0.07;
			frame_c = vec3(0.32, 0.33, 0.33);
			lamp = mix(vec3(0.10, 0.42, 0.85), vec3(0.30, 0.62, 0.62), n2(vec2(floor(TIME * 2.5 + a * 9.0), a * 50.0)));
			beat = 0.04;
		} else {   // some day
			float seam = min(abs(fract(p.x / 3.2) - 0.5) * 3.2, abs(y - 0.35));
			c = vec3(0.21, 0.23, 0.25) * (0.7 + 0.35 * grime) * (0.4 + 0.6 * smoothstep(0.0, 0.03 + px, seam));
			hole = sd_box(q, vec2(1.25, 0.62), 0.60);
			frame_c = vec3(0.05, 0.06, 0.07);
			lamp = vec3(0.05, 0.75, 0.62);
			shine += vec3(0.03, 0.45, 0.55) * in_it(abs(hole - 0.22) - 0.025, soft) * 0.8;
			beat = 0.9;
		}
		float is_frame = in_it(hole - frame, soft);
		c = mix(c, frame_c * (0.6 + 0.6 * grime), is_frame);
		float is_in = in_it(hole, soft);
		if (is_in > 0.0) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
			vec2 deep = q + behind(into, 0.45);
			vec3 seen = lamp * (0.18 + 0.65 * exp(-dot(deep - vec2(0.3, 0.25), deep - vec2(0.3, 0.25)) * 1.2));
			float tall = 1.35;
			vec2 w = (deep - vec2(0.45 * sin(TIME * 0.19 + a * 60.0), -1.0)) / tall;
			float who = somebody(w, fract(a * 13.0), TIME * beat) * tall;
			if (age > 3.5) {   // a square head with an aerial
				who = min(sd_box(w - vec2(0.0, 0.74), vec2(0.21, 0.15), 0.03), min(sd_box(w - vec2(0.0, 0.30), vec2(0.15, 0.26), 0.02), sd_line(w, vec2(0.0, 0.88), vec2(0.07 * sin(TIME * 2.0), 1.02)) - 0.015)) * tall;
			}
			seen *= 1.0 - 0.94 * in_it(who, max(soft, 0.02));
			if (age > 2.5 && age < 3.5) {   // the aerial on the telly, and the bars
				seen *= 1.0 - 0.9 * in_it(abs(q.x) - 0.035, soft);
			}
			shine = mix(shine, seen * brightness, is_in);
			c = mix(c, vec3(0.006), is_in);
			rough = mix(rough, 0.55, is_in);
		}
		if (age > 1.5 && age < 2.5) {   // the wheel in front of it, turning
			vec2 g = q - vec2(1.6 * (a < 0.5 ? 1.0 : -1.0), -0.55);
			float turn = atan(g.y, g.x) + TIME * (a < 0.5 ? 0.5 : -0.5);
			float wheel = max(length(g) - 0.52 - 0.07 * clamp(sin(turn * 11.0) * 3.0, -1.0, 1.0), 0.17 - length(g));
			c = mix(c, vec3(0.26, 0.15, 0.04) * (0.7 + 0.5 * grime), in_it(wheel, soft));
			shine *= 1.0 - in_it(wheel, soft);
		}
		// what one age laid on top of the last
		float joint = min(y, 3.0 - y);
		c *= 0.45 + 0.55 * smoothstep(0.0, 0.16, joint + (age > 3.5 && y > 1.5 ? 1.0 : 0.0));
		shine += c * 0.08;
	}
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.10;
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

void vertex() {
	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}


void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.70, 1.30, st_hatch);
}
