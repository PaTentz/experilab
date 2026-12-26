// Written by tools/comic/writer from res://assets/shaders/city/relatives_greenhouse.gdshader: don't change it here. (made from: d23716697dd34ff8d59f3ba58d5e9e49)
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

// The greenhouse where they grow relatives: behind the panes two floors of pots, and in every pot a head
// that sways, smiles, and isn't ripe yet.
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


uniform vec4 iron : source_color = vec4(0.055, 0.075, 0.060, 1.0);
uniform vec4 lamp : source_color = vec4(0.28, 0.85, 0.16, 1.0);
uniform vec4 lamp_b : source_color = vec4(1.0, 0.30, 0.50, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 FACE[4] = {vec3(0.62, 0.36, 0.22), vec3(0.50, 0.56, 0.20), vec3(0.60, 0.30, 0.40), vec3(0.28, 0.46, 0.50)};

float leaf(vec2 p, vec2 from, float way, float len) {
	vec2 q = p - from;
	q = mat2(vec2(cos(way), -sin(way)), vec2(sin(way), cos(way))) * q;
	float x = clamp(q.x / len, 0.0, 1.0);
	return max(abs(q.y + 0.18 * len * x * x) - 0.16 * len * sin(x * PI) , max(-q.x, q.x - len));
}

// one row of pots, standing at y = 0: gives its color, a = how much of the pixel it covers
vec4 row(vec2 p, float seed, float px, vec3 light) {
	float n = floor(p.x / 1.9);
	float x = (fract(p.x / 1.9) - 0.5) * 1.9;
	float a = h1(vec2(n, seed) + 6.0);
	float b = h1(vec2(n, seed) + 41.0);
	float sway = sin(TIME * (0.6 + 0.4 * b) + a * 40.0) * 0.12;
	float tall = 1.35 + 0.75 * a;
	vec2 head = vec2(sway * 1.6, tall);
	vec2 q = vec2(x, p.y);
	float soft = max(px, 0.012);
	vec4 o = vec4(0.0);
	float pot = max(abs(q.x) - 0.30 - 0.12 * q.y, max(-q.y, q.y - 0.50));
	o = mix(o, vec4(vec3(0.30, 0.10, 0.04) * (0.5 + 0.5 * step(q.y, 0.40)), 1.0), in_it(pot, soft));
	float stem = max(abs(q.x - sway * 1.6 * pow(clamp(q.y / tall, 0.0, 1.0), 2.0)) - 0.045, max(0.45 - q.y, q.y - tall));
	float green = min(stem, min(leaf(q, vec2(0.0, 0.55), 0.55 + sway, 0.75), leaf(q, vec2(0.0, 0.62), PI - 0.5 + sway, 0.7)));
	vec2 h = q - head;
	float r = 0.27 + 0.10 * b;
	for (int i = 0; i < 3; i++) {   // the leaves round its neck
		green = min(green, leaf(h, vec2(0.0, -r * 0.8), -0.2 + (PI + 0.4) * float(i) * 0.5, 0.42));
	}
	o = mix(o, vec4(light * 0.16 + vec3(0.02, 0.10, 0.02), 1.0), in_it(green, soft));
	float face = length(h * vec2(1.0, 0.86)) - r;
	float ear = length(vec2(abs(h.x) - r, h.y)) - 0.075;
	vec3 skin = FACE[int(fract(a * 7.0) * 3.99)] * (0.45 + 0.75 * smoothstep(-r, r, h.y + h.x * 0.3));
	o = mix(o, vec4(skin, 1.0), in_it(min(face, ear), soft));
	float shut = step(0.975, sin(TIME * 0.7 + a * 80.0) * 0.5 + 0.5);
	vec2 e = vec2(abs(h.x) - 0.10, (h.y - 0.06) / mix(1.0, 0.15, shut));
	float smile = max(abs(length(h - vec2(0.0, 0.02)) - 0.155) - 0.018, h.y + 0.06);
	float brow = sd_line(vec2(abs(h.x), h.y), vec2(0.05, 0.16 + 0.04 * b), vec2(0.17, 0.17)) - 0.014;
	float dark = min(min(length(e) - 0.034, smile), brow);
	o = mix(o, vec4(vec3(0.01), 1.0), in_it(dark, soft) * in_it(face, soft));
	float hair = b > 0.5 ? leaf(h, vec2(0.0, r * 0.95), PI * 0.5 + 0.4 * sin(TIME + a * 9.0), 0.34) : max(abs(face) - 0.035, 0.12 - h.y);
	o = mix(o, vec4(b > 0.5 ? vec3(0.05, 0.26, 0.04) : vec3(0.06, 0.035, 0.02), 1.0), in_it(hair, soft));
	return o;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.10));
	vec2 slip = into.xy / into.z;
	vec3 c = iron.rgb * (0.6 + 0.8 * fbm(p * 2.0));
	vec3 shine = vec3(0.0);
	float rough = 0.6;
	float bars;
	float mist = fbm(p * 0.9 + vec2(0.0, TIME * 0.015) + side * 4.0);
	if (side > 3.5) {   // through the roof: leaves, and the lamps under them
		vec2 m = abs(fract(p / 2.0) - 0.5) * 2.0;
		bars = min(1.0 - max(m.x, m.y) - 0.06, 10.0);
		vec2 deep = p + clamp(slip, vec2(-3.0), vec2(3.0)) * 1.4;
		float leaves = fbm(deep * 1.3) + 0.35 * sin(atan(fract(deep.y / 1.7) - 0.5, fract(deep.x / 1.7) - 0.5) * 5.0 + h1(floor(deep / 1.7)) * 9.0) * 0.4;
		vec3 room = lamp.rgb * mix(0.07, 0.45, smoothstep(0.35, 0.75, leaves));
		room = mix(room, vec3(0.16, 0.24, 0.17), smoothstep(0.5, 0.8, mist) * 0.5);
		float pane = 1.0 - in_it(bars, px);
		shine = room * pane * brightness * 0.8;
		c = mix(c, vec3(0.012, 0.018, 0.014), pane);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = mix(shine, lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1, in_it(edge - 0.28, px));
	} else {
		float storey = p.y > 4.5 ? 1.0 : 0.0;
		float y = p.y - storey * 4.1 - 0.55;
		vec2 m = abs(fract(vec2(p.x / 1.6 + 0.5, (p.y - 0.4) / 2.05)) - 0.5) * vec2(1.6, 2.05);
		bars = min(0.80 - m.x, 1.025 - m.y) - 0.045;
		bars = min(bars, abs(p.y - 4.5) - 0.17);
		bars = min(bars, min(7.75 - abs(p.x), min(p.y - 0.40, UV2.y - 0.45 - p.y)));
		float pane = 1.0 - in_it(bars, px);
		if (pane > 0.0) {
			vec2 far = vec2(p.x, y) + slip * vec2(2.4, 1.5);
			vec2 near = vec2(p.x, y) + slip * vec2(0.7, 0.4);
			vec3 light = mix(lamp.rgb, lamp_b.rgb, step(0.5, h1(vec2(storey, side))) * 0.75);
			float tube = abs(far.y - 3.2) - 0.07;
			vec3 room = light * (0.10 + 0.50 * exp(-abs(far.y - 3.2) * 0.9)) + light * in_it(tube, px * 2.0) * 0.9;
			room *= 0.65 + 0.5 * smoothstep(0.3, 0.7, fbm(far * 1.6));
			vec4 back = row(vec2(far.x + 0.9, far.y), storey + side * 3.0 + 20.0, px * 1.8, light);
			room = mix(room, back.rgb * light * 0.9, back.a * 0.85);
			vec4 front = row(near, storey + side * 3.0, px * 1.2, light);
			room = mix(room, front.rgb * (0.35 + light * 0.75), front.a);
			float wet = smoothstep(0.56, 0.78, mist) * 0.45;   // the panes sweat
			room = mix(room, light * 0.16 + vec3(0.02, 0.03, 0.02), wet);
			shine = room * pane * brightness;
			c = mix(c, vec3(0.008, 0.012, 0.010), pane);
			rough = mix(rough, 0.5, pane);
		}
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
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
