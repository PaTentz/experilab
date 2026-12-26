// Written by tools/comic/writer from res://assets/shaders/city/tall_things.gdshader: don't change it here. (made from: d1c88c287a47294c546b40f1ab30ddff)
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

// What stands about between the tallest buildings in town: 0 = a carton of milk (it makes you grow), 1 = its crate,
// 2 = the posts where everybody measures themselves, 3 = the winners' stand, 4 = the carpet up to it.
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


uniform int kind = 0;

const vec3 GOLD = vec3(0.46, 0.27, 0.05);

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 1.2 + side * 8.0);
	vec3 c;
	float own = 0.12;   // how much it lights itself
	vec3 shine = vec3(0.0);
	float line = top_line(p, UV2, side, px);
	if (kind == 0) {
		vec3 white = vec3(0.36, 0.37, 0.35) * (0.6 + 0.45 * wear);
		vec3 blue = vec3(0.03, 0.15, 0.36) * (0.6 + 0.5 * wear);
		own = 0.16;
		if (side > 3.5) {   // the top, folded
			c = white * (0.5 + 0.5 * smoothstep(0.0, 0.08, abs(abs(p.x) - abs(p.y))));
			c = mix(c, blue, in_it(abs(p.y) - 0.5, soft));
			c = mix(c, vec3(0.42, 0.20, 0.03), in_it(length(p - vec2(0.0, 1.7)) - 0.75, soft));
		} else {
			float wave = p.y - 1.9 - 0.30 * sin(p.x * 1.6 + TIME * 0.4) - 0.12 * sin(p.x * 3.7 - TIME * 0.6);
			c = mix(white, blue, in_it(wave, soft));
			c = mix(c, blue, in_it(abs(p.y - 6.1) - 0.10, soft));
			if (side < 1.5) {   // whose milk it is
				vec2 q = p - vec2(0.0, 3.9);
				vec2 m = vec2(abs(q.x), q.y);
				float head = melt(sd_box(q, vec2(0.75, 0.85), 0.45), length((q - vec2(0.0, -0.75)) * vec2(0.75, 1.1)) - 0.60, 0.2);
				head = min(head, length((m - vec2(1.05, 0.55)) * vec2(0.6, 1.3)) - 0.25);
				head = min(head, sd_line(m, vec2(0.5, 0.8), vec2(0.75, 1.25)) - 0.09);
				c = mix(c, vec3(0.20, 0.115, 0.075), in_it(head, soft));
				c = mix(c, vec3(0.42, 0.21, 0.20), in_it(length((q - vec2(0.0, -0.80)) * vec2(0.8, 1.35)) - 0.48, soft));
				c = mix(c, vec3(0.05, 0.02, 0.02), in_it(length(m - vec2(0.24, -0.75)) - 0.09, soft));
				for (int k = 0; k < 3; k++) {   // (three eyes. it's a good farm)
					vec2 e = q - vec2((float(k) - 1.0) * 0.45, k == 1 ? 0.50 : 0.22);
					e.y *= mix(7.0, 1.0, step(0.05, abs(fract(TIME * 0.13 + float(k) * 0.09) - 0.5)));
					c = mix(c, vec3(0.45, 0.42, 0.30), in_it(length(e) - 0.17, soft));
					c = mix(c, vec3(0.015), in_it(length(e - vec2(0.05 * sin(TIME * 0.4), 0.0)) - 0.08, soft));
				}
			}
		}
	} else if (kind == 1) {
		vec2 cell = vec2(0.5, side > 3.5 ? 0.5 : 0.4);
		vec2 q = (fract(p / cell) - 0.5) * cell;
		vec2 e = UV2 * 0.5 - abs(side > 3.5 ? p : p - vec2(0.0, UV2.y * 0.5));
		float hole = max(sd_box(q, cell * 0.5 - 0.05, 0.05), 0.16 - min(e.x, e.y));
		c = mix(vec3(0.04, 0.20, 0.34) * (0.6 + 0.6 * wear), vec3(0.010, 0.014, 0.020), in_it(hole, soft) * 0.85);
	} else if (kind == 2) {
		if (side > 3.5) {
			c = boards(p, 0.4, vec3(0.34, 0.22, 0.10), px);
		} else {
			c = vec3(0.40, 0.29, 0.14) * (0.6 + 0.5 * n2(vec2(p.x * 9.0, p.y * 0.7 + side * 5.0)));
			float t = floor(p.y / 0.1 + 0.5);
			bool metre = mod(t, 10.0) < 0.5;
			float long = metre ? 0.62 : (mod(t, 5.0) < 0.5 ? 0.42 : 0.24);
			float tick = max(abs(p.y - t * 0.1) - (metre ? 0.018 : 0.010), p.x + 0.8 - long);
			c = mix(c, vec3(0.03, 0.02, 0.015), in_it(tick, soft) * clamp(1.3 - px * 12.0, 0.0, 1.0));
			float m = floor(p.y);   // the metres, though the count isn't straight
			if (m > 0.5) {
				float n = digit((p - vec2(0.05, m + 0.28)) / 0.17, int(mod(m * m + side, 10.0))) * 0.17;
				c = mix(c, vec3(0.03, 0.02, 0.015), in_it(n, soft));
			}
			float i = floor(p.y / 0.62);   // whoever stood here, and how tall they were
			float a = h1(vec2(i, side + 3.0));
			float y = (i + 0.2 + 0.6 * a) * 0.62;
			float mark = sd_line(p, vec2(0.10, y), vec2(0.70, y + 0.03 * (a - 0.5))) - 0.018;
			c = mix(c, PAINT[int(fract(a * 7.0) * 4.99)] * 1.3, in_it(mark, soft));
		}
	} else if (kind == 3) {
		if (side > 3.5) {
			c = vec3(0.17, 0.175, 0.17) * (0.5 + 0.6 * wear);
			float star = length(p) - 1.7 * (0.72 + 0.28 * cos(atan(p.x, p.y) * 5.0));
			float ring = abs(max(abs(p.x), abs(p.y)) - 2.8) - 0.10;
			c = mix(c, GOLD * (0.6 + 0.5 * wear), in_it(min(star, ring), soft));
		} else {
			float i = clamp(floor(p.x / 2.33 + 0.5), -1.0, 1.0);
			float high = i == 0.0 ? 4.5 : (i < 0.0 ? 3.7 : 3.0);
			vec2 q = p - vec2(i * 2.33, high - 1.75);
			c = vec3(0.045, 0.070, 0.085) * (0.6 + 0.7 * wear);
			float block = max(abs(q.x) - 1.12, p.y - high);
			c = mix(c, vec3(0.20, 0.205, 0.195) * (0.55 + 0.5 * wear), in_it(block, soft));
			c = mix(c, GOLD, in_it(abs(block + 0.12) - 0.05, soft));
			// first, first and first (there were talks)
			float one = min(sd_line(q, vec2(0.0, 0.85), vec2(0.0, -0.85)), min(sd_line(q, vec2(0.0, 0.85), vec2(-0.36, 0.50)), sd_line(q, vec2(-0.36, -0.85), vec2(0.36, -0.85)))) - 0.14;
			c = mix(c, GOLD, in_it(one, soft));
			shine = vec3(0.95, 0.52, 0.08) * 0.35 * in_it(one, soft);
		}
	} else if (side > 3.5) {
		vec2 q = UV2.x > UV2.y ? p.yx : p;
		float from_edge = min(UV2.x, UV2.y) * 0.5 - abs(q.x);
		c = vec3(0.025, 0.17, 0.17) * (0.55 + 0.6 * n2(q * vec2(14.0, 5.0)));
		float d = abs(fract(q.y / 1.2) - 0.5) * 1.2 + abs(q.x) - 0.42;
		c = mix(c, GOLD * (0.7 + 0.3 * wear), in_it(min(abs(d) - 0.05, abs(from_edge - 0.36) - 0.07), soft));
	} else {
		c = vec3(0.07, 0.045, 0.025);
		line = 0.0;
	}
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.08;
	EMISSION = shine + c * own + EDGE * line;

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
