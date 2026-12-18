// What Arrivals, the sewer under VERTIGO, shares: where it is, its gates (the pipes), tiles, its ceiling.
// Everything is in the level's own metres: its walls are cut into pieces, the gates aren't.
#include "res://assets/shaders/city/towers.gdshaderinc"

const float FLOOR = -6.0;           // how deep
const vec2 LANE = vec2(61.0, 65.0); // the long tunnel, from z to z
const float END = 43.0;             // it goes that far both ways
const float ROOM = 5.0;             // passport control: half as wide, off the tunnel's south side
const float GATE = 5.0;             // a gate every so many metres, one at x = 0
const vec3 GATE_LIGHT[4] = {vec3(1.0, 0.50, 0.13), vec3(0.12, 0.62, 0.72), vec3(0.55, 0.72, 0.10), vec3(1.0, 0.36, 0.20)};

vec3 gate_light(float gate) {
	return GATE_LIGHT[int(h1(vec2(gate, 3.0)) * 3.99)];
}

// old wall tiles, half of them replaced at some point
vec3 tiles(vec2 p, vec2 size, vec3 tone, float px) {
	vec2 cell = vec2(p.x / size.x + 0.5 * mod(floor(p.y / size.y), 2.0), p.y / size.y);
	vec2 f = (0.5 - abs(fract(cell) - 0.5)) * size;
	vec3 c = tone * (0.78 + 0.34 * h1(floor(cell)));
	float seam = smoothstep(0.0, 0.016 + px, min(f.x, f.y));
	return c * mix(1.0, 0.35 + 0.65 * seam, clamp(1.2 - px * 12.0, 0.0, 1.0));
}

// the street from below: ribs, pipes, lamps down the middle. p = the level's x and z; returns its light in `shine`
vec3 ceiling(vec2 p, float px, out vec3 shine) {
	float grime = fbm(p * 0.8);
	vec3 c = vec3(0.060, 0.066, 0.064) * (0.5 + 0.8 * grime);
	vec2 q = vec2(mod(p.x + GATE * 0.5, GATE) - GATE * 0.5, p.y - 0.5 * (LANE.x + LANE.y));
	c *= 0.45 + 0.55 * smoothstep(0.0, 0.10, abs(abs(q.x) - 0.32));   // a rib over every gate
	for (int k = 0; k < 3; k++) {
		float z = q.y + 1.62 - float(k) * 0.34;
		float r = 0.13 - 0.02 * float(k);
		float round_by = sqrt(max(1.0 - z * z / (r * r), 0.0));
		float band = in_it(abs(fract(p.x / 1.7 + float(k) * 0.3) - 0.5) * 1.7 - 0.06, px);
		c = mix(c, (k == 1 ? vec3(0.20, 0.095, 0.045) : vec3(0.085, 0.105, 0.10)) * (0.2 + round_by) * (1.0 + 0.6 * band), in_it(abs(z) - r, px));
	}
	float i = floor(p.x / GATE);
	vec2 m = vec2(p.x - (i + 0.5) * GATE, q.y - 0.35);
	float tube = sd_box(m, vec2(0.95, 0.07), 0.07);
	float on = h1(vec2(i, 8.0)) < 0.16 ? 0.12 : 1.0;   // (some are out)
	c = mix(c, vec3(0.10), in_it(tube - 0.09, px));
	shine = vec3(0.95, 0.70, 0.36) * on * (in_it(tube, px) * 1.2 + 0.10 * exp(-max(tube, 0.0) * 3.0));
	return c;
}
