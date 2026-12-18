shader_type spatial;
// What stands about between the tallest buildings in town: 0 = a carton of milk (it makes you grow), 1 = its crate,
// 2 = the posts where everybody measures themselves, 3 = the winners' stand, 4 = the carpet up to it.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform int kind = 0;

const vec3 GOLD = vec3(0.46, 0.27, 0.05);

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 1.2 + side * 8.0);
	vec3 c;
	float own = 0.12;   // how much it lights itself
	vec3 shine = vec3(0.0);
	float line = top_line(p, UV2, side, px);
	if (kind == 0) {
		vec3 white = vec3(0.36, 0.37, 0.35) * (0.6 + 0.45 * wear);
		vec3 blue = vec3(0.03, 0.15, 0.36) * (0.6 + 0.5 * wear);
		own = 0.16;
		if (side > 3.5) {   // the top, folded
			c = white * (0.5 + 0.5 * smoothstep(0.0, 0.08, abs(abs(p.x) - abs(p.y))));
			c = mix(c, blue, in_it(abs(p.y) - 0.5, soft));
			c = mix(c, vec3(0.42, 0.20, 0.03), in_it(length(p - vec2(0.0, 1.7)) - 0.75, soft));
		} else {
			float wave = p.y - 1.9 - 0.30 * sin(p.x * 1.6 + TIME * 0.4) - 0.12 * sin(p.x * 3.7 - TIME * 0.6);
			c = mix(white, blue, in_it(wave, soft));
			c = mix(c, blue, in_it(abs(p.y - 6.1) - 0.10, soft));
			if (side < 1.5) {   // whose milk it is
				vec2 q = p - vec2(0.0, 3.9);
				vec2 m = vec2(abs(q.x), q.y);
				float head = melt(sd_box(q, vec2(0.75, 0.85), 0.45), length((q - vec2(0.0, -0.75)) * vec2(0.75, 1.1)) - 0.60, 0.2);
				head = min(head, length((m - vec2(1.05, 0.55)) * vec2(0.6, 1.3)) - 0.25);
				head = min(head, sd_line(m, vec2(0.5, 0.8), vec2(0.75, 1.25)) - 0.09);
				c = mix(c, vec3(0.20, 0.115, 0.075), in_it(head, soft));
				c = mix(c, vec3(0.42, 0.21, 0.20), in_it(length((q - vec2(0.0, -0.80)) * vec2(0.8, 1.35)) - 0.48, soft));
				c = mix(c, vec3(0.05, 0.02, 0.02), in_it(length(m - vec2(0.24, -0.75)) - 0.09, soft));
				for (int k = 0; k < 3; k++) {   // (three eyes. it's a good farm)
					vec2 e = q - vec2((float(k) - 1.0) * 0.45, k == 1 ? 0.50 : 0.22);
					e.y *= mix(7.0, 1.0, step(0.05, abs(fract(TIME * 0.13 + float(k) * 0.09) - 0.5)));
					c = mix(c, vec3(0.45, 0.42, 0.30), in_it(length(e) - 0.17, soft));
					c = mix(c, vec3(0.015), in_it(length(e - vec2(0.05 * sin(TIME * 0.4), 0.0)) - 0.08, soft));
				}
			}
		}
	} else if (kind == 1) {
		vec2 cell = vec2(0.5, side > 3.5 ? 0.5 : 0.4);
		vec2 q = (fract(p / cell) - 0.5) * cell;
		vec2 e = UV2 * 0.5 - abs(side > 3.5 ? p : p - vec2(0.0, UV2.y * 0.5));
		float hole = max(sd_box(q, cell * 0.5 - 0.05, 0.05), 0.16 - min(e.x, e.y));
		c = mix(vec3(0.04, 0.20, 0.34) * (0.6 + 0.6 * wear), vec3(0.010, 0.014, 0.020), in_it(hole, soft) * 0.85);
	} else if (kind == 2) {
		if (side > 3.5) {
			c = boards(p, 0.4, vec3(0.34, 0.22, 0.10), px);
		} else {
			c = vec3(0.40, 0.29, 0.14) * (0.6 + 0.5 * n2(vec2(p.x * 9.0, p.y * 0.7 + side * 5.0)));
			float t = floor(p.y / 0.1 + 0.5);
			bool metre = mod(t, 10.0) < 0.5;
			float long = metre ? 0.62 : (mod(t, 5.0) < 0.5 ? 0.42 : 0.24);
			float tick = max(abs(p.y - t * 0.1) - (metre ? 0.018 : 0.010), p.x + 0.8 - long);
			c = mix(c, vec3(0.03, 0.02, 0.015), in_it(tick, soft) * clamp(1.3 - px * 12.0, 0.0, 1.0));
			float m = floor(p.y);   // the metres, though the count isn't straight
			if (m > 0.5) {
				float n = digit((p - vec2(0.05, m + 0.28)) / 0.17, int(mod(m * m + side, 10.0))) * 0.17;
				c = mix(c, vec3(0.03, 0.02, 0.015), in_it(n, soft));
			}
			float i = floor(p.y / 0.62);   // whoever stood here, and how tall they were
			float a = h1(vec2(i, side + 3.0));
			float y = (i + 0.2 + 0.6 * a) * 0.62;
			float mark = sd_line(p, vec2(0.10, y), vec2(0.70, y + 0.03 * (a - 0.5))) - 0.018;
			c = mix(c, PAINT[int(fract(a * 7.0) * 4.99)] * 1.3, in_it(mark, soft));
		}
	} else if (kind == 3) {
		if (side > 3.5) {
			c = vec3(0.17, 0.175, 0.17) * (0.5 + 0.6 * wear);
			float star = length(p) - 1.7 * (0.72 + 0.28 * cos(atan(p.x, p.y) * 5.0));
			float ring = abs(max(abs(p.x), abs(p.y)) - 2.8) - 0.10;
			c = mix(c, GOLD * (0.6 + 0.5 * wear), in_it(min(star, ring), soft));
		} else {
			float i = clamp(floor(p.x / 2.33 + 0.5), -1.0, 1.0);
			float high = i == 0.0 ? 4.5 : (i < 0.0 ? 3.7 : 3.0);
			vec2 q = p - vec2(i * 2.33, high - 1.75);
			c = vec3(0.045, 0.070, 0.085) * (0.6 + 0.7 * wear);
			float block = max(abs(q.x) - 1.12, p.y - high);
			c = mix(c, vec3(0.20, 0.205, 0.195) * (0.55 + 0.5 * wear), in_it(block, soft));
			c = mix(c, GOLD, in_it(abs(block + 0.12) - 0.05, soft));
			// first, first and first (there were talks)
			float one = min(sd_line(q, vec2(0.0, 0.85), vec2(0.0, -0.85)), min(sd_line(q, vec2(0.0, 0.85), vec2(-0.36, 0.50)), sd_line(q, vec2(-0.36, -0.85), vec2(0.36, -0.85)))) - 0.14;
			c = mix(c, GOLD, in_it(one, soft));
			shine = vec3(0.95, 0.52, 0.08) * 0.35 * in_it(one, soft);
		}
	} else if (side > 3.5) {
		vec2 q = UV2.x > UV2.y ? p.yx : p;
		float from_edge = min(UV2.x, UV2.y) * 0.5 - abs(q.x);
		c = vec3(0.025, 0.17, 0.17) * (0.55 + 0.6 * n2(q * vec2(14.0, 5.0)));
		float d = abs(fract(q.y / 1.2) - 0.5) * 1.2 + abs(q.x) - 0.42;
		c = mix(c, GOLD * (0.7 + 0.3 * wear), in_it(min(abs(d) - 0.05, abs(from_edge - 0.36) - 0.07), soft));
	} else {
		c = vec3(0.07, 0.045, 0.025);
		line = 0.0;
	}
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.08;
	EMISSION = shine + c * own + EDGE * line;
}
