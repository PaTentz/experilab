shader_type spatial;
// The lava baths' two long walls: a picture made of little tiles, the kind every bath house has. Theirs has a
// volcano, waves of lava, and the regulars.
#include "res://assets/shaders/city/city.gdshaderinc"
#include "res://assets/shaders/city/lava_light.gdshaderinc"

uniform float glow : hint_range(0.0, 2.0) = 0.40;
const float T = 0.16;                                              // one tile

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 picture(vec2 p, float other) {
	vec3 c = mix(vec3(0.75, 0.16, 0.22), vec3(0.015, 0.06, 0.12), smoothstep(2.4, 6.2, p.y + 0.35 * sin(p.x * 0.8)));
	float cloud = min(sd_line(p, vec2(-5.0, 5.4), vec2(-3.3, 5.4)), sd_line(p, vec2(-4.5, 5.9), vec2(-2.6, 5.9))) - 0.27;
	cloud = min(cloud, sd_line(p, vec2(2.6, 4.5), vec2(5.0, 4.5)) - 0.24);
	c = mix(c, vec3(0.80, 0.55, 0.40), step(cloud, 0.0));
	c = mix(c, vec3(0.95, 0.42, 0.06), step(length(p - vec2(3.2, 5.9)), 1.15));          // the moon
	float slope = p.y - (6.6 - abs(p.x + 0.6) * (0.85 + 0.05 * abs(p.x + 0.6)));
	if (slope < 0.0 && p.y < 6.15) {   // the volcano
		c = mix(vec3(0.03, 0.10, 0.16), vec3(0.015, 0.045, 0.09), step(0.0, p.x + 0.6));
		c = mix(c, vec3(0.82, 0.74, 0.58), step(4.9 + 0.35 * abs(fract(p.x * 1.3) - 0.5) * 2.0, p.y));
		float flow = abs(p.x + 0.6 + 0.35 * sin(p.y * 1.9)) - 0.16 - 0.10 * (6.2 - p.y) * 0.5;
		c = mix(c, vec3(1.0, 0.38, 0.03), step(flow, 0.0));
	}
	c = mix(c, vec3(1.0, 0.50, 0.05), step(length((p - vec2(-0.6 + 0.2 * sin(p.y * 3.0), 6.9)) * vec2(1.0, 0.6)), 0.45));
	// who's in: each wall its own guests
	for (int i = 0; i < 3; i++) {
		vec2 q = p - vec2(-3.6 + float(i) * 3.4, 1.0);
		float who = fract(0.36 + other * 0.43 + float(i) * 0.27);
		float d = somebody(q / 2.7, who, 3.0);
		vec3 skin = i == 0 ? vec3(0.14, 0.42, 0.14) : (i == 1 ? vec3(0.70, 0.62, 0.46) : vec3(0.40, 0.10, 0.36));
		c = mix(c, skin, step(d, 0.0));
		c = mix(c, vec3(0.02, 0.015, 0.02), step(abs(d - 0.02), 0.022));
	}
	if (p.y < 2.3 + 0.25 * sin(p.x * 2.1)) {   // waves like fish scales
		float row = floor(p.y / 0.45);
		for (int k = 1; k >= 0; k--) {
			vec2 s = vec2((fract(p.x / 1.3 + 0.5 * mod(row - float(k), 2.0)) - 0.5) * 1.3, p.y - (row - float(k)) * 0.45);
			float r = length(s);
			if (r < 0.66) {
				c = fract(r * 4.6) < 0.45 ? vec3(0.95, 0.36, 0.03) : vec3(0.34, 0.045, 0.05);
			}
		}
	}
	return c;
}

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float side = floor(COLOR.g * 10.0 + 0.5);
	vec3 c = vec3(0.09, 0.09, 0.10) * (0.6 + 0.8 * fbm(p));
	vec3 shine = vec3(0.0);
	float edge = min(UV2.x * 0.5 - abs(p.x), side > 3.5 ? UV2.y * 0.5 - abs(p.y) : min(p.y, UV2.y - p.y));
	if (side < 3.5 && UV2.x > 3.0) {
		vec2 id = floor(p / T);
		vec2 q = 0.5 * T - abs(fract(p / T) * T - 0.5 * T);
		float near = clamp(1.5 - px / T * 3.0, 0.0, 1.0);
		vec3 pic = picture((id + 0.5) * T, step(11.0, UV2.x));
		float a = h1(id);
		pic *= mix(1.0, 0.72 + 0.5 * a, near);
		float gone = step(0.62, fbm(id * 0.09 + 5.0)) * step(0.30, h1(id + 9.0));
		pic = mix(pic, vec3(0.06, 0.05, 0.045), gone);
		pic *= mix(0.88, 1.0 - 0.7 * in_it(min(q.x, q.y) - 0.006, px), near);
		float inside = in_it(0.28 - edge, px);
		c = mix(c, pic, inside);
		shine = pic * glow * inside;
	}
	shine += lava_light(at, 0.1, TIME) * 0.7;
	float d = side > 3.5 ? 1.0 : abs(UV2.y - p.y - 0.10) - 0.05;
	shine += vec3(0.04, 0.85, 0.50) * 1.4 * in_it(d, px);
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.15;
	EMISSION = shine;
}
