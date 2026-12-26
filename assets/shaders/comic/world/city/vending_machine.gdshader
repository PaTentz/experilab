// Written by tools/comic/writer from res://assets/shaders/city/vending_machine.gdshader: don't change it here. (made from: dffc2605e713dfff8bf4b9435a96b48a)
// sheet: st_sheet = city_iron
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// A vending machine as big as a house: shelves of things nobody should sell, coils, keys, the slot they drop
// into. Now and then one is bought and falls. The shelves sit behind the glass, so they shift as you run past.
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


uniform vec4 body : source_color = vec4(0.02, 0.20, 0.26, 1.0);
uniform vec4 trim : source_color = vec4(0.85, 0.36, 0.04, 1.0);
uniform vec4 lamp : source_color = vec4(0.45, 0.95, 0.85, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec2 CELL = vec2(2.0, 2.2);      // one ware's place, metres
const vec2 FIRST = vec2(-7.5, 3.2);    // the glass's corner; 6 wide, 4 high

// One ware, standing on its shelf at 0, about 1.6 high: rgb = its color, a = is it there; glow = its own light.
vec4 ware(vec2 p, float a, float t, float px, out vec3 glow) {
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	float kind = floor(a * 7.99);
	float b = fract(a * 41.7);
	if (kind < 1.0) {   // a planet
		vec2 q = p - vec2(0.0, 0.80);
		float d = length(q) - 0.52;
		float band = n2(vec2(q.y * 7.0 + 0.6 * n2(q * 4.0 + t * 0.3), b * 30.0 + q.x * 0.8 + t * 0.15));
		vec3 land = mix(mix(vec3(0.05, 0.25, 0.55), vec3(0.75, 0.30, 0.08), step(0.5, b)), vec3(0.75, 0.70, 0.45), smoothstep(0.35, 0.7, band));
		float ring = abs(length((q + vec2(q.y * 0.35, 0.0)) * vec2(1.0, 4.2)) - 0.80) - 0.07;
		c = mix(c, vec4(0.75, 0.60, 0.35, 1.0), in_it(ring, px) * step(0.0, q.y));
		c = mix(c, vec4(land * (0.35 + 0.9 * smoothstep(-0.6, 0.6, q.x * -0.6 + q.y)), 1.0), in_it(d, px));
		c = mix(c, vec4(0.85, 0.70, 0.40, 1.0), in_it(ring, px) * step(q.y, 0.0));
	} else if (kind < 4.0) {   // a jar: a brain, a grandma, somebody unborn
		float jar = sd_box(p - vec2(0.0, 0.80), vec2(0.56, 0.74), 0.20);
		vec3 juice = kind < 2.0 ? vec3(0.35, 0.90, 0.12) : (kind < 3.0 ? vec3(0.95, 0.60, 0.15) : vec3(0.05, 0.75, 0.60));
		float within = in_it(jar, px);
		c = vec4(juice * 0.22, within);
		glow = juice * (0.10 + 0.25 * smoothstep(0.0, 1.5, p.y)) * within + juice * 0.7 * in_it(abs(jar) - 0.015, px);
		vec2 q = p - vec2(0.0, 0.78 + 0.04 * sin(t * 1.1 + b * 20.0));
		if (kind < 2.0) {
			float d = length(q * vec2(0.85, 1.15)) - 0.34;
			float fold = sin(q.x * 26.0 + 5.0 * sin(q.y * 11.0)) * 0.5 + 0.5;
			c = mix(c, vec4(mix(vec3(0.45, 0.14, 0.16), vec3(0.95, 0.52, 0.50), fold) * step(0.015, abs(q.x)), 1.0), in_it(d, px));
			float stem = sd_line(q, vec2(0.0, -0.25), vec2(0.06 * sin(t), -0.55)) - 0.045;
			c = mix(c, vec4(0.70, 0.35, 0.32, 1.0), in_it(stem, px));
		} else if (kind < 3.0) {
			float cardigan = sd_box(q - vec2(0.0, -0.50), vec2(0.36, 0.30), 0.16);
			c = mix(c, vec4(mix(vec3(0.45, 0.10, 0.30), vec3(0.65, 0.25, 0.42), step(0.5, fract(q.y * 9.0))), 1.0), in_it(cardigan, px));
			float bun = length(q - vec2(0.0, 0.46));
			float hair = min(length(q - vec2(0.0, 0.08)) - 0.33, bun - 0.15);
			c = mix(c, vec4(vec3(0.62, 0.62, 0.60) * (0.8 + 0.3 * sin(bun * 60.0)), 1.0), in_it(hair, px));
			float face = length(q * vec2(1.05, 0.95)) - 0.25;
			c = mix(c, vec4(0.80, 0.55, 0.40, 1.0), in_it(face, px));
			vec2 eye = vec2(abs(q.x) - 0.115, q.y - 0.03);
			float blink = step(0.05, fract(t * 0.23 + b));
			c = mix(c, vec4(0.92, 0.95, 0.90, 1.0), in_it(length(eye) - 0.095, px));
			c = mix(c, vec4(0.02, 0.02, 0.02, 1.0), in_it(length(eye * vec2(1.0, mix(6.0, 1.0, blink))) - 0.035, px));
			float glasses = min(abs(length(eye) - 0.10), max(abs(q.y - 0.04), abs(q.x) - 0.03)) - 0.014;
			c = mix(c, vec4(0.65, 0.40, 0.08, 1.0), in_it(glasses, px));
			c = mix(c, vec4(0.30, 0.04, 0.05, 1.0), in_it(max(abs(length(q - vec2(0.0, -0.22)) - 0.09) - 0.012, -0.17 - q.y), px));
		} else {
			float curl = length(q - vec2(0.05, 0.12)) - 0.24;
			curl = melt(curl, sd_line(q, vec2(0.10, -0.05), vec2(-0.08, -0.32)) - 0.13, 0.12);
			curl = melt(curl, sd_line(q, vec2(-0.08, -0.32), vec2(0.18, -0.36 + 0.05 * sin(t * 2.0))) - 0.05, 0.08);
			c = mix(c, vec4(0.80, 0.42, 0.34, 1.0), in_it(curl, px));
			c = mix(c, vec4(0.01, 0.01, 0.01, 1.0), in_it(length(q - vec2(-0.05, 0.12)) - 0.09, px));
			glow += vec3(0.7, 0.9, 0.8) * in_it(length(q - vec2(-0.08, 0.15)) - 0.025, px);
		}
		c = mix(c, vec4(0.40, 0.30, 0.12, 1.0), in_it(sd_box(p - vec2(0.0, 1.56), vec2(0.46, 0.09), 0.03), px));
	} else if (kind < 5.0) {   // an eye, looking
		vec2 q = p - vec2(0.0, 0.66);
		float d = length(q) - 0.58;
		float vein = smoothstep(0.06, 0.0, abs(n2(q * 5.0 + b * 9.0) - 0.5)) * smoothstep(0.2, 0.55, length(q));
		c = mix(c, vec4(mix(vec3(0.82, 0.80, 0.70), vec3(0.65, 0.08, 0.06), vein) * (0.55 + 0.55 * smoothstep(-0.6, 0.5, q.y)), 1.0), in_it(d, px));
		vec2 way = q - 0.20 * vec2(sin(t * 0.7 + b * 30.0), 0.5 * sin(t * 0.43 + b * 11.0));
		vec3 iris = mix(vec3(0.02, 0.50, 0.45), vec3(0.75, 0.45, 0.02), step(0.5, b));
		c = mix(c, vec4(iris * (0.6 + 0.6 * fract(atan(way.y, way.x) * 5.0)), 1.0), in_it(length(way) - 0.24, px));
		c = mix(c, vec4(0.0, 0.0, 0.0, 1.0), in_it(length(way) - 0.11, px));
	} else if (kind < 6.0) {   // a hand, waving
		vec2 q = p;
		q.x += p.y * 0.16 * sin(t * 2.2 + b * 10.0);
		float d = sd_line(q, vec2(0.0, 0.0), vec2(0.0, 0.45)) - 0.17;
		d = melt(d, sd_box(q - vec2(0.0, 0.72), vec2(0.28, 0.26), 0.12), 0.1);
		for (int i = 0; i < 4; i++) {
			float x = -0.21 + 0.14 * float(i);
			d = melt(d, sd_line(q, vec2(x, 0.85), vec2(x * 1.35, 1.35 + 0.08 * sin(t * 3.0 + float(i)) - 0.5 * x * x)) - 0.062, 0.03);
		}
		d = melt(d, sd_line(q, vec2(0.22, 0.62), vec2(0.50, 0.92)) - 0.070, 0.05);
		vec3 skin = b < 0.5 ? vec3(0.30, 0.55, 0.22) : vec3(0.78, 0.48, 0.34);
		c = mix(c, vec4(skin * (0.75 + 0.4 * n2(q * 8.0)), 1.0), in_it(d, px));
		c = mix(c, vec4(0.40, 0.02, 0.02, 1.0), in_it(max(d, q.y - 0.14), px));
	} else if (kind < 7.0) {   // an egg, not for long
		vec2 q = p - vec2(0.02 * sin(t * 18.0) * step(0.8, fract(t * 0.3 + b)), 0.68);
		float d = length(q * vec2(1.15, q.y > 0.0 ? 0.80 : 1.0)) - 0.58;
		float spot = step(0.62, n2(q * 6.0 + b * 40.0));
		c = mix(c, vec4(mix(vec3(0.55, 0.65, 0.45), vec3(0.20, 0.35, 0.10), spot) * (0.5 + 0.6 * smoothstep(-0.6, 0.6, q.y)), 1.0), in_it(d, px));
		float crack = abs(q.y - 0.12 - 0.10 * (abs(fract(q.x * 4.0) - 0.5) * 4.0 - 1.0)) - 0.07;
		float open = in_it(max(crack, d + 0.04), px);
		c = mix(c, vec4(0.01, 0.01, 0.0, 1.0), open);
		float eyes = length(vec2(abs(q.x - 0.06 * sin(t)) - 0.12, q.y - 0.12)) - 0.055;
		glow = vec3(0.9, 0.75, 0.1) * open * in_it(eyes, px) * step(0.1, fract(t * 0.4 + b));
	} else {   // a city in a glass ball
		vec2 q = p - vec2(0.0, 0.82);
		float ball = length(q) - 0.60;
		float within = in_it(ball, px);
		c = vec4(0.01, 0.05, 0.10, within);
		float i = floor(q.x / 0.15);
		float top = -0.28 + 0.48 * h1(vec2(i, b * 50.0)) * (1.0 - abs(q.x));
		c = mix(c, vec4(0.04, 0.03, 0.05, 1.0), within * in_it(q.y - top, px));
		vec2 w = fract(q / vec2(0.05, 0.07)) - 0.5;
		float lit = step(0.5, h1(floor(q / vec2(0.05, 0.07)))) * step(max(abs(w.x), abs(w.y)), 0.3) * clamp(1.4 - px * 30.0, 0.15, 1.0);
		glow = vec3(1.0, 0.65, 0.2) * within * in_it(q.y - top + 0.03, px) * lit;
		vec2 fl = fract(q * 5.0 + vec2(0.3 * sin(t), t * 0.5)) - 0.5;
		glow += vec3(0.5, 0.7, 0.7) * within * in_it(length(fl) / 5.0 - 0.014, px) + vec3(0.3, 0.8, 0.8) * in_it(abs(ball) - 0.014, px) * 0.6;
		c = mix(c, vec4(0.30, 0.14, 0.05, 1.0), in_it(sd_box(p - vec2(0.0, 0.14), vec2(0.48, 0.14), 0.03), px));
	}
	return c;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.05));
	float grime = fbm(p * 0.8 + side * 7.0);
	vec3 c = body.rgb * (0.45 + 0.9 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.45 + 0.3 * grime;
	float metal = 0.35;
	if (side > 3.5) {   // its top: ribbed sheets, vents
		float rib = abs(fract(p.x) - 0.5);
		c *= 0.55 + 0.5 * smoothstep(0.02, 0.08 + px, rib);
		float vent = sd_box(abs(p) - vec2(5.2), vec2(1.5), 0.2);
		c = mix(c, vec3(0.02 + 0.06 * step(0.5, fract(p.y * 3.0))), in_it(vent, px));
		c = mix(c, vec3(0.22, 0.09, 0.03), smoothstep(0.55, 0.75, fbm(p * 1.1)) * 0.7);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = trim.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		float t = TIME;
		vec2 last = FIRST + CELL * vec2(6.0, 4.0);
		float glass = sd_box(p - (FIRST + last) * 0.5, (last - FIRST) * 0.5, 0.25);
		c = mix(c, trim.rgb * (0.5 + 0.5 * grime), in_it(abs(glass - 0.16) - 0.10, px));
		if (glass < px) {
			vec3 room = mix(vec3(0.0, 0.035, 0.045), lamp.rgb * 0.10, smoothstep(0.0, 9.0, p.y - FIRST.y));
			float soft = px * (1.0 + 1.0 / into.z / max(length(VERTEX), 1.0));
			// which one is being bought
			float turn = floor(t / 7.0) + side * 5.0;
			float f = fract(t / 7.0) * 7.0;
			vec2 sold = floor(vec2(h1(vec2(turn, 3.0)) * 5.99, 1.0 + h1(vec2(turn, 8.0)) * 2.99));
			vec2 at = (p + into.xy / into.z - FIRST) / CELL;   // (the wares stand a metre in)
			vec2 id = floor(at);
			if (id.x >= 0.0 && id.x < 6.0 && id.y >= 0.0 && id.y < 4.0) {
				vec2 q = vec2(fract(at.x) - 0.5, fract(at.y)) * CELL - vec2(0.0, 0.20);
				float lit = 0.30 + 0.80 * exp(-length(q - vec2(0.0, 2.0)) * 0.9);
				room += lamp.rgb * 0.16 * lit * lit;
				if (!(id == sold && f > 1.2)) {
					vec3 glow;
					float push = id == sold ? 1.0 + 0.10 * smoothstep(0.0, 1.2, f) : 1.0;
					vec4 w = ware(q / push, h1(id + vec2(side * 13.0 + 2.0, 31.0)), t, soft, glow);
					room = mix(room, w.rgb * lit * 0.9, w.a) + glow * 0.8;
				}
				room = mix(room, vec3(0.05, 0.07, 0.07), in_it(abs(q.y + 0.10) - 0.10, soft));
			}
			// the coils and the price tags, nearer to the glass
			vec2 near = (p + into.xy / into.z * 0.45 - FIRST) / CELL;
			if (near.x > 0.0 && near.x < 6.0 && near.y > 0.0 && near.y < 4.0) {
				vec2 q = vec2(fract(near.x) - 0.5, fract(near.y)) * CELL;
				float coil = 1.0;
				for (int i = -2; i < 3; i++) {
					coil = min(coil, abs(length((q - vec2(float(i) * 0.36, 0.52)) * vec2(2.6, 1.0)) - 0.34) - 0.022);
				}
				room = mix(room, vec3(0.20, 0.26, 0.26), in_it(coil, px) * 0.85);
				room = mix(room, vec3(0.12, 0.15, 0.15), in_it(abs(q.y - 0.09) - 0.09, px));
				float tag = sd_box(q - vec2(0.0, 0.09), vec2(0.28, 0.075), 0.02);
				float digits = step(0.35, h1(floor(q * vec2(16.0, 22.0)) + floor(near) * 7.0));
				room += trim.rgb * in_it(tag, px) * mix(0.5, 0.15 + 0.9 * digits, clamp(1.3 - px * 25.0, 0.0, 1.0));
			}
			if (f > 1.2) {   // falling
				vec2 from = FIRST + CELL * (sold + vec2(0.5, 0.09));
				vec2 q = p + into.xy / into.z * 0.35 - from + vec2(0.0, 5.5 * (f - 1.2) * (f - 1.2));
				if (abs(q.x) < 1.0 && q.y > -0.3 && q.y < 2.0) {
					vec3 glow;
					float tip = 0.5 * (f - 1.2);
					q = mat2(vec2(cos(tip), sin(tip)), vec2(-sin(tip), cos(tip))) * q;
					vec4 w = ware(q / 1.12, h1(sold + vec2(side * 13.0 + 2.0, 31.0)), t, px, glow);
					room = mix(room, w.rgb, w.a) + glow;
				}
			}
			room += lamp.rgb * 0.018 * smoothstep(0.10, 0.0, abs(fract((p.x + p.y * 0.7) / 9.0 + 0.3) - 0.5) - 0.05);   // the glass itself
			float g = in_it(glass, px);
			shine = room * brightness * g;
			c = mix(c, vec3(0.01), g);
			rough = mix(rough, 0.45, g);
			metal *= 1.0 - g;
		}
		// the panel: a screen, keys, a hole for your arm
		vec2 q = p - vec2(6.25, 0.0);
		float plate = sd_box(q - vec2(0.0, 7.6), vec2(1.20, 4.4), 0.15);
		c = mix(c, vec3(0.035, 0.04, 0.045) * (0.6 + 0.8 * grime), in_it(plate, px));
		float screen = sd_box(q - vec2(0.0, 11.0), vec2(0.95, 0.55), 0.08);
		float dots = step(0.45, h1(floor(q * vec2(9.0, 7.0)) + floor(t * 0.7)));
		shine += lamp.rgb * in_it(screen, px) * (0.10 + 0.55 * dots * step(abs(q.y - 11.0), 0.30));
		vec2 k = (q - vec2(-0.95, 7.2)) / vec2(0.633, 0.70);
		vec2 kid = floor(k);
		if (kid.x >= 0.0 && kid.x < 3.0 && kid.y >= 0.0 && kid.y < 4.0) {
			float key = sd_box((fract(k) - 0.5) * vec2(0.633, 0.70), vec2(0.24, 0.26), 0.06);
			float pressed = step(0.93, h1(kid + floor(t * 1.5)));
			shine += mix(trim.rgb * 0.35, lamp.rgb * 1.1, pressed) * in_it(key, px) * (0.5 + 0.5 * h1(kid));
		}
		vec2 m = q - vec2(0.0, 5.5);
		float hole = length(m) - 0.62;
		c = mix(c, vec3(0.30, 0.32, 0.30), in_it(abs(hole - 0.08) - 0.08, px));
		c = mix(c, vec3(0.0), in_it(hole, px));
		float bite = max(hole, 0.30 + 0.28 * abs(fract(atan(m.y, m.x) * 1.91) - 0.5) - length(m));   // (it has teeth)
		c = mix(c, vec3(0.45, 0.42, 0.30), in_it(bite, px));
		float run = smoothstep(0.42, 0.62, n2(vec2(q.x * 7.0, p.y * 0.25 + side))) * smoothstep(0.65, 0.2, abs(q.x));
		run *= smoothstep(1.2 + 1.5 * n2(vec2(q.x * 5.0, 1.0)), 3.2, p.y) * step(p.y, 5.1);
		c = mix(c, vec3(0.16, 0.006, 0.005), run);
		// where it drops; somebody in there, feeling about
		float flap = sd_box(p - vec2(-1.5, 1.55), vec2(3.6, 0.95), 0.15);
		c = mix(c, trim.rgb * 0.45, in_it(flap - 0.14, px));
		float drop = in_it(flap, px);
		c = mix(c, vec3(0.012, 0.015, 0.015), drop);
		vec2 h = p - vec2(-2.8 + 1.1 * sin(t * 0.5 + side), 0.62);
		vec2 palm = vec2(0.25 * sin(t * 1.7), 0.42);
		float arm = sd_line(h, vec2(0.0, 1.3), palm) - 0.16;
		for (int i = 0; i < 4; i++) {
			vec2 tip = vec2(-0.27 + 0.18 * float(i), -0.40 + 0.05 * sin(t * 6.0 + float(i) * 1.4));
			arm = melt(arm, sd_line(h - palm, vec2(0.0), tip) - 0.055, 0.05);
		}
		c = mix(c, vec3(0.24, 0.42, 0.16) * (0.6 + 0.5 * smoothstep(1.3, 0.0, h.y)), in_it(arm, px) * drop);
		float edge = min(UV2.x * 0.5 - abs(p.x), UV2.y - p.y);
		c = mix(c, trim.rgb * 0.5, in_it(edge - 0.16, px));
		c *= 1.0 - 0.45 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.5, p.y * 0.15) + 14.0)) * in_it(-glass, px);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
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
