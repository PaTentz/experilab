shader_type spatial;
// The hole itself: its sides (pipes, last year's city squashed flat and still at home, holes somebody lives in) and its
// floor (a string grid, a find in most squares). World-aligned.
#include "res://assets/shaders/city/dig.gdshaderinc"

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// what they found in a square (p: metres from its middle): how far, and its color
float find(vec2 p, float a, float px, out vec3 hue, out float dark) {
	float turn = a * 40.0;
	vec2 q = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * p;
	float k = floor(a * 9.0);
	hue = BONE * 0.62;
	dark = 99.0;
	if (k < 2.0) {          // a skull
		float e;
		float h;
		float d = skull_at(q / 0.75, e, h) * 0.75;
		dark = min(e, h) * 0.75;
		return d;
	}
	if (k < 3.0) {          // a television
		hue = vec3(0.16, 0.085, 0.035);
		dark = sd_box(q - vec2(-0.15, 0.0), vec2(0.55, 0.42), 0.14);
		return min(sd_box(q, vec2(0.95, 0.65), 0.10), min(sd_line(q, vec2(0.0, 0.6), vec2(0.5, 1.2)), sd_line(q, vec2(0.0, 0.6), vec2(-0.4, 1.25))) - 0.025);
	}
	if (k < 4.0) {          // a fork for a big mouth
		hue = vec3(0.17, 0.18, 0.17);
		float d = sd_line(q, vec2(0.0, -1.3), vec2(0.0, 0.2)) - 0.09;
		d = min(d, sd_box(q - vec2(0.0, 0.35), vec2(0.36, 0.14), 0.10));
		return min(d, max(abs(fract(q.x / 0.22 + 0.5) - 0.5) * 0.22 - 0.045, sd_box(q - vec2(0.0, 0.85), vec2(0.37, 0.45), 0.02)));
	}
	if (k < 5.0) {          // a hand, waving
		float d = sd_box(q - vec2(0.0, -0.3), vec2(0.34, 0.30), 0.15);
		for (int i = 0; i < 5; i++) {
			float f = float(i) - 2.0;
			d = min(d, bone(q, vec2(f * 0.16, 0.05 - abs(f) * 0.05), vec2(f * 0.34, 0.85 - abs(f) * 0.20), 0.085));
		}
		return d;
	}
	if (k < 6.0) {          // a key
		hue = vec3(0.24, 0.15, 0.03);
		float d = abs(length(q - vec2(0.0, 0.7)) - 0.30) - 0.09;
		d = min(d, sd_line(q, vec2(0.0, 0.4), vec2(0.0, -0.9)) - 0.07);
		return min(d, min(sd_box(q - vec2(0.18, -0.8), vec2(0.18, 0.06), 0.01), sd_box(q - vec2(0.14, -0.55), vec2(0.14, 0.06), 0.01)));
	}
	if (k < 8.0) {          // chalk round where somebody lay
		hue = vec3(0.34, 0.34, 0.30);
		return abs(somebody((q + vec2(0.0, 1.2)) / 2.4, fract(a * 23.0), 0.0) * 2.4) - 0.035;
	}
	return 99.0;            // (not dug yet)
}

void fragment() {
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.92;
	if (out_of.y > 0.5) {
		vec2 p = at.xz;
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		c = mix(vec3(0.070, 0.044, 0.028), vec3(0.115, 0.072, 0.036), fbm(p * 0.45)) * (0.55 + 0.75 * fbm(p * 1.8 + 4.0));
		if (at.y < -5.0) {
			vec2 cell = (p - vec2(28.0, -14.0)) / 4.0;
			vec2 id = floor(cell);
			vec2 q = (fract(cell) - 0.5) * 4.0;
			float a = h1(id + 61.0);
			float dug = sd_box(q, vec2(1.55), 0.25) + 0.25 * (n2(p * 1.6) - 0.5);
			c *= mix(1.0, 0.66, in_it(dug, 0.25));                            // dug a hand deep
			c *= 1.0 - 0.35 * in_it(abs(dug) - 0.06, 0.12);
			c *= 1.0 + 0.10 * sin((q.x + q.y) * 22.0 + 4.0 * n2(p * 2.0)) * in_it(dug, 0.2) * clamp(1.0 - px * 12.0, 0.0, 1.0);   // the brush
			vec3 hue;
			float dark;
			float d = find(q, a, px, hue, dark);
			float soft = max(px, 0.015);
			c *= 1.0 - 0.45 * smoothstep(0.22, 0.0, d);
			vec3 it = hue * (0.6 + 0.5 * smoothstep(0.0, 0.12, -d)) * (0.75 + 0.4 * fbm(p * 5.0));
			it = mix(it, vec3(0.012), in_it(dark, soft));
			c = mix(c, it, in_it(d, soft));
			vec2 s = 2.0 - abs(q);
			c = mix(c, vec3(0.30, 0.26, 0.18), in_it(min(s.x, s.y) - 0.018, px));   // string
			c = mix(c, vec3(0.34, 0.17, 0.04), in_it(length(s) - 0.11, px));        // a peg
		}
	} else {
		bool runs_x = abs(out_of.z) > 0.5;
		vec2 p = vec2(runs_x ? at.x * sign(out_of.z) : -at.z * sign(out_of.x), at.y);
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float soft = max(px, 0.02);
		float wall = (runs_x ? at.z : at.x) * 3.0;
		c = earth(p + vec2(wall, 0.0), px);
		shine = fungi(p + vec2(wall, 0.0), px) * smoothstep(-3.6, -4.0, p.y);
		// what runs under a street
		float bend = p.y + 1.42 + 0.06 * sin(p.x * 0.8);
		float pipe = abs(bend) - 0.19;
		float joint = abs(fract(p.x / 3.1) - 0.5) * 3.1;
		pipe = min(pipe, max(joint - 0.14, abs(bend) - 0.26));
		c *= 1.0 - 0.5 * smoothstep(0.25, 0.0, pipe);
		c = mix(c, mix(vec3(0.16, 0.070, 0.025), vec3(0.05, 0.10, 0.09), step(0.5, h1(vec2(floor(p.x / 3.1 + 0.5), wall)))) * (1.15 - 1.3 * abs(bend + 0.04) / 0.26) * (0.7 + 0.6 * fbm(p * 3.0)), in_it(pipe, soft));
		// last year's city
		float ground = -3.35 + 0.16 * sin(p.x * 0.35 + wall);
		float wide = 0.92;
		float i = floor(p.x / wide);
		float a = h1(vec2(i, wall + 3.0));
		float b = h1(vec2(i, wall + 8.0));
		vec2 q = vec2((fract(p.x / wide) - 0.5) * wide, p.y - ground);
		q.x += q.y * (b - 0.5) * 0.45;
		float high = 0.45 + 0.75 * a;
		float house = sd_box(q - vec2(0.0, high * 0.5), vec2(0.36, high * 0.5), 0.02);
		if (b < 0.4) {
			house = min(house, max(q.y - high - 0.30 + abs(q.x) * 0.8, high - 0.02 - q.y));
		} else if (b > 0.75) {
			house = min(house, sd_box(q - vec2(0.15, high + 0.14), vec2(0.06, 0.16), 0.0));
		}
		c *= 1.0 - 0.5 * smoothstep(0.14, 0.0, house);
		vec3 brick = a < 0.4 ? vec3(0.060, 0.045, 0.085) * vec3(0.8, 1.0, 1.0) : (a < 0.7 ? vec3(0.11, 0.045, 0.030) : vec3(0.035, 0.075, 0.075));
		float in_house = in_it(house, soft);
		c = mix(c, brick * (0.7 + 0.5 * n2(p * 9.0)), in_house);
		vec2 w = q / vec2(0.22, 0.26);
		vec2 wi = floor(w + vec2(0.5, 0.0));
		vec2 wq = (fract(w + vec2(0.5, 0.0)) - 0.5) * vec2(0.22, 0.26);
		float pane = max(sd_box(wq, vec2(0.065, 0.080), 0.01), max(abs(q.x) - 0.32, max(q.y - high + 0.04, 0.10 - q.y)));
		float lit = step(0.45, h1(wi + vec2(i * 7.0, wall))) * (0.75 + 0.25 * step(0.0, sin(TIME * (0.3 + b) + a * 50.0)));
		vec3 warm = b < 0.6 ? vec3(1.0, 0.52, 0.12) : (b < 0.85 ? vec3(0.10, 0.75, 0.80) : vec3(1.0, 0.20, 0.45));
		shine = mix(shine, warm * (0.10 + 0.85 * lit), in_it(pane, soft) * in_house);
		// somebody lives in some of the holes
		float room = 4.7;
		float r = floor(p.x / room);
		float who = h1(vec2(r, wall + 31.0));
		vec2 h = vec2((fract(p.x / room) - 0.5) * room + (who - 0.5) * 1.6, p.y + 5.05);
		float hole = length(h * vec2(0.62, 1.0)) - 0.52 - 0.16 * n2(h * 2.0 + who * 9.0);
		if (who > 0.42) {
			c *= 1.0 - 0.5 * smoothstep(0.35, 0.0, hole);
			float is_hole = in_it(hole, 0.06);
			c = mix(c, vec3(0.010, 0.008, 0.010), is_hole);
			shine *= 1.0 - is_hole;
			float blink = step(0.06, abs(fract(TIME * (0.11 + 0.1 * who) + who * 9.0) - 0.5));
			vec3 to_you = normalize(CAMERA_POSITION_WORLD - at);
			vec2 turn = vec2(dot(to_you, cross(vec3(0, 1, 0), out_of)), to_you.y) * 0.10;
			vec2 e = vec2(abs(h.x - turn.x) - 0.20 - 0.10 * fract(who * 5.0), h.y - 0.04 - turn.y);
			float ball = length(e * vec2(1.0, blink > 0.5 ? 1.0 : 9.0)) - 0.115;
			float pupil = length(e - turn * 0.5) - 0.045;
			vec3 eye = (fract(who * 7.0) < 0.5 ? vec3(0.85, 0.60, 0.12) : vec3(0.45, 0.75, 0.15)) * 0.75;
			shine += eye * in_it(ball, soft) * (1.0 - in_it(pupil, soft) * blink) * is_hole;
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.06;
	EMISSION = shine;
}
