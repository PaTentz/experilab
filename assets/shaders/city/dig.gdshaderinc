// What the museum in the dig shares: the earth it's dug in, bones, skulls, what grows down there.
#include "res://assets/shaders/city/city.gdshaderinc"

const vec3 EDGE = vec3(0.04, 0.90, 0.50);
const vec3 BONE = vec3(0.56, 0.48, 0.31);

// the ground, cut through: layers, stones
vec3 earth(vec2 p, float px) {
	float s = (p.y + 0.45 * sin(p.x * 0.17 + 1.0) + 1.1 * (n2(vec2(p.x * 0.22, p.y * 0.3)) - 0.5)) / 1.15;
	float a = h1(vec2(floor(s), 7.0));
	vec3 c = a < 0.22 ? vec3(0.085, 0.046, 0.028) : (a < 0.45 ? vec3(0.130, 0.066, 0.026) : (a < 0.65 ? vec3(0.036, 0.052, 0.054)
		: (a < 0.85 ? vec3(0.150, 0.092, 0.040) : vec3(0.060, 0.034, 0.040))));
	c *= 0.5 + 0.9 * fbm(p * vec2(0.9, 1.7));
	c *= 1.0 - 0.45 * smoothstep(0.10 + px, 0.0, fract(s));
	vec2 cell = p / 0.62;
	vec2 id = floor(cell);
	vec2 q = (fract(cell) - 0.5 - (h2(id) - 0.5) * 0.4) * 0.62;
	float stone = length(q * vec2(0.8, 1.25)) - 0.05 - 0.13 * h1(id + 5.0);
	c = mix(c, c * 1.5 + vec3(0.012), in_it(stone, max(px, 0.01)) * step(0.62, h1(id + 9.0)) * clamp(1.2 - px * 3.0, 0.0, 1.0));
	return c;
}

// little caps that glow, in patches
vec3 fungi(vec2 p, float px) {
	float patch = smoothstep(0.64, 0.74, n2(p * 0.33 + 9.0));
	vec2 cell = p / 0.46;
	vec2 id = floor(cell);
	vec2 q = (fract(cell) - 0.5 - (h2(id + 3.0) - 0.5) * 0.35) * 0.46;
	float r = 0.05 + 0.09 * h1(id + 21.0);
	float cap = max(length(q) - r, -q.y - r * 0.15);
	float stem = max(abs(q.x) - r * 0.22, max(q.y, -q.y - r * 1.2));
	vec3 hue = h1(id + 2.0) < 0.7 ? vec3(0.03, 0.42, 0.72) : vec3(0.50, 0.62, 0.05);
	float on = patch * step(0.35, h1(id + 14.0));
	return hue * on * (in_it(cap, px) * (0.75 + 0.25 * sin(TIME * 1.3 + p.x)) + 0.25 * in_it(stem, px) + 0.12 * smoothstep(0.17, 0.0, length(q)));
}

float bone(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float k = abs(2.0 * h - 1.0);
	return length(pa - ba * h) - r * (0.62 + 0.75 * k * k * k * k * k * k);
}

// a skull looking at you, 1 from its middle to its crown; holes: its eyes, nose and the gaps between its teeth
float skull_at(vec2 p, out float eyes, out float holes) {
	vec2 m = vec2(abs(p.x), p.y);
	float d = melt(length(p - vec2(0.0, 0.18)) - 0.95, sd_box(p - vec2(0.0, -0.80), vec2(0.50, 0.42), 0.14), 0.35);
	eyes = length((m - vec2(0.40, 0.08)) * vec2(1.0, 1.1)) - 0.27;
	holes = max(abs(p.x) - 0.11 - 0.35 * (-0.28 - p.y), max(p.y + 0.22, -0.46 - p.y));
	holes = min(holes, max(abs(p.y + 0.82) - 0.022, m.x - 0.42));
	holes = min(holes, max(abs(fract(p.x / 0.17) - 0.5) * 0.17 - 0.014, max(abs(p.y + 0.82) - 0.20, m.x - 0.40)));
	return d;
}

// the light of a skull's eyes: it looks where you are (turn: which way that is, -1..1)
float spark(vec2 p, vec2 turn) {
	return max(smoothstep(0.10, 0.05, length(p - vec2(0.40, 0.08) - turn * 0.13)), smoothstep(0.10, 0.05, length(p - vec2(-0.40, 0.08) - turn * 0.13)));
}

// how a bone that's that far inside its edge looks
vec3 bone_look(float d, vec2 p, float thick) {
	return BONE * (0.42 + 0.68 * smoothstep(0.0, thick, -d)) * (0.72 + 0.5 * fbm(p * 2.2));
}
