shader_type spatial;
// One of the nine tallest buildings in town: they add a floor every age, and nobody ever moved out. Cave, castle,
// steam, today, some day.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform float brightness : hint_range(0.0, 4.0) = 1.0;

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float grime = fbm(p * 0.8 + side * 9.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.8;
	if (side > 3.5) {   // white plates, with a light running between them
		vec2 f = abs(fract(p / 2.0) - 0.5) * 2.0;
		float gap = 1.0 - max(f.x, f.y);
		c = vec3(0.17, 0.19, 0.21) * (0.7 + 0.4 * grime) * (0.3 + 0.7 * smoothstep(0.0, 0.05 + px, gap));
		shine = vec3(0.03, 0.40, 0.50) * in_it(gap - 0.025, px) * smoothstep(0.75, 1.0, sin(p.x * 0.5 + p.y * 0.35 - TIME * 0.8));
	} else {
		float age = clamp(floor(p.y / 3.0), 0.0, 4.0);
		float y = p.y - age * 3.0;
		float i = floor(p.x / 3.2 + 0.5);
		vec2 q = vec2(p.x - i * 3.2, y - 1.35);
		float a = h1(vec2(i + side * 7.0, age + 2.0));
		float hole = 9.0;       // the window
		float frame = 0.10;
		vec3 frame_c;
		vec3 lamp;
		float beat = 0.35;
		if (age < 0.5) {   // rock, and what they thought was worth painting
			float lump = fbm(p * 1.3 + side * 4.0);
			c = mix(vec3(0.060, 0.050, 0.045), vec3(0.155, 0.115, 0.085), lump);
			c *= 0.45 + 0.55 * smoothstep(0.02, 0.10, abs(lump - 0.5));
			float edge = 0.16 * (n2(vec2(atan(q.y, q.x) * 2.0 + a * 9.0, a)) - 0.5);
			if (mod(i + side, 2.0) < 0.5) {
				hole = sd_arch(q + vec2(0.0, 1.35), 0.85, 1.9) + edge;
			} else {   // a hunt: a beast, and them after it
				vec2 b = q * vec2(1.0, 1.0) + vec2(0.35, -0.2);
				float beast = length(b * vec2(1.0, 1.9)) - 0.48;
				beast = min(beast, sd_line(b, vec2(-0.40, 0.10), vec2(-0.72, 0.34)) - 0.07);
				for (int k = 0; k < 5; k++) {
					float x = (float(k) - 2.0) * 0.17;
					beast = min(beast, sd_line(b, vec2(x, -0.1), vec2(x + 0.06 * sin(TIME * 3.0 + float(k) * 2.0), -0.58)) - 0.03);
				}
				vec2 m = q - vec2(0.85, -0.35);
				beast = min(beast, somebody(m / 0.75, 0.93, TIME * 0.3) * 0.75);
				beast = min(beast, sd_line(q, vec2(0.55, 0.35), vec2(1.15, 0.12)) - 0.02);
				float worn = smoothstep(0.30, 0.50, n2(p * 9.0));
				c = mix(c, vec3(0.42, 0.16, 0.03), in_it(beast, soft) * worn);
				shine += vec3(0.42, 0.16, 0.03) * 0.25 * in_it(beast, soft) * worn;
			}
			frame_c = vec3(0.035, 0.028, 0.025);
			lamp = vec3(1.0, 0.36, 0.06) * (0.75 + 0.35 * n2(vec2(TIME * 5.0, a * 40.0)));
		} else if (age < 1.5) {   // a castle
			float row = floor(y / 0.5);
			vec2 b = vec2(p.x / 1.1 + 0.5 * mod(row, 2.0), y / 0.5);
			vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(1.1, 0.5);
			c = vec3(0.115, 0.125, 0.145) * (0.55 + 0.7 * h1(floor(b) + side)) * (0.7 + 0.5 * grime);
			c *= 0.3 + 0.7 * smoothstep(0.0, 0.04 + px, min(f.x, f.y));
			if (mod(i + side, 2.0) < 0.5) {   // a flag with who they think they are
				float flag = max(abs(q.x) - 0.62, max(q.y - 1.05, -q.y - 0.75 - 0.35 * abs(q.x) / 0.62));
				vec3 cloth = (q.x * (mod(floor((q.y + 2.0) / 0.9), 2.0) - 0.5) > 0.0 ? PAINT[0] : PAINT[2]) * 0.75;
				cloth *= 0.75 + 0.25 * sin(q.x * 7.0 + TIME * 0.8 + q.y);
				vec2 s = q - vec2(0.0, 0.15);
				float snail = min(abs(length(s - vec2(0.08, 0.08)) - 0.20) - 0.06, sd_line(s, vec2(0.28, -0.20), vec2(-0.34, -0.20)) - 0.07);
				snail = min(snail, min(length(s - vec2(0.08, 0.08)) - 0.06, sd_line(s, vec2(-0.32, -0.18), vec2(-0.40, 0.16)) - 0.04));
				cloth = mix(cloth, vec3(0.55, 0.45, 0.20), in_it(snail, soft));
				c = mix(c * (1.0 - 0.5 * in_it(flag - 0.08, 0.10)), cloth, in_it(flag, soft));
			} else {
				hole = sd_arch(q + vec2(0.0, 0.85), 0.48, 1.85);
			}
			frame_c = vec3(0.20, 0.21, 0.23);
			lamp = vec3(1.0, 0.55, 0.14) * (0.85 + 0.2 * n2(vec2(TIME * 3.0, a * 40.0)));
		} else if (age < 2.5) {   // steam: bricks, pipes, round windows, wheels
			float row = floor(y / 0.20);
			vec2 b = vec2(p.x / 0.52 + 0.5 * mod(row, 2.0), y / 0.20);
			vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(0.52, 0.20);
			c = vec3(0.21, 0.085, 0.045) * (0.6 + 0.6 * h1(floor(b) + side * 3.0)) * (0.5 + 0.8 * grime);
			c = mix(c, c * 0.45, (1.0 - smoothstep(0.0, 0.02, min(f.x, f.y))) * clamp(1.0 - px * 9.0, 0.0, 1.0));
			hole = length(q) - 0.80;
			frame = 0.16;
			float pipe = min(abs(y - 2.72), abs(p.x - (i + (q.x > 0.0 ? 0.5 : -0.5)) * 3.2)) - 0.10;
			vec3 brass = vec3(0.34, 0.20, 0.05);
			c = mix(c, brass * (0.35 + 0.9 * smoothstep(0.0, -0.10, pipe)), in_it(pipe, soft));
			frame_c = brass;
			lamp = vec3(1.0, 0.42, 0.08);
		} else if (age < 3.5) {   // today: one telly each
			c = vec3(0.125, 0.130, 0.135) * (0.55 + 0.8 * grime);
			c *= 0.75 + 0.25 * smoothstep(0.0, 0.04, abs(fract(p.x / 1.6) - 0.5) * 1.6);
			hole = sd_box(q, vec2(1.05, 0.78), 0.03);
			frame = 0.07;
			frame_c = vec3(0.32, 0.33, 0.33);
			lamp = mix(vec3(0.10, 0.42, 0.85), vec3(0.30, 0.62, 0.62), n2(vec2(floor(TIME * 2.5 + a * 9.0), a * 50.0)));
			beat = 0.04;
		} else {   // some day
			float seam = min(abs(fract(p.x / 3.2) - 0.5) * 3.2, abs(y - 0.35));
			c = vec3(0.21, 0.23, 0.25) * (0.7 + 0.35 * grime) * (0.4 + 0.6 * smoothstep(0.0, 0.03 + px, seam));
			hole = sd_box(q, vec2(1.25, 0.62), 0.60);
			frame_c = vec3(0.05, 0.06, 0.07);
			lamp = vec3(0.05, 0.75, 0.62);
			shine += vec3(0.03, 0.45, 0.55) * in_it(abs(hole - 0.22) - 0.025, soft) * 0.8;
			beat = 0.9;
		}
		float is_frame = in_it(hole - frame, soft);
		c = mix(c, frame_c * (0.6 + 0.6 * grime), is_frame);
		float is_in = in_it(hole, soft);
		if (is_in > 0.0) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
			vec2 deep = q + behind(into, 0.45);
			vec3 seen = lamp * (0.18 + 0.65 * exp(-dot(deep - vec2(0.3, 0.25), deep - vec2(0.3, 0.25)) * 1.2));
			float tall = 1.35;
			vec2 w = (deep - vec2(0.45 * sin(TIME * 0.19 + a * 60.0), -1.0)) / tall;
			float who = somebody(w, fract(a * 13.0), TIME * beat) * tall;
			if (age > 3.5) {   // a square head with an aerial
				who = min(sd_box(w - vec2(0.0, 0.74), vec2(0.21, 0.15), 0.03), min(sd_box(w - vec2(0.0, 0.30), vec2(0.15, 0.26), 0.02), sd_line(w, vec2(0.0, 0.88), vec2(0.07 * sin(TIME * 2.0), 1.02)) - 0.015)) * tall;
			}
			seen *= 1.0 - 0.94 * in_it(who, max(soft, 0.02));
			if (age > 2.5 && age < 3.5) {   // the aerial on the telly, and the bars
				seen *= 1.0 - 0.9 * in_it(abs(q.x) - 0.035, soft);
			}
			shine = mix(shine, seen * brightness, is_in);
			c = mix(c, vec3(0.006), is_in);
			rough = mix(rough, 0.55, is_in);
		}
		if (age > 1.5 && age < 2.5) {   // the wheel in front of it, turning
			vec2 g = q - vec2(1.6 * (a < 0.5 ? 1.0 : -1.0), -0.55);
			float turn = atan(g.y, g.x) + TIME * (a < 0.5 ? 0.5 : -0.5);
			float wheel = max(length(g) - 0.52 - 0.07 * clamp(sin(turn * 11.0) * 3.0, -1.0, 1.0), 0.17 - length(g));
			c = mix(c, vec3(0.26, 0.15, 0.04) * (0.7 + 0.5 * grime), in_it(wheel, soft));
			shine *= 1.0 - in_it(wheel, soft);
		}
		// what one age laid on top of the last
		float joint = min(y, 3.0 - y);
		c *= 0.45 + 0.55 * smoothstep(0.0, 0.16, joint + (age > 3.5 && y > 1.5 ? 1.0 : 0.0));
		shine += c * 0.08;
	}
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.10;
	EMISSION = shine;
}
