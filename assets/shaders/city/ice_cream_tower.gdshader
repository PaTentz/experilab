shader_type spatial;
// One of the nine tallest buildings in town, until summer: four flavours running down over a wafer, sprinkles, and
// the tenants who didn't get out in time.
#include "res://assets/shaders/city/towers.gdshaderinc"

const vec3 FLAVOUR[4] = {vec3(0.46, 0.33, 0.15), vec3(0.50, 0.11, 0.24), vec3(0.15, 0.065, 0.035), vec3(0.10, 0.36, 0.34)};

// how low the flavour hangs there
float hangs(float x, float i, float side) {
	float n = n2(vec2(x * 1.15 + i * 17.0 + side * 31.0, i));
	return 4.0 + i * 2.75 + 0.25 * sin(x * 0.8 + i * 2.0) - n * n * 2.3 * (0.94 + 0.06 * sin(TIME * 0.7 + floor(x * 1.15) * 2.0 + i));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.02);
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.55;
	vec2 cell = vec2(0.52);
	float topping = 1.0;   // where sprinkles stick
	if (side > 3.5) {   // whipped, with a twist
		float r = length(p);
		float swirl = sin(r * 2.6 - atan(p.y, p.x) * 2.0);
		c = mix(vec3(0.08, 0.28, 0.27), vec3(0.16, 0.43, 0.40), 0.5 + 0.5 * swirl);
	} else {
		// the wafer: two ways of lines, deep between them
		vec2 w = vec2(p.x + p.y * 0.7, p.x - p.y * 0.7) / 1.3;
		vec2 f = 0.5 - abs(fract(w) - 0.5);
		float ridge = smoothstep(0.16, 0.05, min(f.x, f.y));
		c = mix(vec3(0.20, 0.095, 0.025), vec3(0.42, 0.22, 0.065), ridge) * (0.65 + 0.5 * fbm(p * 1.4 + side));
		topping = 0.0;
		for (int k = 0; k < 4; k++) {
			float i = float(k);
			float d = p.y - hangs(p.x, i, side);
			c *= 1.0 - 0.45 * smoothstep(-0.35, 0.0, d) * (1.0 - step(0.0, d));   // its shadow on what's under it
			float is_here = in_it(-d, soft);
			if (is_here > 0.0) {
				vec3 cream = FLAVOUR[k] * (0.75 + 0.40 * fbm(p * 1.1 + i * 9.0)) * (0.72 + 0.28 * smoothstep(0.0, 0.30, d));
				c = mix(c, cream, is_here);
				topping = mix(topping, step(0.15, d), is_here);
			}
		}
		// a bubble in the ice, and who's in it
		vec2 id = floor(vec2(p.x / 2.5 + 0.5 * mod(floor((p.y - 4.4) / 2.7), 2.0), (p.y - 4.4) / 2.7));
		vec2 q = (fract(vec2(p.x / 2.5 + 0.5 * mod(floor((p.y - 4.4) / 2.7), 2.0), (p.y - 4.4) / 2.7)) - 0.5) * vec2(2.5, 2.7);
		float a = h1(id + side * 11.0 + 3.0);
		if (a > 0.42 && p.y > 4.4 && abs(p.x) < UV2.x * 0.5 - 0.9) {
			float d = length(q * vec2(1.15, 0.85)) - 0.92;
			float is_in = in_it(d, 0.06);
			vec3 cold = mix(vec3(0.08, 0.55, 0.75), vec3(0.95, 0.30, 0.50), step(0.72, a));
			vec3 seen = cold * (0.16 + 0.42 * smoothstep(-0.9, 0.0, d) + 0.12 * n2(q * 5.0 + a * 9.0));
			vec2 lean = q - vec2(0.0, -0.78);
			lean = vec2(lean.x * cos(a * 9.0 * 0.06) - lean.y * 0.12 * sin(a * 50.0), lean.y);
			seen *= 1.0 - 0.92 * in_it(somebody(lean / 1.5, fract(a * 23.0), a * 30.0 + 0.04 * sin(TIME * 0.5 + a * 9.0)) * 1.5, soft);
			shine = seen * is_in * 0.9;
			c = mix(c, vec3(0.01, 0.02, 0.03), is_in);
			topping *= 1.0 - is_in;
		}
		rough = 0.5;
	}
	vec2 s = p / cell;
	vec2 sid = floor(s);
	float b = h1(sid + side * 5.0);
	vec2 q2 = (fract(s) - 0.5 - (h2(sid) - 0.5) * 0.4) * cell;
	float turn = b * 40.0;
	vec2 way = vec2(cos(turn), sin(turn)) * 0.085;
	float bit = in_it(sd_line(q2, -way, way) - 0.032, px) * step(0.55, b) * topping;
	c = mix(c, PAINT[int(fract(b * 31.0) * 4.99)] * 1.7, bit);
	shine += c * mix(0.13, 0.30, bit);
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
