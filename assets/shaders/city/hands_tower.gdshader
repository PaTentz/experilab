shader_type spatial;
// One of the nine tallest buildings in town, and taller every day: it's made of everybody who ever climbed it, each
// standing on the last, all of them still reaching.
#include "res://assets/shaders/city/towers.gdshaderinc"

const vec3 SKIN[6] = {vec3(0.06, 0.22, 0.23), vec3(0.34, 0.17, 0.10), vec3(0.20, 0.26, 0.05), vec3(0.30, 0.09, 0.19), vec3(0.11, 0.12, 0.28), vec3(0.36, 0.25, 0.11)};
const float WIDE = 1.30;
const float STEP = 1.45;

// its wrist at 0, reaching up: x = how far from it, y = how far from a fingernail
vec2 reaching(vec2 q, float a) {
	q.x -= 0.10 * sin(TIME * (0.5 + a) + a * 40.0) * max(q.y + 0.6, 0.0);
	float d = sd_line(q, vec2(0.0, 0.05), vec2((a - 0.5) * 0.5, -3.0)) - 0.17 - 0.05 * smoothstep(0.0, -1.5, q.y);
	d = melt(d, sd_box(q - vec2(0.0, 0.30), vec2(0.25, 0.26), 0.14), 0.10);
	float nail = 9.0;
	for (int k = 0; k < 4; k++) {
		float x = (float(k) - 1.5) * 0.145;
		float curl = 0.5 + 0.5 * sin(TIME * (0.8 + a) + float(k) * 0.8 + a * 30.0);
		vec2 tip = vec2(x * 1.75, 1.00 - abs(x) * 0.55 - 0.16 * curl);
		d = melt(d, sd_line(q, vec2(x, 0.48), tip) - 0.062, 0.05);
		nail = min(nail, length((q - tip - vec2(0.0, 0.01)) * vec2(1.0, 0.7)) - 0.036);
	}
	d = melt(d, sd_line(q, vec2(-0.16, 0.18), vec2(-0.45, 0.52)) - 0.07, 0.07);
	return vec2(d, nail);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.015);
	vec3 c = vec3(0.016, 0.010, 0.014);
	vec3 shine = vec3(0.0);
	if (side > 3.5) {   // the newest ones: palms, held flat for the next
		vec2 cell = vec2(1.6);
		vec2 q = (fract(p / cell) - 0.5) * cell;
		float a = h1(floor(p / cell) + 5.0);
		float turn = floor(a * 4.0) * TAU / 4.0 + (a - 0.5) * 0.5;
		q = vec2(q.x * cos(turn) - q.y * sin(turn), q.x * sin(turn) + q.y * cos(turn));
		vec2 d = reaching((q + vec2(0.0, 0.42)) / 1.1, a) * 1.1;
		c = mix(c, SKIN[int(fract(a * 9.0) * 5.99)] * (0.35 + 0.55 * smoothstep(0.0, -0.16, d.x)), in_it(d.x, soft));
	} else {
		float row = floor(p.y / STEP);
		for (int j = 1; j >= -1; j--) {   // the ones behind first
			float i = row + float(j);
			if (i < -0.5) {
				continue;
			}
			float x = p.x / WIDE + 0.5 * mod(i, 2.0);
			float a = h1(vec2(floor(x), i + side * 17.0));
			vec2 q = vec2((fract(x) - 0.5) * WIDE, p.y - i * STEP - 0.15 - 0.25 * (a - 0.5));
			vec2 m = a < 0.5 ? q : vec2(-q.x, q.y);   // left or right
			vec2 d = reaching(m, a);
			c *= 1.0 - 0.65 * in_it(d.x - 0.10, 0.22);   // its shadow on them
			float here = in_it(d.x, soft);
			if (here <= 0.0) {
				continue;
			}
			vec3 skin = SKIN[int(fract(a * 9.0) * 5.99)] * (0.40 + 0.75 * smoothstep(0.0, -0.17, d.x)) * (0.75 + 0.5 * n2(q * 4.0 + a * 30.0));
			skin *= 0.55 + 0.45 * smoothstep(-2.2, 0.2, q.y);
			skin = mix(skin, skin * 1.9 + 0.03, in_it(d.y, soft));
			float b = fract(a * 23.0);
			vec3 glow = vec3(0.0);
			if (b < 0.20) {         // a watch, still going
				vec2 w = q + vec2(0.0, 0.45);
				skin = mix(skin, vec3(0.05, 0.04, 0.03), in_it(abs(w.y) - 0.13, soft));
				glow = vec3(0.10, 0.75, 0.60) * in_it(length(w) - 0.13, soft) * (1.0 - in_it(sd_line(w, vec2(0.0), 0.10 * vec2(sin(TIME), cos(TIME))) - 0.015, soft));
			} else if (b < 0.42) {  // a sleeve
				skin = mix(skin, PAINT[int(b * 50.0) % 5] * (0.6 + 0.3 * sin(q.y * 14.0)), in_it(q.y + 0.45, soft));
			} else if (b < 0.52) {  // a ring
				glow = vec3(0.95, 0.55, 0.10) * 0.5 * in_it(sd_box(m - vec2(0.09, 0.60), vec2(0.075, 0.030), 0.01), soft);
			}
			c = mix(c, skin, here);
			shine = mix(shine, glow, here);
		}
		c *= 0.45 + 0.55 * smoothstep(0.0, 3.5, p.y);   // the first ones carry the most
	}
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.12;
	EMISSION = shine + c * 0.22 + EDGE * top_line(p, UV2, side, px);
}
