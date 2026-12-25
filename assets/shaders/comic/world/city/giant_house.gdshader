// Written by tools/comic/writer from res://assets/shaders/city/giant_house.gdshader: don't change it here. (made from: 7e490f1af752ebf23a0820533aa7f63a)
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

// The building with one tenant: a door four floors high, a flap in it for the cat, and a window with the
// tenant's eye in it, which looks at you.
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


uniform vec4 tile_a : source_color = vec4(0.16, 0.32, 0.15, 1.0);
uniform vec4 tile_b : source_color = vec4(0.32, 0.40, 0.11, 1.0);
uniform vec4 door_paint : source_color = vec4(0.60, 0.27, 0.05, 1.0);
uniform int door_side = 0;     // which face has the door (0 east, 1 west, 2 south, 3 north)
uniform int eye_side = 2;      // which one has the eye
uniform float brightness : hint_range(0.0, 4.0) = 1.3;

varying vec3 mid_eye;   // where the eye is, seen from the camera

void vertex() {
	mid_eye = (MODELVIEW_MATRIX * vec4(VERTEX - TANGENT * UV.x - vec3(0.0, UV.y - 6.3, 0.0), 1.0)).xyz;

	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}

float tiles(vec2 p, out vec2 id) {   // big glazed bricks: how deep inside one
	vec2 s = p / vec2(2.4, 1.2);
	id.y = floor(s.y);
	s.x += 0.5 * mod(id.y, 2.0);
	id.x = floor(s.x);
	vec2 q = (fract(s) - 0.5) * vec2(2.4, 1.2);
	return -sd_box(q, vec2(1.17, 0.57), 0.14);
}

float door_high(vec2 p) {   // the door's panels, mouldings, knob, slot: how far they stand out
	vec2 q = vec2(abs(p.x) - 1.35, p.y);
	float h = 0.0;
	float big = min(sd_box(q - vec2(0.0, 8.5), vec2(0.95, 1.75), 0.1), sd_box(q - vec2(0.0, 5.05), vec2(0.95, 0.95), 0.1));
	h += 0.12 * smoothstep(0.02, -0.18, big) - 0.10 * smoothstep(0.12, 0.0, abs(big));
	float knob = length(p - vec2(2.25, 4.55));
	h += 0.35 * sqrt(max(0.0, 1.0 - knob * knob / 0.16));
	float slot = sd_box(p - vec2(0.0, 3.35), vec2(1.0, 0.24), 0.05);
	h += 0.07 * smoothstep(0.02, -0.04, slot) - 0.14 * smoothstep(0.02, -0.04, slot + 0.12);
	float flap = sd_arch(p - vec2(-0.2, 0.0), 1.15, 2.55);
	h += 0.08 * smoothstep(0.0, 0.05, 0.16 - abs(flap));
	return h;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	int side = int(COLOR.g * 10.0 + 0.5);
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec2 id;
	float away = tiles(p, id);
	float own = h1(id + float(side) * 9.0);
	float grime = fbm(p * 0.9 + float(side) * 5.0);
	vec3 c = mix(tile_a.rgb, tile_b.rgb, smoothstep(0.2, 0.8, own)) * (0.55 + 0.75 * grime);
	c = mix(vec3(0.02, 0.025, 0.02), c, smoothstep(0.0, 0.05 + px, away));
	float e = max(px, 0.02);
	vec2 other;
	float tu = tiles(p + vec2(e, 0.0), other);
	float tv = tiles(p + vec2(0.0, e), other);
	vec3 n = tilted(NORMAL, TANGENT, BINORMAL, smoothstep(0.0, 0.22, away) * 0.10, smoothstep(0.0, 0.22, tu) * 0.10, smoothstep(0.0, 0.22, tv) * 0.10, e);
	float rough = 0.48 + 0.35 * grime;
	float metal = 0.0;
	vec3 shine = vec3(0.0);
	if (side < 4) {
		c *= 1.0 - 0.55 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.2, p.y * 0.13) + 4.0));   // what ran down it
	}

	if (side == door_side) {
		float hole = sd_box(p - vec2(0.0, 5.6), vec2(3.05, 5.6), 0.10);
		float trim = sd_box(p - vec2(0.0, 5.75), vec2(3.60, 5.95), 0.10);
		float t = in_it(trim, px);
		vec3 stone = vec3(0.30, 0.30, 0.22) * (0.6 + 0.6 * grime) * (0.65 + 0.35 * smoothstep(0.0, 0.15, hole) * smoothstep(0.0, 0.12, -trim));
		c = mix(c, stone, t);
		n = normalize(mix(n, NORMAL, t));
		if (hole < 0.0) {
			n = tilted(NORMAL, TANGENT, BINORMAL, door_high(p), door_high(p + vec2(e, 0.0)), door_high(p + vec2(0.0, e)), e);
			float grain = n2(vec2(p.x * 22.0 + 2.0 * n2(p * vec2(1.5, 0.5)), p.y * 0.8));
			c = door_paint.rgb * (0.55 + 0.35 * grain + 0.35 * grime);
			c = mix(c, vec3(0.10, 0.05, 0.02), smoothstep(0.60, 0.72, fbm(p * 1.3 + 8.0)) * 0.85);   // paint that came off
			c *= mix(0.35, 1.0, smoothstep(0.0, 0.25, -hole));
			rough = 0.45;
			float knob = length(p - vec2(2.25, 4.55)) - 0.40;
			float slot = sd_box(p - vec2(0.0, 3.35), vec2(1.0, 0.24), 0.05);
			float brass = max(in_it(knob, px), in_it(slot, px));
			c = mix(c, vec3(0.62, 0.40, 0.10) * (0.7 + 0.5 * grime), brass);
			metal = brass * 0.85;
			rough = mix(rough, 0.25, brass);
			c = mix(c, vec3(0.0), in_it(slot + 0.12, px));
			vec2 lq = p - vec2(0.25, 3.38);   // a letter that doesn't fit
			lq = vec2(lq.x * 0.98 + lq.y * 0.2, lq.y * 0.98 - lq.x * 0.2);
			float letter = sd_box(lq, vec2(0.42, 0.22), 0.01);
			c = mix(c, vec3(0.62, 0.58, 0.46) * (1.0 - 0.4 * in_it(abs(lq.y - 0.22 + abs(lq.x) * 0.5) - 0.012, px)), in_it(letter, px));
			float key = min(length(p - vec2(2.25, 3.75)) - 0.13, sd_box(p - vec2(2.25, 3.52), vec2(0.065, 0.20), 0.01));
			shine += vec3(0.75, 1.0, 0.30) * (in_it(key, px) * 2.2 + exp(-max(key, 0.0) * 9.0) * 0.12);
			// the flap, and who it's for
			float flap = sd_arch(p - vec2(-0.2, 0.0), 1.15, 2.55);
			float dark = in_it(flap, px);
			c = mix(c, vec3(0.008, 0.01, 0.008), dark);
			rough = mix(rough, 1.0, dark);
			metal *= 1.0 - dark;
			shine *= 1.0 - dark;
			vec2 cat = p - vec2(-0.2 + 0.25 * sin(TIME * 0.37), 1.35 + 0.08 * sin(TIME * 0.9));
			cat.x = abs(cat.x) - 0.34;
			float shut = smoothstep(0.975, 0.99, sin(TIME * 0.8 + 1.0));
			cat = vec2(cat.x * 0.94 - cat.y * 0.34, cat.y * 0.94 + cat.x * 0.34);
			float ball = length(cat * vec2(1.0, 1.35 + 12.0 * shut)) - 0.19;
			float slit = length(cat * vec2(5.5, 1.1)) - 0.17;
			shine += vec3(0.65, 1.0, 0.20) * in_it(ball, px) * (1.0 - in_it(slit, px)) * dark * 1.6;
		}
	} else if (side == eye_side) {
		vec2 q = p - vec2(0.0, 6.3);
		float w = sd_box(q, vec2(5.0, 3.1), 0.5);
		float frame = in_it(w - 0.42, px);
		c = mix(c, vec3(0.30, 0.30, 0.22) * (0.6 + 0.6 * grime) * (0.5 + 0.5 * smoothstep(0.0, 0.2, w)), frame);
		n = normalize(mix(n, NORMAL, frame));
		if (w < 0.0) {
			// the pupil goes to where you are
			vec3 to = normalize(-mid_eye);
			vec2 turn = vec2(dot(to, TANGENT), dot(to, BINORMAL));
			turn = turn * vec2(1.55, 1.15) + 0.06 * vec2(n2(vec2(TIME * 3.0, 1.0)) - 0.5, n2(vec2(TIME * 3.0, 9.0)) - 0.5);
			float trip = fract(TIME / 6.3);   // a blink
			float lid = max(1.0 - smoothstep(0.0, 0.018, trip), smoothstep(0.985, 1.0, trip));
			float up = mix(2.35, 0.02, lid) * (1.0 - 0.12 * sin(TIME * 0.4)) * (1.0 - pow(abs(q.x) / 4.3, 2.2));
			float eye = max(q.y - up, -q.y - up * 0.82);
			vec3 skin = vec3(0.25, 0.30, 0.13) * (0.45 + 0.6 * fbm(q * 1.6)) * (0.6 + 0.4 * sin(eye * 9.0) * exp(-max(eye, 0.0) * 1.6));
			skin *= mix(0.3, 1.0, smoothstep(0.0, 0.5, eye));
			vec3 ball = vec3(0.80, 0.76, 0.58) * (1.0 - 0.35 * smoothstep(1.6, 4.0, length(q)));
			float angle = atan(q.y, q.x);
			float from = length(q - turn);
			float red = smoothstep(0.10, 0.0, abs(n2(vec2(angle * 5.0 + 0.4 * n2(q * 2.0), length(q) * 0.8)) - 0.5)) * smoothstep(1.4, 3.6, length(q));
			ball = mix(ball, vec3(0.55, 0.10, 0.06), red * 0.7);
			float ray = n2(vec2(atan(q.y - turn.y, q.x - turn.x) * 12.0, from * 1.5));
			vec3 iris = mix(vec3(0.10, 0.35, 0.05), vec3(0.75, 0.80, 0.10), ray * smoothstep(1.55, 0.5, from));
			ball = mix(ball, iris, in_it(from - 1.50, max(px, 0.06)));
			ball = mix(ball, vec3(0.02, 0.05, 0.02), in_it(abs(from - 1.50) - 0.07, max(px, 0.05)) * 0.8);
			float pupil = length((q - turn) * vec2(1.0, 0.9)) - 0.62 - 0.07 * sin(TIME * 0.7);
			ball = mix(ball, vec3(0.0), in_it(pupil, max(px, 0.03)));
			ball += vec3(0.8, 0.95, 0.9) * in_it(length(q - turn - vec2(-0.55, 0.65)) - 0.22, max(px, 0.04));
			ball *= mix(0.30, 1.0, smoothstep(0.0, 0.7, -eye));
			vec3 inside = mix(skin, ball, in_it(eye, px));
			float curtains = in_it(3.75 + 0.18 * sin(q.y * 0.9) - abs(q.x), px);
			float folds = 0.5 + 0.5 * sin(q.x * 9.0 + 0.6 * sin(q.y));
			inside = mix(inside, vec3(0.60, 0.30, 0.04) * (0.30 + 0.7 * folds), curtains);
			float bar = in_it(min(abs(q.x - 2.2), abs(q.x + 2.2)) - 0.09, px);
			c = mix(inside * 0.30, vec3(0.20, 0.20, 0.15), bar);
			shine = inside * brightness * 0.50 * (1.0 - bar) * smoothstep(0.0, 0.25, -w);
			rough = 0.10;
			n = NORMAL;
		}
	} else if (side < 4) {   // the others: two windows with the light on
		vec2 q = vec2(abs(p.x) - 4.0, p.y - 2.2);
		float which = step(0.0, p.x);
		float w = sd_box(q - vec2(0.0, 3.6), vec2(2.5, 3.6), 0.3);
		c = mix(c, vec3(0.30, 0.30, 0.22) * (0.5 + 0.6 * grime), in_it(w - 0.32, px));
		if (w < 0.0) {
			vec3 room = curtain(vec2(p.x - sign(p.x) * 4.0, q.y), vec2(5.0, 7.2), vec3(0.62, 0.85, 0.12), 0.83 - 0.31 * which + 0.07 * float(side), TIME * 0.4, px);
			float bar = in_it(min(abs(q.x), abs(q.y - 4.6)) - 0.08, px);
			c = mix(vec3(0.02), vec3(0.2, 0.2, 0.15), bar);
			shine = room * brightness * 0.75 * (1.0 - bar);
			rough = 0.15;
			n = NORMAL;
		}
	} else {   // the roof: a doormat, for whoever comes that way
		float mat_at = sd_box(p, vec2(5.6, 3.4), 0.2);
		float m = in_it(mat_at, px);
		float hairs = n2(p * vec2(40.0, 14.0));
		vec3 coir = vec3(0.30, 0.19, 0.08) * (0.45 + 0.8 * mix(0.5, hairs, clamp(1.0 - px * 12.0, 0.0, 1.0)));
		coir = mix(coir, vec3(0.05, 0.09, 0.03), in_it(abs(mat_at + 0.45) - 0.10, px));
		c = mix(c, coir, m);
		rough = mix(rough, 1.0, m);
		n = normalize(mix(n, NORMAL, m));
	}
	float edge = side < 4 ? UV2.y - p.y : min(UV2.x * 0.5 - abs(p.x), UV2.y * 0.5 - abs(p.y));   // a lit line along its top
	shine += vec3(0.40, 0.90, 0.08) * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.25;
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
