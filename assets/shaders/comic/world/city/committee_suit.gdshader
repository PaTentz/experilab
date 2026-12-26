// Written by tools/comic/writer from res://assets/shaders/city/committee_suit.gdshader: don't change it here. (made from: 7a888991dcc99a64ec39ef650c3dd7e5)
// sheet: st_sheet = city_cloth
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// What the Welcome Committee wears: one suit for all of them (the spire's base), shirt collar and bow tie on the step
// above it. Inside the suit: the tourist information (racks of leaflets, the model city's desk). World-aligned.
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


uniform vec4 cloth : source_color = vec4(0.035, 0.075, 0.105, 1.0);
uniform vec4 shirt : source_color = vec4(0.46, 0.43, 0.35, 1.0);
uniform vec4 tie : source_color = vec4(0.80, 0.33, 0.04, 1.0);

const vec3 EDGE = vec3(0.04, 0.90, 0.50);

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

vec3 weave(vec2 p, float px) {
	float near = clamp(1.0 - px * 14.0, 0.0, 1.0);
	float threads = mix(0.9, 0.75 + 0.3 * step(0.5, fract((p.x + p.y) / 0.12)), near);
	float pin = in_it(abs(fract(p.x / 0.55) - 0.5) * 0.55 - 0.018, px);
	return mix(cloth.rgb * threads * (0.75 + 0.5 * fbm(p * 0.9)), vec3(0.16, 0.22, 0.24), pin * 0.7);
}

// 16 m wide, 3.8 high: lapels, buttons, a pocket
vec3 jacket(vec2 p, float px) {
	float soft = max(px, 0.015);
	vec3 c = weave(p, px);
	float m = abs(p.x);
	c *= 1.0 - 0.5 * in_it(abs(m - 6.9 - 0.15 * sin(p.y)) - 0.03, 0.06);           // where the sleeves start
	float v = 2.9 * clamp((p.y - 0.2) / 3.6, 0.0, 1.0);                             // the V the shirt shows in
	c = mix(c, c * 0.3, in_it(abs(p.x - 0.03) - 0.025, px) * step(p.y, 0.6));
	float lapel_out = v + 1.35 * smoothstep(0.2, 2.5, p.y) - 1.1 * smoothstep(2.5, 2.62, p.y) * (1.0 - smoothstep(2.62, 3.5, p.y));
	float lapel = max(v - m, m - lapel_out);
	c = mix(c, cloth.rgb * vec3(1.5, 1.35, 1.3) * (0.7 + 0.5 * n2(p * 3.0)), in_it(lapel, soft));
	c *= 1.0 - 0.55 * in_it(abs(m - lapel_out) - 0.03, 0.05) * step(0.3, p.y);
	float front = in_it(m - v, soft);
	vec3 s = shirt.rgb * (0.7 + 0.3 * fbm(p * 1.2)) * (1.0 - 0.35 * smoothstep(0.35, 0.0, v - m));
	s *= 1.0 - 0.4 * in_it(abs(p.x - 0.22) - 0.015, px);
	float button = length(vec2(p.x, (fract(p.y / 0.9) - 0.5) * 0.9)) - 0.11;
	s = mix(s, vec3(0.20, 0.17, 0.12), in_it(button, soft));
	c = mix(c, s, front);
	vec2 q = vec2(p.x - 5.0, p.y - 2.35);                                           // the pocket, a handkerchief with a nose's worth in it
	float cloth_up = max(abs(q.x) - 0.75, max(-q.y, q.y - 0.35 - 0.30 * abs(fract(q.x * 0.9 + 0.2) - 0.5)));
	c = mix(c, vec3(0.55, 0.24, 0.05) * (0.7 + 0.4 * n2(q * 6.0)), in_it(cloth_up, soft));
	c = mix(c, cloth.rgb * 1.6, in_it(sd_box(q + vec2(0.0, 0.10), vec2(0.95, 0.13), 0.02), soft));
	return c;
}

// 10 m wide, 3 high: the collar and the bow tie
vec3 collar(vec2 p, float px) {
	float soft = max(px, 0.015);
	float m = abs(p.x);
	vec3 c = shirt.rgb * (0.55 + 0.35 * fbm(p * 1.1));
	float wing = max(m - 4.4, max(0.35 + 0.28 * m - p.y, 0.12 - m));
	c *= 1.0 - 0.5 * in_it(wing - 0.12, 0.2);
	c = mix(c, shirt.rgb * (0.85 + 0.35 * fbm(p * 0.8)), in_it(wing, soft));
	c *= 1.0 - 0.3 * in_it(abs(wing + 0.14) - 0.012, px) * step(0.5, fract(p.x * 5.0));   // stitches
	vec2 q = vec2(m, p.y - 1.35);
	float lobe = max(abs(q.y) - 0.40 - 0.27 * q.x, max(0.2 - q.x, q.x - 3.1 + 0.25 * cos(q.y * 2.2)));
	c *= 1.0 - 0.55 * in_it(lobe - 0.10, 0.25);
	vec2 d = (fract(vec2(p.x, q.y) / 0.62 + vec2(0.5 * mod(floor(q.y / 0.62), 2.0), 0.0)) - 0.5) * 0.62;
	vec3 silk = mix(tie.rgb, vec3(0.04, 0.42, 0.34), in_it(length(d) - 0.16, soft));
	silk *= 0.55 + 0.55 * smoothstep(0.2, 1.7, q.x) - 0.25 * in_it(abs(q.y - 0.14 * sin(q.x * 2.0)) - 0.04, 0.12) * smoothstep(2.4, 0.4, q.x);
	c = mix(c, silk, in_it(lobe, soft));
	float knot = sd_box(q, vec2(0.48, 0.52), 0.18);
	c = mix(c, tie.rgb * (0.95 + 0.3 * q.y), in_it(knot, soft));
	c *= 1.0 - 0.6 * in_it(abs(knot) - 0.03, 0.05);
	return c;
}

// the racks: places to see, if you have to
vec3 leaflets(vec2 p, float px, out vec3 shine) {
	float soft = max(px, 0.006);
	vec2 cell = vec2(0.86, 1.06);
	vec2 s = vec2(p.x / cell.x, (p.y - 0.36) / cell.y);
	vec2 id = floor(s);
	vec2 q = (fract(s) - 0.5) * cell;
	float a = h1(id + 4.0);
	float b = h1(id + 33.0);
	vec3 c = vec3(0.15, 0.075, 0.030) * (0.5 + 0.8 * n2(vec2(p.x * 1.5, p.y * 22.0)));
	shine = vec3(0.0);
	if (id.y < 0.0 || id.y > 2.0) {
		return c;
	}
	c = mix(c, c * 0.35, in_it(sd_box(q, cell * 0.5 - 0.05, 0.02), soft));
	float lean = (b - 0.5) * 0.12;
	vec2 l = q - vec2(lean * 0.4, 0.03);
	l.x += l.y * lean;
	float sheet = in_it(sd_box(l, vec2(0.29, 0.41), 0.01), soft);
	vec3 sky = a < 0.25 ? vec3(0.04, 0.34, 0.36) : (a < 0.5 ? vec3(0.55, 0.22, 0.04) : (a < 0.75 ? vec3(0.42, 0.06, 0.20) : vec3(0.24, 0.34, 0.05)));
	vec3 page = sky * (0.55 + 0.9 * smoothstep(-0.3, 0.4, l.y));
	vec3 ink = vec3(0.60, 0.54, 0.38);
	vec2 m = l - vec2(0.0, 0.10);
	float art;
	float kind = floor(b * 5.0);
	if (kind < 1.0) {          // an eye
		art = max(length(m * vec2(0.75, 1.3)) - 0.15, -(length(m) - 0.06));
	} else if (kind < 2.0) {   // a hill with a door
		art = max(length(m + vec2(0.0, 0.16)) - 0.22, -sd_arch(m + vec2(0.0, 0.16), 0.05, 0.13));
	} else if (kind < 3.0) {   // somebody waving
		art = somebody((m + vec2(0.0, 0.18)) / 0.38, a, TIME * 0.3) * 0.38;
	} else if (kind < 4.0) {   // a hole
		art = abs(length(m * vec2(1.0, 2.0)) - 0.15) - 0.02;
	} else {                   // two moons
		art = min(length(m - vec2(-0.08, 0.05)) - 0.09, length(m - vec2(0.12, -0.04)) - 0.05);
	}
	page = mix(page, ink, in_it(art, soft));
	float line = max(abs(fract((l.y + 0.41) / 0.075) - 0.5) * 0.075 - 0.014, max(l.y + 0.19, abs(l.x) - 0.12 - 0.11 * h1(vec2(floor((l.y + 0.41) / 0.075), a))));
	page = mix(page, ink, in_it(line, soft));
	float taken = step(0.10, fract(a * 17.0));   // (somebody really went)
	c = mix(c, page, sheet * taken);
	shine = page * 0.16 * sheet * taken;
	c = mix(c, vec3(0.20, 0.10, 0.04), in_it(sd_box(q + vec2(0.0, cell.y * 0.5 - 0.17), vec2(cell.x * 0.5 - 0.04, 0.09), 0.01), soft));
	return c;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	bool runs_x = abs(out_of.z) > 0.5;
	bool lies = abs(out_of.y) > 0.5;
	vec2 p = lies ? at.xz : vec2((runs_x ? at.x * sign(out_of.z) : -at.z * sign(out_of.x)), at.y);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c;
	vec3 shine = vec3(0.0);
	vec2 spot = abs(at.xz + out_of.xz * 0.3);
	bool inside = max(spot.x, spot.y) < 7.2 && at.y < 3.85;
	if (lies) {
		vec2 e = UV2 * 0.5 - abs(UV);
		if (out_of.y > 0.5 && at.y > 0.5) {   // what you stand on outside, and the desk
			c = at.y < 2.0 ? vec3(0.11, 0.055, 0.022) * (0.6 + 0.7 * n2(vec2(p.x * 2.0, p.y * 20.0)))
				: (at.y < 5.0 ? weave(p, px) : shirt.rgb * (0.45 + 0.4 * fbm(p)));
			shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
		} else if (out_of.y > 0.5) {          // the room's floor
			vec2 t = p / 1.0;
			float odd = mod(floor(t.x) + floor(t.y), 2.0);
			vec2 g = (0.5 - abs(fract(t) - 0.5)) * 1.0;
			c = mix(vec3(0.030, 0.050, 0.052), vec3(0.105, 0.090, 0.060), odd) * (0.6 + 0.7 * fbm(p * 1.3));
			c *= 0.5 + 0.5 * smoothstep(0.0, 0.02 + px, min(g.x, g.y));
		} else if (at.y < 1.5 || !inside) {   // above a vent
			c = cloth.rgb;
			shine = EDGE * 0.05;
		} else {                              // the lining of the jacket is the ceiling
			vec2 t = vec2(p.x + p.y, p.x - p.y) / 1.3;
			vec2 f = abs(fract(t) - 0.5);
			c = vec3(0.050, 0.135, 0.140) * (0.45 + 0.5 * smoothstep(0.0, 0.12, 0.5 - max(f.x, f.y)));
			shine = c * 0.10;
		}
	} else if (UV2.x < 1.05 && min(abs(at.x), abs(at.z)) < 1.6) {                // beside a vent
		c = cloth.rgb;
		float wide = max(length(dFdx(UV)), length(dFdy(UV))) * 0.75;
		shine = EDGE * (in_it(abs(UV2.x * 0.5 - abs(UV.x) - 0.10) - 0.045, wide) * 1.1 + 0.05);
	} else if (at.y > 4.19) {
		c = collar(vec2(p.x, at.y - 4.2), px);
		shine = c * 0.14 + EDGE * in_it(abs(7.2 - at.y - 0.10) - 0.045, px) * 1.1;
	} else if (at.y > 3.79) {
		c = weave(p, px);
		shine = EDGE * in_it(abs(4.2 - at.y - 0.10) - 0.045, px) * 1.1;
	} else {
		float gap = 9.0;
		if (runs_x ? at.z > 6.9 : at.x > 6.9) {   // the vents: in the south and the east wall
			gap = sd_box(p, vec2(1.5, 1.1), 0.0);
		}
		if (max(spot.x, spot.y) < 3.2) {       // the desk's sides
			c = vec3(0.12, 0.06, 0.024) * (0.5 + 0.8 * n2(vec2(p.x * 1.5, p.y * 22.0)));
			c *= 0.5 + 0.5 * smoothstep(0.0, 0.03, abs(fract(p.x / 1.3) - 0.5) * 1.3 - 0.02);
			shine = EDGE * in_it(abs(0.9 - at.y - 0.08) - 0.035, px) * 0.8;
		} else if (inside) {
			c = leaflets(p, px, shine);
		} else {
			c = jacket(p, px);
			shine = c * 0.16;
		}
		float frame = in_it(gap - 0.22, px);
		c = mix(c, cloth.rgb * 0.8, frame);
		shine = mix(shine, EDGE * in_it(abs(gap - 0.09) - 0.045, px) * 1.1, frame);
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.08;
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


void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.70, 1.30, st_hatch);
}
