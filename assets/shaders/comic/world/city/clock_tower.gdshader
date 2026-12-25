// Written by tools/comic/writer from res://assets/shaders/city/clock_tower.gdshader: don't change it here. (made from: 29b689a649cff3e83678d03d3796f89d)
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

// One of the nine tallest buildings in town, at four o'clock: brass and dark wood, wheels, pendulums, five clocks to
// a side that don't agree, and somebody whose job it is to be the cuckoo.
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


uniform vec4 wood_color : source_color = vec4(0.105, 0.048, 0.026, 1.0);
uniform vec4 brass : source_color = vec4(0.42, 0.24, 0.06, 1.0);
uniform vec4 face_light : source_color = vec4(0.95, 0.62, 0.22, 1.0);

// middle x, y, radius, how fast its time goes
const vec4 CLOCKS[5] = {vec4(0.0, 10.2, 3.3, 1.0), vec4(-5.6, 12.0, 1.6, -2.3), vec4(5.7, 11.7, 1.8, 0.4), vec4(-5.5, 7.4, 1.9, 3.1), vec4(5.6, 7.3, 1.5, -0.7)};
const vec4 WHEELS[4] = {vec4(-3.4, 13.4, 1.15, 14.0), vec4(3.3, 13.5, 1.05, 13.0), vec4(-3.1, 6.2, 1.2, 15.0), vec4(3.2, 6.3, 1.1, 14.0)};

float hand_of(vec2 q, float turn, float long, float w) {
	vec2 way = vec2(sin(turn), cos(turn));
	return min(sd_line(q, -way * long * 0.18, way * long) - w, length(q - way * long * 0.72) - w * 2.4);
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 0.9 + side * 8.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	if (side > 3.5) {   // one more: the hours go round you
		float r = length(p);
		c = boards(p, 0.8, wood_color.rgb * 1.3, px);
		float around = atan(p.x, p.y) / TAU * 12.0;
		float marks = max(abs(r - 6.2) - 0.55, abs(fract(around + 0.5) - 0.5) * r * TAU / 12.0 - 0.16);
		float ring = min(abs(r - 7.2) - 0.10, abs(r - 5.2) - 0.06);
		float hands = min(hand_of(p, TIME * 0.05, 4.8, 0.14), hand_of(p, -TIME * 0.012, 3.2, 0.20));
		float all = min(min(marks, ring), hands);
		c = mix(c, brass.rgb * (0.6 + 0.6 * wear), in_it(all, px));
	} else {
		c = boards(p.yx, 0.9, wood_color.rgb, px);
		float posts = min(abs(abs(p.x) - 7.75) - 0.25, min(abs(p.y - 3.1) - 0.14, abs(p.y - 14.6) - 0.4));
		c = mix(c, brass.rgb * (0.45 + 0.6 * wear) * (0.6 + 0.4 * smoothstep(0.0, -0.08, posts)), in_it(posts, soft));
		for (int k = 0; k < 4; k++) {   // the wheels
			vec4 w = WHEELS[k];
			vec2 q = p - w.xy;
			float r = length(q);
			if (r < w.z + 0.3) {
				float turn = atan(q.y, q.x) + TIME * (k % 2 == 0 ? 0.35 : -0.38);
				float d = r - w.z - 0.10 * clamp(sin(turn * w.w) * 3.0, -1.0, 1.0);
				float holes = max(abs(r - w.z * 0.55) - w.z * 0.20, 0.10 - abs(sin(turn * 2.0)) * r * 0.5);
				d = max(d, -holes);
				c *= 1.0 - 0.6 * in_it(d - 0.10, 0.12);
				c = mix(c, brass.rgb * (0.5 + 0.7 * wear), in_it(d, soft));
			}
		}
		// two pendulums in their boxes
		vec2 b = vec2(abs(p.x) - 5.6, p.y - 4.5);
		float slot = sd_box(b, vec2(1.25, 1.15), 0.1);
		vec3 in_box = vec3(0.014, 0.008, 0.006);
		float swing = 0.75 * sin(TIME * 1.6 + (p.x > 0.0 ? 1.3 : 0.0) + side);
		vec2 bob = vec2(swing, -0.35 + 0.12 * swing * swing);
		float rod = min(sd_line(b, vec2(0.0, 1.3), bob) - 0.035, length(b - bob) - 0.36);
		float is_rod = in_it(rod, soft);
		in_box = mix(in_box, brass.rgb * 1.2, is_rod);
		c = mix(mix(c, brass.rgb * 0.6, in_it(slot - 0.10, soft)), in_box, in_it(slot, soft));
		shine += brass.rgb * 0.55 * is_rod * in_it(slot, soft);
		for (int k = 0; k < 5; k++) {   // the clocks
			vec4 w = CLOCKS[k];
			vec2 q = p - w.xy;
			float r = length(q);
			if (r > w.z + 0.5) {
				continue;
			}
			c *= 1.0 - 0.6 * in_it(r - w.z - 0.12, 0.25);
			c = mix(c, brass.rgb * (0.65 + 0.6 * wear), in_it(r - w.z, soft));
			float n = k == 0 ? 12.0 : (k == 1 ? 13.0 : (k == 2 ? 7.0 : (k == 3 ? 5.0 : 10.0)));   // (nobody counted)
			float around = atan(q.x, q.y) / TAU * n;
			float marks = max(abs(r - w.z * 0.74) - w.z * 0.09, abs(fract(around + 0.5) - 0.5) * r * TAU / n - w.z * 0.035);
			float speed = w.w * (1.0 + 0.3 * side);
			float hands = min(hand_of(q, TIME * 0.5 * speed + side, w.z * 0.70, w.z * 0.028), hand_of(q, TIME * 0.04 * speed + side * 2.0 + float(k), w.z * 0.46, w.z * 0.042));
			float dark = max(in_it(marks, soft), in_it(min(hands, r - w.z * 0.07), soft));
			vec3 dial = face_light.rgb * mix(0.62, 0.30, r / w.z) * (0.75 + 0.4 * wear);
			if (k == 1 || k == 4) {
				dial = dial.bgr * vec3(0.4, 1.0, 1.1);
			}
			float is_dial = in_it(r - w.z * 0.87, soft);
			shine = mix(shine, dial * (1.0 - dark), is_dial);
			c = mix(c, vec3(0.02, 0.012, 0.008), is_dial);
		}
		// the cuckoo's door, under the big clock
		float late = fract(TIME / 9.0 + side * 0.27);
		float out_now = smoothstep(0.0, 0.03, late) * smoothstep(0.34, 0.30, late);
		vec2 q = p - vec2(0.0, 4.85);
		float door = sd_arch(q + vec2(0.0, 1.0), 0.95, 2.0);
		float roof = abs(q.x) * 0.75 + q.y - 1.55;
		float house = max(max(abs(q.x) - 1.35, roof), -q.y - 1.25);
		c = mix(c, vec3(0.05, 0.19, 0.18) * (0.6 + 0.6 * wear), in_it(house, soft));
		c = mix(c, brass.rgb * 0.8, in_it(max(abs(roof + 0.02) - 0.11, abs(q.x) - 1.65), soft));
		float is_door = in_it(door, soft);
		shine *= 1.0 - in_it(house, soft);
		vec3 in_there = vec3(0.75, 0.36, 0.08) * 0.55;
		vec2 m = q - vec2(0.0, -0.95 + 1.0 * (out_now - 1.0));
		// tired, bald, in a bird suit
		float bird = length((m - vec2(0.0, 0.30)) * vec2(1.0, 0.8)) - 0.52;
		float face = length((m - vec2(0.0, 1.05)) * vec2(1.05, 0.9)) - 0.36;
		float beak = max(abs(m.x) * 1.4 + abs(m.y - 0.98) * 2.2 - 0.26, -0.5);
		vec2 e = vec2(abs(m.x) - 0.15, m.y - 1.14);
		float flap = sd_line(vec2(abs(m.x), m.y), vec2(0.45, 0.45), vec2(0.80, 0.55 + 0.25 * sin(TIME * 9.0) * out_now)) - 0.10;
		in_there = mix(in_there, vec3(0.10, 0.32, 0.38), in_it(min(bird, flap), soft));
		in_there = mix(in_there, vec3(0.50, 0.28, 0.20), in_it(face, soft));
		in_there = mix(in_there, vec3(0.80, 0.70, 0.45), in_it(length(e) - 0.09, soft));
		in_there = mix(in_there, vec3(0.02), in_it(max(length(e + vec2(0.0, 0.02)) - 0.045, -1.0), soft));
		in_there = mix(in_there, vec3(0.42, 0.24, 0.17), in_it(max(length(e) - 0.10, -e.y - 0.01), soft));   // (half asleep)
		in_there = mix(in_there, vec3(0.90, 0.45, 0.04), in_it(beak, soft));
		float leaf = step(abs(q.x), 0.95 * (1.0 - out_now));
		vec3 leaf_c = vec3(0.17, 0.085, 0.030) * (0.6 + 0.6 * wear) * (1.0 - 0.7 * in_it(abs(q.x) - 0.02, soft));
		c = mix(c, mix(vec3(0.01), leaf_c, leaf), is_door);
		shine = mix(shine, in_there * (1.0 - leaf) * 0.85, is_door);
	}
	shine += c * 0.10;
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = 0.65;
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
