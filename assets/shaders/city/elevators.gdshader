shader_type spatial;
// A building with elevators and no floors. Every shaft has a cabin that goes up, waits, goes down; everybody
// lives in one. Its roof: the wheels that pull them.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 iron : source_color = vec4(0.075, 0.080, 0.095, 1.0);
uniform vec4 brass : source_color = vec4(0.42, 0.22, 0.045, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const float SHAFT = 2.2;   // as wide as one is
const vec3 BULB[4] = {vec3(1.0, 0.50, 0.10), vec3(0.05, 0.80, 0.62), vec3(1.0, 0.18, 0.42), vec3(0.55, 0.85, 0.10)};

// where a cabin's floor is now; going = +1 up, -1 down, 0 waiting
float cabin_at(float a, float b, float high, out float going) {
	float t = TIME * (0.035 + 0.05 * a) + b * 10.0;
	float k = fract(t) * 2.0;
	float part = k < 1.0 ? k : 2.0 - k;
	float s = smoothstep(0.12, 0.88, part);
	going = part > 0.12 && part < 0.88 ? (k < 1.0 ? 1.0 : -1.0) : 0.0;
	return mix(0.5, high, s);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float wear = fbm(p * 1.3 + side * 5.0);
	vec3 c = iron.rgb * (0.55 + 0.9 * wear);
	vec3 shine = vec3(0.0);
	float rough = 0.6;
	float metal = 0.35;
	if (side > 3.5) {   // the wheels
		vec2 id = floor(p / 4.0);
		vec2 q = (fract(p / 4.0) - 0.5) * 4.0;
		float a = h1(id + 9.0);
		float r = length(q);
		float turn = atan(q.y, q.x) + TIME * (0.3 + 0.5 * a) * (a > 0.5 ? 1.0 : -1.0);
		float spoke = abs(fract(turn / TAU * 6.0) - 0.5) * TAU / 6.0 * r - 0.08;
		float wheel = min(abs(r - 1.45) - 0.16, max(min(spoke, r - 0.34), r - 1.45));
		float w = in_it(wheel, px);
		c *= 0.55 + 0.45 * smoothstep(0.0, 0.05 + px, 2.0 - max(abs(q.x), abs(q.y)));
		c = mix(c * mix(0.35, 1.0, smoothstep(1.6, 1.75, r)), brass.rgb * (0.5 + 0.7 * wear), w);
		shine = BULB[int(a * 3.99)] * exp(-abs(r - 0.8) * 5.0) * (1.0 - w) * 0.10 * brightness;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		c = mix(c, iron.rgb, in_it(edge - 0.28, px));
		shine = mix(shine, BULB[1] * in_it(abs(edge - 0.10) - 0.045, px) * 1.1, in_it(edge - 0.28, px));
	} else {
		float high = UV2.y - 3.9;
		float n = floor(p.x / SHAFT + 0.5);
		float x = p.x - n * SHAFT;
		float frame = max(abs(x) - 0.93, max(0.45 - p.y, p.y - UV2.y + 0.9));
		float a = h1(vec2(n, side) + 3.0);
		float b = h1(vec2(n, side) + 15.0);
		float going;
		float y = cabin_at(a, b, high, going);
		float inside = in_it(frame, px);
		if (frame < px && abs(p.x) < 7.7) {
			vec3 bulb = BULB[int(fract(a * 7.3) * 3.99)];
			vec2 q = vec2(x, p.y - y);
			// the shaft: dark, a ladder nobody uses, the rope and its weight going the other way
			float rungs = max(abs(x) - 0.34, abs(fract(p.y / 0.4) - 0.5) * 0.4 - 0.025);
			vec3 hole = vec3(0.012, 0.013, 0.017) * (1.0 + 2.0 * in_it(rungs, px));
			float rope = max(abs(abs(x) - 0.08) - 0.02, y + 2.4 - p.y);
			hole = mix(hole, vec3(0.10, 0.09, 0.07), in_it(rope, px));
			float weight = sd_box(vec2(x - 0.66, p.y - (high + 1.6 - y)), vec2(0.13, 0.6), 0.02);
			hole = mix(hole, brass.rgb * 0.35, in_it(weight, px));
			vec3 lit = bulb * 0.22 * exp(-max(abs(q.y - 1.2) - 1.2, 0.0) * 1.1);   // its light in the shaft
			float cabin = sd_box(q - vec2(0.0, 1.2), vec2(0.84, 1.2), 0.08);
			float room = sd_box(q - vec2(0.0, 1.16), vec2(0.72, 1.02), 0.04);
			vec3 wall = bulb * (0.30 + 0.85 * exp(-length(q - vec2(0.0, 2.1)) * 1.1)) * (0.80 + 0.2 * step(0.5, fract(x / 0.24)));
			float tall = 1.2 + 0.55 * b;
			float who = somebody((q - vec2(0.12 * sin(TIME * 0.3 + a * 9.0), 0.16)) / tall, fract(a * 11.0), TIME * 0.35) * tall;
			wall *= 1.0 - 0.94 * in_it(who, max(px, 0.02));
			float pic = sd_box(q - vec2(0.40 * (a > 0.5 ? 1.0 : -1.0), 1.5), vec2(0.17, 0.22), 0.01);   // (home is home)
			wall = mix(wall, bulb.zxy * 0.5, in_it(pic, px) * (1.0 - in_it(who, px)));
			c = mix(hole, mix(brass.rgb * 0.8, vec3(0.0), in_it(room, px)), in_it(cabin, px));
			shine = mix(lit, wall * in_it(room, px), in_it(cabin, px)) * brightness;
			metal = 0.0;
			rough = 0.6;
		} else {
			// between them: riveted iron, and over each one which way it goes
			float rivet = length(vec2(abs(x) - 1.01, (fract(p.y / 0.5) - 0.5) * 0.5)) - 0.035;
			c = mix(c, iron.rgb * 2.4, in_it(rivet, px));
			vec2 s = vec2(x, p.y - UV2.y + 0.52);
			float up = max(abs(s.x + 0.30) - 0.16 + (s.y + 0.10) * 0.8, -s.y - 0.10);
			float down = max(abs(s.x - 0.30) - 0.16 + (0.10 - s.y) * 0.8, s.y - 0.10);
			float near = step(abs(p.x), 7.7);
			shine = (BULB[1] * in_it(up, px) * (going > 0.5 ? 1.5 : 0.10) + BULB[0] * in_it(down, px) * (going < -0.5 ? 1.5 : 0.10)) * near * brightness;
		}
		c = mix(c, brass.rgb * (0.4 + 0.7 * wear), in_it(abs(frame) - 0.05, px) * step(abs(p.x), 7.8) * 0.9);
		shine += BULB[1] * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
