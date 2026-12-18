shader_type spatial;
// The dig's smaller pieces: 0 = crates on top of each other (somebody's in there), 1 = the diggers' toilet, occupied,
// 2 = the planks down into the hole.
#include "res://assets/shaders/city/dig.gdshaderinc"

uniform int kind = 0;

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 wood(vec2 p, float board, float px) {
	float i = floor(p.y / board);
	vec3 c = mix(vec3(0.17, 0.092, 0.036), vec3(0.10, 0.052, 0.024), h1(vec2(i, 3.0))) * (0.5 + 0.8 * n2(vec2(p.x * 1.6 + i * 9.0, p.y * 24.0)));
	float gap = min(fract(p.y / board), 1.0 - fract(p.y / board)) * board;
	return c * (0.25 + 0.75 * smoothstep(0.0, 0.022 + px, gap));
}

void fragment() {
	vec2 p = UV;
	int side = int(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	vec3 c;
	vec3 shine = vec3(0.0);
	vec2 e = UV2 * 0.5 - abs(p);
	float rim = in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px);
	vec3 to_you = normalize(CAMERA_POSITION_WORLD - at);
	vec2 turn = vec2(dot(to_you, cross(vec3(0, 1, 0), out_of)), to_you.y);
	if (kind == 2) {
		c = side > 3 ? (UV2.x > UV2.y ? wood(p.yx, 0.55, px) : wood(p, 0.55, px)) : vec3(0.06, 0.034, 0.018);
		shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
	} else if (kind == 0) {
		if (side > 3) {
			c = wood(p, 0.30, px);
			shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
		} else {
			float tall = UV2.y / floor(UV2.y / 1.95);      // how high one crate is
			float i = floor(p.y / tall);
			float a = h1(vec2(i + at.y * 0.0, float(side) + UV2.y));
			float lean = (h1(vec2(i, UV2.y)) - 0.5) * 0.22;
			vec2 q = vec2(p.x - lean, (fract(p.y / tall) - 0.5) * tall);
			vec2 half_size = vec2(1.36, tall * 0.5 - 0.01);
			float box = sd_box(q, half_size, 0.01);
			c = wood(q + vec2(0.0, i * 3.0), 0.26, px);
			// a gap between two boards, and who's behind it
			float slit = sd_box(q - vec2(0.0, 0.13), vec2(1.0, 0.085), 0.01);
			if (a > 0.35) {
				vec3 dark = vec3(0.008);
				vec2 m = vec2(abs(q.x - 0.25 * sin(TIME * 0.4 + a * 30.0)) - 0.17, q.y - 0.13);
				float blink = step(0.05, abs(fract(TIME * 0.17 + a * 7.0) - 0.5));
				float ball = length(m * vec2(1.0, mix(8.0, 1.0, blink))) - 0.085;
				float pupil = length(m - turn * 0.05) - 0.034;
				vec3 eye = vec3(0.75, 0.62, 0.20) * in_it(ball, soft) * (1.0 - in_it(pupil, soft));
				float is_slit = in_it(slit, soft);
				c = mix(c, dark, is_slit);
				shine += eye * 0.8 * is_slit;
			}
			// the frame, nailed on
			float frame = -box - 0.16;
			float brace = abs((q.x * half_size.y * (a < 0.5 ? 1.0 : -1.0) - q.y * half_size.x)) / length(half_size) - 0.11;
			float is_frame = max(in_it(frame, soft), in_it(brace, soft) * step(0.75, a));
			vec3 f = vec3(0.21, 0.12, 0.050) * (0.55 + 0.6 * n2(vec2(q.x * 3.0, q.y * 3.0) + i)) * (1.0 - 0.8 * in_it(length(abs(q) - half_size + 0.08) - 0.028, soft));
			c = mix(c, f, is_frame);
			shine *= 1.0 - is_frame;
			c *= 1.0 - 0.45 * smoothstep(0.10, 0.0, abs(frame)) * (1.0 - is_frame);
			c = mix(vec3(0.010), c, in_it(box, soft));
			shine *= in_it(box, soft);
			shine = mix(shine, EDGE * 1.1, in_it(abs(UV2.y - p.y - 0.10) - 0.045, px));
		}
	} else {
		vec3 plastic = vec3(0.025, 0.21, 0.25);
		if (side > 3) {
			c = vec3(0.30, 0.31, 0.27) * (0.5 + 0.6 * fbm(p * 1.5));
			c *= 0.8 + 0.2 * smoothstep(0.0, 0.06, abs(fract(p.x / 0.8) - 0.5) * 0.8);
			shine = EDGE * rim * (side == 4 ? 1.1 : 0.0);
		} else {
			float shake = 0.025 * sin(TIME * 37.0) * step(0.80, n2(vec2(TIME * 0.8, float(side))));   // busy
			c = plastic * (0.65 + 0.45 * fbm(p * 0.8)) * (0.85 + 0.15 * smoothstep(0.0, 0.05, abs(fract(p.x / 0.5) - 0.5) * 0.5));
			vec2 q = p - vec2(shake, 0.0);
			float door = sd_box(q - vec2(0.0, 1.83), vec2(1.15, 1.58), 0.05);
			c = mix(c, vec3(0.35, 0.36, 0.31) * (0.5 + 0.5 * fbm(p * 1.2)), in_it(abs(p.y - 3.68) - 0.17, soft));
			c *= 1.0 - 0.7 * in_it(abs(door) - 0.025, soft);
			vec3 leaf = plastic * vec3(1.5, 1.35, 1.25) * (0.65 + 0.45 * fbm(q * 1.0 + 5.0));
			leaf *= 1.0 - 0.35 * in_it(abs(sd_box(q - vec2(0.0, 1.35), vec2(0.85, 0.75), 0.06)) - 0.02, soft);
			c = mix(c, leaf, in_it(door, soft));
			// under the door: light, and whose feet they are
			float gap = sd_box(q - vec2(0.0, 0.36), vec2(1.02, 0.17), 0.02);
			vec3 glow = vec3(0.95, 0.62, 0.20) * 0.75;
			for (int i = 0; i < 5; i++) {
				float x = (float(i) - 2.0) * 0.34 + 0.05 * sin(TIME * 2.0 + float(i) * 2.0);
				glow *= 1.0 - 0.95 * in_it(min(abs(q.x - x) - 0.05, length((q - vec2(x + 0.04, 0.22)) * vec2(0.8, 1.4)) - 0.11), soft);
			}
			float is_gap = in_it(gap, soft);
			c = mix(c, vec3(0.01), is_gap);
			shine = mix(shine, glow, is_gap);
			// the moon in the door, and an eye in the moon
			vec2 m = q - vec2(0.0, 2.75);
			float moon = max(length(m) - 0.36, -(length(m - vec2(0.17, 0.08)) - 0.28));
			vec3 in_moon = vec3(0.95, 0.62, 0.20) * 0.8;
			in_moon = mix(in_moon, vec3(0.01), in_it(length(m + vec2(0.21, 0.04) - turn * 0.05) - 0.075, soft));
			float is_moon = in_it(moon, soft);
			c = mix(c, vec3(0.01), is_moon);
			shine = mix(shine, in_moon, is_moon);
			float lock = length(q - vec2(0.88, 1.75)) - 0.12;
			c = mix(c, vec3(0.30, 0.28, 0.20), in_it(lock, soft));
			shine = mix(shine, vec3(1.0, 0.45, 0.05) * 0.8, in_it(max(lock + 0.04, q.y - 1.75), soft));
			shine = mix(shine + c * 0.10, EDGE * 1.1, in_it(abs(UV2.y - p.y - 0.10) - 0.045, px));
		}
	}
	ALBEDO = c;
	ROUGHNESS = kind == 1 ? 0.6 : 0.85;
	SPECULAR = kind == 1 ? 0.15 : 0.06;
	EMISSION = shine;
}
