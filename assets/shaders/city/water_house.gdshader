shader_type spatial;
// The building full of water: iron and glass, and behind every pane a flooded room somebody lives in.
// The rooms are drawn by following your look through the pane, so they have depth as you run past.
#include "res://assets/shaders/city/city.gdshaderinc"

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
}
