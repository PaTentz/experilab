shader_type spatial;
// One of the nine tallest buildings in town, according to whoever drew it: crayon on cardboard, held up with tape.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 card : source_color = vec4(0.33, 0.215, 0.115, 1.0);

// wax catches on the card's grain
float wax(float d, vec2 p, float px) {
	return in_it(d, max(px, 0.02)) * mix(0.75, smoothstep(0.22, 0.52, n2(p * 17.0)), clamp(1.0 - px * 9.0, 0.0, 1.0));
}

float scribble(vec2 p, float turn, float thick, float px) {
	vec2 q = vec2(p.x * cos(turn) + p.y * sin(turn), p.y * cos(turn) - p.x * sin(turn));
	float y = q.y + 0.10 * sin(q.x * 2.3) + 0.05 * sin(q.x * 5.1);
	float line = abs(fract(y / 0.17) - 0.5) * 0.17 - thick;
	return mix(in_it(line, max(px, 0.02)), 0.62, clamp(px * 10.0, 0.0, 1.0)) * mix(0.8, smoothstep(0.15, 0.5, n2(p * 17.0)), clamp(1.0 - px * 9.0, 0.0, 1.0));
}

// a stick man, 1 high, waving
float stick(vec2 q, float t) {
	float d = abs(length(q - vec2(0.0, 0.83)) - 0.14);
	d = min(d, sd_line(q, vec2(0.0, 0.69), vec2(0.0, 0.32)));
	d = min(d, sd_line(q, vec2(0.0, 0.32), vec2(-0.16, 0.0)));
	d = min(d, sd_line(q, vec2(0.0, 0.32), vec2(0.16, 0.0)));
	d = min(d, sd_line(q, vec2(0.0, 0.58), vec2(-0.25, 0.45)));
	d = min(d, sd_line(q, vec2(0.0, 0.58), vec2(0.24, 0.66 + 0.14 * sin(t))));
	d = min(d, length(vec2(abs(q.x) - 0.05, q.y - 0.86)));
	vec2 m = q - vec2(0.0, 0.83);
	return min(d, max(abs(length(m) - 0.075), m.y + 0.02));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float again = floor(TIME * 3.5) * 5.3;   // drawn anew a few times a second, like a film made of drawings
	vec2 w = p + 0.09 * (vec2(n2(p * 1.4 + again), n2(p * 1.4 + again + 40.0)) - 0.5);
	float flute = 0.5 + 0.5 * sin(p.x * 34.0);
	vec3 c = card.rgb * (0.80 + 0.30 * fbm(p * 0.9 + side * 3.0)) * mix(1.0, 0.90 + 0.10 * flute, clamp(1.0 - px * 12.0, 0.0, 1.0));
	const float T = 0.045;
	vec3 ink = vec3(0.022, 0.020, 0.030);
	if (side > 3.5) {   // the lid: which way is up, and tape
		c *= 1.0 - 0.6 * in_it(abs(p.x) - 0.03, px);
		float tape = abs(p.x) - 0.45;
		c = mix(c, vec3(0.42, 0.34, 0.20), in_it(tape, px) * 0.45);
		vec2 q = w - vec2(0.0, -0.4);
		float arrow = min(sd_line(q, vec2(0.0, -2.2), vec2(0.0, 2.2)), min(sd_line(q, vec2(0.0, 2.2), vec2(-1.1, 1.0)), sd_line(q, vec2(0.0, 2.2), vec2(1.1, 1.0))));
		c = mix(c, PAINT[1], wax(arrow - 0.14, p, px));
	} else {
		float a = h1(vec2(side, 4.0));
		// the sky it was drawn under, and the grass
		c = mix(c, PAINT[4] * 1.3, scribble(w, 0.35, 0.045, px) * smoothstep(9.0, 11.0, p.y + 1.2 * n2(vec2(p.x, again))) * 0.9);
		float blade = floor(p.x * 3.0);
		float grass = abs(p.x * 3.0 - blade - 0.5 + 0.2 * sin(p.y * 4.0 + blade)) / 3.0 - T;
		c = mix(c, PAINT[3] * 1.1, wax(grass, p, px) * step(p.y, 0.55 + 0.35 * h1(vec2(blade, side))));
		// the sun has a face
		vec2 s = w - vec2(a < 0.5 ? 3.0 : -3.0, 12.8);
		float r = length(s);
		float ray = max(abs(r - 1.75) - 0.35, abs(fract(atan(s.y, s.x) / TAU * 11.0) - 0.5) * r * 0.57 - 0.05);
		c = mix(c, PAINT[2] * 1.6, max(scribble(w, -0.6, 0.06, px) * in_it(r - 1.15, px), wax(min(abs(r - 1.2) - 0.06, ray), p, px)));
		float smile = min(length(vec2(abs(s.x) - 0.38, s.y - 0.25)) - 0.10, max(abs(r - 0.62) - T, s.y + 0.15));
		c = mix(c, ink, wax(smile, p, px));
		// the house itself: crooked, with windows
		float lean = w.x - 0.10 * sin(w.y * 0.5 + side);
		float body = max(abs(lean) - 3.9, w.y - 10.4);
		vec3 wall = PAINT[int(mod(side + 1.0, 4.0))] * 1.35;
		c = mix(c, wall, scribble(w, 1.1 + side, 0.055, px) * in_it(body, px) * step(0.6, p.y));
		float lines = abs(body) - T;
		vec2 rf = vec2(abs(lean), w.y - 10.4);   // the roof
		float roof = max(-rf.y, (rf.y - 2.3 + rf.x * 0.523) * 0.886);
		c = mix(c, card.rgb, in_it(roof, px) * 0.75);
		c = mix(c, PAINT[int(mod(side + 2.0, 4.0))] * 1.3, scribble(w, 0.75, 0.06, px) * in_it(roof, px));
		lines = min(lines, sd_line(rf, vec2(4.4, 0.0), vec2(0.0, 2.3)) - T);
		lines = min(lines, sd_line(rf, vec2(0.0, 0.0), vec2(4.4, 0.0)) - T);
		vec2 id = vec2(floor(lean / 2.5 + 0.5), floor((w.y - 3.4) / 2.35));
		vec2 q = vec2(lean - id.x * 2.5, w.y - 3.4 - (id.y + 0.5) * 2.35);
		if (abs(id.x) < 1.5 && id.y > -0.5 && id.y < 2.5) {
			float b = h1(id + side * 9.0);
			float win = sd_box(q, vec2(0.85, 0.85), 0.05);
			c = mix(c, vec3(0.62, 0.42, 0.09), in_it(win, px) * 0.75);
			lines = min(lines, abs(win) - T);
			if (b < 0.62) {
				lines = min(lines, stick((q + vec2(0.0, 0.82)) / 1.45, TIME * 5.0 + b * 40.0) * 1.45 - T * 0.8);
			} else if (b < 0.80) {   // a cat. or a table
				vec2 k = q + vec2(0.0, 0.35);
				float cat = min(abs(length(k * vec2(0.75, 1.3)) - 0.32) * 0.9, abs(length(k - vec2(0.45, 0.45)) - 0.19));
				cat = min(cat, min(sd_line(vec2(abs(k.x) - 0.2, k.y), vec2(0.0, -0.2), vec2(0.0, -0.48)), sd_line(k, vec2(-0.42, 0.05), vec2(-0.62, 0.55 + 0.1 * sin(TIME * 3.0)))));
				lines = min(lines, cat - T * 0.8);
			} else {
				lines = min(lines, min(abs(q.x), abs(q.y)) - T + max(win, 0.0));
			}
		}
		// the door has a handle on both sides, to be safe
		vec2 d = vec2(lean, w.y - 1.55);
		float door = sd_box(d, vec2(0.85, 1.45), 0.1);
		c = mix(c, PAINT[2] * 1.2, scribble(w, 0.2, 0.06, px) * in_it(door, px));
		lines = min(lines, min(abs(door) - T, length(vec2(abs(d.x) - 0.55, d.y)) - 0.10));
		c = mix(c, ink, wax(lines, p, px));
		// tape over the corners
		vec2 t = vec2(UV2.x * 0.5 - abs(p.x), mod(p.y, 5.0) - 2.3 - 0.4 * sin(side + floor(p.y / 5.0)));
		float tape = max(t.x - 0.9, abs(t.y + t.x * 0.15) - 0.28);
		c = mix(c, vec3(0.46, 0.38, 0.24), in_it(tape, px) * 0.55);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.04;
	EMISSION = c * 0.24 + EDGE * top_line(p, UV2, side, px);
}
