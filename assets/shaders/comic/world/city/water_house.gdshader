// Written by tools/comic/writer from res://assets/shaders/city/water_house.gdshader: don't change it here. (made from: 41695218c9a7533dcf348923adae6de4)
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

// The building full of water: iron and glass, and behind every pane a flooded room somebody lives in.
// The rooms are drawn by following your look through the pane, so they have depth as you run past.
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


uniform vec2 pane = vec2(4.0, 3.75);                                  // one room's front, metres
uniform float room_depth : hint_range(1.0, 10.0) = 4.5;
uniform vec4 water : source_color = vec4(0.0, 0.16, 0.19, 1.0);       // what far things fade into
uniform vec4 iron : source_color = vec4(0.045, 0.05, 0.05, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 0.95;

const vec3 LAMP[4] = {vec3(0.10, 0.85, 0.62), vec3(0.95, 0.62, 0.18), vec3(0.10, 0.62, 0.95), vec3(0.38, 0.85, 0.16)};

// One who lives here, swimming: p in metres from the middle of them, about 2 long. x = how far from them, y = from their eye.
vec2 swimmer(vec2 p, float t) {
	float wag = sin(p.x * 3.0 - t * 5.0) * 0.10 * smoothstep(0.1, -0.9, p.x);
	p.y -= wag;
	float body = length(p * vec2(0.62, 1.35)) - 0.30;
	float head = length(p - vec2(0.55, 0.08)) - 0.24;
	float d = melt(body, head, 0.15);
	float kick = sin(t * 5.0) * 0.16;
	d = melt(d, sd_line(p, vec2(-0.40, 0.0), vec2(-0.82, kick)) - 0.05, 0.10);
	d = melt(d, sd_line(p, vec2(-0.40, 0.0), vec2(-0.82, -kick)) - 0.05, 0.10);
	d = min(d, sd_line(p, vec2(-0.82, kick), vec2(-1.02, kick + 0.12)) - 0.055);   // (flippers, or feet)
	d = min(d, sd_line(p, vec2(-0.82, -kick), vec2(-1.02, -kick - 0.12)) - 0.055);
	float stroke = t * 2.5;
	d = melt(d, sd_line(p, vec2(0.15, 0.02), vec2(0.35, 0.02) + vec2(0.34 * cos(stroke), 0.36 * sin(stroke))) - 0.045, 0.08);
	return vec2(d, length(p - vec2(0.62, 0.14)));
}

// What stands in a room, flat, seen from the front: rgb = its color, a = is it there; glow = its own light.
vec4 things(vec2 p, float kind, float t, float px, out vec3 glow) {
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	if (kind < 1.0) {   // the kitchen: a fridge, its door open
		float body = sd_box(p - vec2(1.15, 0.95), vec2(0.45, 0.95), 0.10);
		c = mix(c, vec4(0.65, 0.62, 0.50, 1.0), in_it(body, px));
		float inside = sd_box(p - vec2(1.15, 1.15), vec2(0.36, 0.62), 0.04);
		float shelf = abs(fract(p.y * 2.6) - 0.5) / 2.6;
		float food = in_it(length(vec2(fract(p.x * 4.0) - 0.5, fract(p.y * 2.6) - 0.25) / vec2(4.0, 2.6)) - 0.07, px);
		glow = vec3(1.0, 0.85, 0.5) * in_it(inside, px) * (1.1 - 0.8 * food) * (0.45 + smoothstep(0.0, 0.05, shelf));
		float table = min(sd_box(p - vec2(-0.75, 0.75), vec2(0.65, 0.05), 0.02), sd_box(p - vec2(-0.75, 0.37), vec2(0.06, 0.37), 0.02));
		c = mix(c, vec4(0.42, 0.20, 0.10, 1.0), in_it(table, px));
	} else if (kind < 2.0) {   // the sofa, and something on television
		float sofa = min(sd_box(p - vec2(-0.6, 0.35), vec2(1.0, 0.30), 0.14), sd_box(p - vec2(-0.6, 0.75), vec2(0.9, 0.32), 0.18));
		c = mix(c, vec4(0.75, 0.32, 0.12, 1.0), in_it(sofa, px));
		float set = sd_box(p - vec2(1.2, 1.0), vec2(0.42, 0.32), 0.08);
		c = mix(c, vec4(0.05, 0.05, 0.05, 1.0), in_it(set, px));
		glow = mix(vec3(0.2, 0.7, 1.0), vec3(0.3, 1.0, 0.6), n2(vec2(t * 1.5, 3.0))) * in_it(set + 0.07, px) * (0.6 + 0.6 * n2(vec2(t * 5.0, floor(p.y * 14.0))));
	} else if (kind < 3.0) {   // a bathtub. In here. Full of air.
		float tub = max(sd_box(p - vec2(0.0, 0.62), vec2(1.1, 0.48), 0.40), p.y - 0.88);
		c = mix(c, vec4(0.78, 0.76, 0.68, 1.0), in_it(tub, px));
		float foot = min(length(p - vec2(-0.75, 0.10)), length(p - vec2(0.75, 0.10))) - 0.10;
		c = mix(c, vec4(0.7, 0.5, 0.15, 1.0), in_it(foot, px));
		float air = max(length((p - vec2(0.0, 0.86)) * vec2(0.50, 1.6)) - 0.45, 0.88 - p.y);
		glow = vec3(0.75, 1.0, 0.95) * in_it(abs(air) - 0.02, px) * 0.8;
	} else if (kind < 4.0) {   // the pet: somebody like you, in a bowl of air
		float stand = sd_box(p - vec2(0.0, 0.40), vec2(0.45, 0.40), 0.03);
		c = mix(c, vec4(0.35, 0.18, 0.10, 1.0), in_it(stand, px));
		vec2 q = p - vec2(0.0, 1.32);
		float bowl = max(length(q) - 0.55, q.y - 0.42);
		glow = vec3(1.0, 0.85, 0.55) * in_it(bowl, px) * 0.35 + vec3(0.8, 1.0, 1.0) * in_it(abs(bowl) - 0.018, px) * 0.8;
		float man = somebody((q + vec2(0.18 * sin(t * 0.7), 0.46)) / 0.72, 0.05, t * 0.6) * 0.72;
		float there = in_it(man, px);
		c = mix(c, vec4(0.55, 0.30, 0.20, 1.0), there);
		glow *= 1.0 - there;
	} else {   // the laundry: a wall of machines, skins going round
		vec2 cell = vec2(1.15, 1.20);
		vec2 q = vec2(mod(p.x + cell.x * 0.5, cell.x) - cell.x * 0.5, mod(p.y, cell.y) - cell.y * 0.5);
		vec2 id = floor(vec2((p.x + cell.x * 0.5) / cell.x, p.y / cell.y));
		float high = step(p.y, cell.y * 2.0);
		float box = sd_box(q, cell * 0.47, 0.06);
		c = mix(c, vec4(0.40, 0.46, 0.43, 1.0), in_it(box, px) * high);
		float door = length(q - vec2(0.0, -0.06)) - 0.36;
		c = mix(c, vec4(0.12, 0.13, 0.13, 1.0), in_it(door, px) * high);
		float turn = t * (2.0 + 2.0 * h1(id)) + h1(id) * 9.0;
		vec2 r = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (q - vec2(0.0, -0.06));
		float skin = in_it(sd_line(r, vec2(-0.16, -0.10), vec2(0.17, 0.02)) - 0.10 - 0.04 * sin(r.x * 22.0), px) * in_it(door + 0.06, px);
		glow = (vec3(0.10, 0.6, 0.5) * 0.22 * (1.0 - skin) + vec3(0.95, 0.52, 0.40) * 0.75 * skin) * in_it(door + 0.05, px) * high;
		glow += vec3(0.4, 1.0, 0.5) * in_it(length(q - vec2(0.36, 0.45)) - 0.03, px) * high;
	}
	return c;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), -dot(look, NORMAL));
	vec3 shine = vec3(0.0);
	float bars;
	if (COLOR.g > 0.35) {   // the roof: the water's top, under panes
		vec2 cell = vec2(4.0);
		vec2 q = (fract(p / cell) - 0.5) * cell;
		bars = min(cell.x * 0.5 - abs(q.x), cell.y * 0.5 - abs(q.y));
		vec2 deep = p + into.xy / max(into.z, 0.15) * 0.9;
		float w = abs(n2(deep * 1.3 + TIME * 0.35) - n2(deep * 1.5 - TIME * 0.3 + 9.0));
		float w2 = abs(n2(deep * 3.1 - TIME * 0.4) - n2(deep * 2.9 + TIME * 0.5 + 4.0));
		float net = smoothstep(0.22, 0.0, w) * 0.7 + smoothstep(0.18, 0.0, w2) * 0.3;
		float round_it = TIME * 0.25;
		vec2 s = deep - vec2(cos(round_it), sin(round_it)) * 4.2;
		s = vec2(dot(s, vec2(-sin(round_it), cos(round_it))), dot(s, vec2(cos(round_it), sin(round_it))));
		float there = in_it(swimmer(s / 1.4, TIME).x * 1.4, max(px, 0.12));
		shine = (vec3(0.0, 0.17, 0.19) + vec3(0.10, 0.75, 0.62) * net * 0.55) * brightness * (1.0 - 0.75 * there);
	} else {
		vec2 at = vec2(p.x + UV2.x * 0.5, p.y) / pane;
		vec2 id = floor(at) + vec2(0.0, 30.0 * COLOR.g);
		vec2 q = fract(at) * pane;
		vec2 m = vec2(q.x - pane.x * 0.5, q.y);
		bars = min(min(q.x, pane.x - q.x), min(q.y, pane.y - q.y));
		float a = h1(id + 5.0);
		float b = h1(id + 23.0);
		vec3 lamp = LAMP[int(a * 3.99)];
		vec3 at3;
		float side;
		float far = room_hit(q, into, vec3(pane, room_depth), at3, side);
		float paper = step(0.5, fract(side > 1.5 ? at3.x * 1.2 : at3.z * 1.2));
		vec3 wall = mix(lamp.gbr, vec3(0.4, 0.45, 0.42), 0.6) * (0.62 + 0.18 * paper) * (0.7 + 0.4 * n2(at3.xy * 2.0 + at3.z));
		if (side > 0.5 && side < 1.5) {
			vec2 tile = step(vec2(0.5), fract(at3.xz * 0.9));
			wall = at3.y < 1.0 ? mix(vec3(0.16, 0.22, 0.20), vec3(0.50, 0.55, 0.48), abs(tile.x - tile.y)) : vec3(0.35, 0.40, 0.38);
		}
		float net = smoothstep(0.20, 0.0, abs(n2(at3.xz * 1.6 + at3.y + TIME * 0.4) - n2(at3.xz * 1.9 - at3.y - TIME * 0.35 + 5.0)));
		float hang = length(at3 - vec3(pane.x * 0.5, pane.y - 0.5, room_depth * 0.45));
		vec3 room = wall * lamp * (0.05 + 1.15 * exp(-hang * 0.80) + 0.22 * net);
		// what stands against the back
		float z1 = room_depth * 0.72;
		float px1 = px * (1.0 + z1 / max(into.z, 0.2) / max(length(VERTEX), 1.0));
		float kind = floor(at.y) < 0.5 ? 4.5 : b * 3.99;   // (street level is the laundry)
		if (far * into.z > z1) {
			vec2 t1 = m + into.xy / max(into.z, 0.02) * z1;
			if (abs(t1.x) < pane.x * 0.5 && t1.y > 0.0 && t1.y < pane.y) {
				vec3 glow;
				vec4 thing = things(t1, kind, TIME + a * 50.0, px1, glow);
				room = mix(room, thing.rgb * lamp * (0.55 + 0.3 * net), thing.a) + glow;
				far = mix(far, z1 / max(into.z, 0.02), max(thing.a, 0.5 * step(0.05, glow.g)));
			}
		}
		room = mix(water.rgb * (0.12 + 0.55 * lamp), room, exp(-far * 0.20));
		// who lives there, swimming to the fridge and back
		float z2 = room_depth * (0.30 + 0.16 * sin(TIME * 0.31 + a * 9.0));
		if (far * into.z > z2 && a > 0.18) {
			float trip = TIME * 0.35 + a * 30.0;
			vec2 here = vec2(sin(trip) * 1.15, 1.75 + 0.45 * sin(trip * 1.7 + b * 6.0));
			float way = cos(trip) > 0.0 ? 1.0 : -1.0;
			vec2 s = (m + into.xy / max(into.z, 0.02) * z2 - here) * vec2(way, 1.0);
			vec2 sw = swimmer(s, TIME * 1.1 + a * 20.0);
			float there = in_it(sw.x, px1);
			vec3 hide = mix(vec3(0.20, 0.50, 0.30), vec3(0.75, 0.45, 0.15), step(0.5, b));
			vec3 body = hide * lamp * (0.40 + 0.9 * smoothstep(0.0, -0.22, sw.x) * (0.6 + 0.4 * sin(s.x * 24.0)) + 0.4 * net);
			body = mix(body, vec3(0.9, 0.95, 0.7), in_it(sw.y - 0.085, px1));
			body = mix(body, vec3(0.01), in_it(length(s - vec2(0.645, 0.14)) - 0.04, px1));
			room = mix(room, mix(water.rgb * lamp, body, 0.92), there);
		}
		for (int i = 0; i < 3; i++) {   // bubbles
			float k = float(i);
			float up = fract(TIME * (0.12 + 0.05 * k) + a + k * 0.37);
			vec2 bub = m + into.xy / max(into.z, 0.02) * (0.6 + k * 0.7) - vec2((fract(a * 7.0 + k * 0.41) - 0.5) * 3.0 + 0.1 * sin(up * 25.0), up * 5.0 - 0.5);
			float r = 0.05 + 0.03 * k;
			room += vec3(0.7, 1.0, 0.95) * (in_it(abs(length(bub) - r) - 0.010, px) * 0.6 + in_it(length(bub - vec2(-0.3, 0.3) * r) - r * 0.2, px));
		}
		shine = room * brightness;
		float green = smoothstep(0.35, 0.0, q.y - 0.25 * n2(vec2(p.x * 3.0, id.y))) * smoothstep(0.3, 0.7, n2(p * vec2(9.0, 2.0)));   // algae along the bottom
		shine = mix(shine, vec3(0.03, 0.09, 0.02), green * 0.75);
		bars = min(bars, UV2.y - p.y - 0.05);
		bars = min(bars, UV2.x * 0.5 - abs(p.x) - 0.12);
	}
	float bar = in_it(bars - 0.13, px);
	float rust = fbm(p * 3.0);
	vec3 metal = mix(iron.rgb, vec3(0.24, 0.09, 0.03), smoothstep(0.45, 0.75, rust) * 0.8) * (0.7 + 0.6 * rust);
	vec2 rivets = fract(p / 0.5) - 0.5;
	metal *= 1.0 + 0.9 * in_it(length(rivets * 0.5) - 0.028, px) * step(bars, 0.1);
	float edge = smoothstep(0.20, 0.13, bars) * (1.0 - bar);
	shine *= (1.0 - bar) * (1.0 - 0.5 * edge);
	ALBEDO = mix(vec3(0.01, 0.02, 0.02), metal, bar);
	METALLIC = 0.6 * bar;
	ROUGHNESS = mix(0.06, 0.55, bar);
	SPECULAR = 0.5;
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
