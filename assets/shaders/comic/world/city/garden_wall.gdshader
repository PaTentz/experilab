// Written by tools/comic/writer from res://assets/shaders/city/garden_wall.gdshader: don't change it here. (made from: 993a5e7a2f1dbd1c50fdf2a54484616c)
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

// The city's south wall as the park sees it: an old garden wall in the sun, ivy and roses up it, and the small round
// windows of whoever lives in there. Nothing of the city on this side: the park doesn't know, or doesn't want to.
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


uniform vec4 stone : source_color = vec4(0.98, 0.80, 0.54, 1.0);
uniform vec4 leaf : source_color = vec4(0.17, 0.52, 0.10, 1.0);
uniform vec2 gate = vec2(10.0, 9.0);   // the way through, at x = 0: half as wide, how high
uniform float tall = 12.0;

const float ROOM = 9.0;    // a window every so many metres
const vec3 ROSES[4] = {vec3(0.95, 0.35, 0.55), vec3(0.95, 0.90, 0.80), vec3(0.98, 0.70, 0.12), vec3(0.70, 0.36, 0.85)};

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

// a window's middle, seen from p
vec2 to_window(vec2 p, out float which) {
	float x = abs(p.x) - 15.0;
	float i = clamp(floor(x / ROOM + 0.5), 0.0, 2.0);
	which = h1(vec2(i, p.x > 0.0 ? 4.0 : 9.0));
	return vec2((x - i * ROOM) * sign(p.x), p.y - 7.9 - 0.9 * which) / 1.4;   // (drawn 1.4 times as big as its numbers)
}

// how thick the ivy is there: all of it at the foot, fingers of it up to the top, none on windows or the gate's frame
float ivy(vec2 p) {
	float up = 5.2 + 7.0 * smoothstep(0.35, 0.75, n2(vec2(p.x * 0.28, 3.0))) + 1.6 * (n2(vec2(p.x * 1.3, 8.0)) - 0.5);
	float thick = smoothstep(up + 0.8, up - 1.6, p.y) * smoothstep(0.20, 0.50, fbm(p * 0.55) + 0.12 * (6.0 - p.y));
	float which;
	vec2 w = to_window(p, which);
	thick *= smoothstep(0.95, 1.35, length(w * vec2(1.0, w.y < 0.0 ? 0.75 : 1.0)));
	return thick * smoothstep(0.35, 0.95, sd_box(p, gate, 0.0));
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec3 c = stone.rgb * 0.8;
	vec3 shine = vec3(0.0);
	if (out_of.z > 0.5) {
		vec2 p = at.xy;
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float soft = max(px, 0.012);
		// uneven stones, some warmer, some mossy
		float row = floor(p.y / 0.5);
		float wide = 0.9 + 0.35 * h1(vec2(row, 2.0));
		vec2 cell = vec2(p.x / wide + 0.5 * mod(row, 2.0) + 0.2 * h1(vec2(row, 6.0)), p.y / 0.5);
		float a = h1(floor(cell));
		float block = sd_box((fract(cell) - 0.5) * vec2(wide, 0.5), vec2(0.5 * wide, 0.25) - 0.025, 0.08);
		vec3 own = stone.rgb * (0.80 + 0.34 * a) * mix(vec3(1.0), vec3(1.05, 0.86, 0.72), step(0.72, fract(a * 7.0)));
		own *= 0.86 + 0.28 * fbm(p * 2.2 + a * 20.0);
		own *= 1.0 + 0.16 * smoothstep(-0.10, 0.0, block) * sign(fract(cell.y) - 0.5);   // rounded: light from above
		c = mix(stone.rgb * 0.42, own, in_it(block, soft));
		c = mix(c, vec3(0.26, 0.38, 0.12), 0.35 * smoothstep(0.55, 0.75, fbm(p * 0.7 + 11.0)));
		// capstones along the top, big stones round the way through
		float cap = p.y - (tall - 0.45);
		float long = abs(fract(p.x / 1.6) - 0.5) * 1.6;
		if (cap > 0.0) {
			c = stone.rgb * (0.92 + 0.22 * h1(vec2(floor(p.x / 1.6), 5.0))) * (0.75 + 0.6 * cap) * mix(0.5, 1.0, in_it(long - 0.775, soft));
		}
		c *= 1.0 - 0.35 * smoothstep(-0.35, 0.0, cap) * step(cap, 0.0);
		float frame = sd_box(p, gate, 0.0);
		float along = p.y > gate.y ? p.x : p.y + 0.5;
		float joint = abs(fract(along / 1.25 + 0.5) - 0.5) * 1.25;
		vec3 big = stone.rgb * (1.0 + 0.16 * h1(vec2(floor(along / 1.25 + 0.5), p.x > 0.0 ? 1.0 : 2.0))) * mix(0.5, 1.0, in_it(0.025 - joint, soft));
		c = mix(c, big, in_it(abs(frame - 0.28) - 0.28, soft));
		c *= 1.0 - 0.4 * in_it(abs(frame - 0.59) - 0.03, max(soft, 0.04));
		// a window: a stone ring, a lamp behind it, a cross, curtains, sometimes a hat going by; flowers under it
		float which;
		vec2 w = to_window(p, which);
		float r = length(w);
		c = mix(c, stone.rgb * 1.12 * mix(0.6, 1.0, in_it(0.03 - abs(fract(atan(w.y, w.x) / TAU * 10.0) - 0.5) * r * 0.628, soft)), in_it(abs(r - 0.72) - 0.14, soft));
		vec3 room = vec3(1.0, 0.62, 0.22) * (0.55 + 0.35 * smoothstep(0.6, -0.2, r));
		float go = sin(TIME * 0.35 + which * 50.0) * 1.6;
		vec2 m = w - vec2(go, -0.30 + 0.025 * abs(sin(TIME * 2.2 + which * 9.0)));
		float who = min(length(m) - 0.16, sd_box(m + vec2(0.0, 0.42), vec2(0.24, 0.30), 0.12));
		who = min(who, min(sd_box(m - vec2(0.0, 0.13), vec2(0.21, 0.022), 0.02), sd_box(m - vec2(0.0, 0.26), vec2(0.12, 0.13), 0.02)));
		room = mix(room, vec3(0.10, 0.055, 0.02), in_it(who, soft));
		float cloth = abs(w.x) - 0.30 - 0.22 * smoothstep(0.35, -0.5, w.y);
		room = mix(room, vec3(0.62, 0.16, 0.30) * (0.75 + 0.3 * sin(w.x * 45.0)), in_it(-cloth, soft));
		float bars = min(abs(w.x), abs(w.y)) - 0.030;
		float pane = in_it(r - 0.58, soft);
		float glass = pane * (1.0 - in_it(bars, soft));
		c = mix(c, vec3(0.30, 0.16, 0.07), pane);
		c = mix(c, vec3(0.02), glass);
		shine = room * 0.75 * glass;
		float tray = sd_box(w + vec2(0.0, 0.98), vec2(0.72, 0.13), 0.03);
		c = mix(c, vec3(0.36, 0.17, 0.07) * (0.8 + 0.3 * step(0.0, w.y + 0.98)), in_it(tray, soft));
		// leaves, three deep, the ones on top lighter; roses on them
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float size = 0.40 - 0.05 * fk;
			vec2 q = p / size + vec2(fk * 0.37, fk * 0.61);
			vec2 id = floor(q);
			vec2 rnd = h2(id + fk * 31.0);
			vec2 f = (fract(q) - 0.5 - 0.50 * (rnd - 0.5)) * size;
			float tilt = (rnd.x - 0.5) * 2.4 + 0.10 * sin(TIME * 1.1 + rnd.y * 30.0 + p.x * 0.4);
			f = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * f;
			f.y += 0.03;
			float d = length(vec2(abs(f.x) * 1.05, f.y - 0.55 * abs(f.x) + 0.02)) - size * (0.36 + 0.16 * rnd.y);
			float there = step(rnd.y * 0.86 + 0.07 + 0.10 * fk, ivy((id + 0.5 - vec2(fk * 0.37, fk * 0.61)) * size));
			vec3 green = leaf.rgb * (0.55 + 0.42 * fk) * (0.75 + 0.5 * rnd.x) * (0.85 + 1.2 * clamp(f.y + 0.08, 0.0, 0.25));
			green *= 1.0 + 0.35 * in_it(abs(f.x) - 0.010, soft) * clamp(1.0 - px * 25.0, 0.0, 1.0);
			float on = in_it(d, soft) * there;
			c = mix(c, green, on);
			shine *= 1.0 - on;
		}
		vec2 q = p / 1.15;
		vec2 id = floor(q);
		vec2 rnd = h2(id + 70.0);
		vec2 f = (fract(q) - 0.5 - 0.55 * (rnd - 0.5)) * 1.15;
		bool box = abs(w.x) < 0.75 && abs(w.y + 0.76) < 0.17;
		float rose_there = step(0.45, ivy((id + 0.5 + 0.55 * (rnd - 0.5)) * 1.15)) * step(0.42, fract(rnd.x * 9.0));
		float big_by = 0.21 + 0.11 * rnd.y;
		vec3 tone = ROSES[int(fract(rnd.y * 13.0) * 3.99)];
		if (box) {   // the window's own
			float n = floor(w.x / 0.25 + 0.5);
			f = vec2(w.x - n * 0.25, w.y + 0.78 - 0.04 * h1(vec2(n, which))) * 1.4;
			rose_there = 1.0;
			big_by = 0.17;
			tone = ROSES[int(h1(vec2(n, which * 9.0)) * 3.99)];
		}
		float turn = atan(f.y, f.x) + rnd.x * 6.0;
		float bloom = length(f) - big_by * (0.84 + 0.16 * cos(turn * 5.0));
		vec3 petal = tone * (0.68 + 0.5 * smoothstep(0.0, big_by, length(f))) * (0.92 + 0.10 * smoothstep(-0.1, 0.1, f.y));
		petal = mix(petal, tone * 0.55, in_it(abs(length(f) - big_by * 0.45) - 0.012, soft) * clamp(1.0 - px * 25.0, 0.0, 1.0));
		petal = mix(petal, vec3(0.95, 0.72, 0.15), in_it(length(f) - big_by * 0.22, soft));
		float blooms = in_it(bloom, soft) * rose_there;
		c = mix(c, petal, blooms);
		shine *= 1.0 - blooms;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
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
