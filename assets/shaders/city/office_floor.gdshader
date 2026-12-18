shader_type spatial;
// The offices' floors: each department's own, dark and calm (you fight on it). In the court: the firm's sign.
#include "res://assets/shaders/city/office.gdshaderinc"

uniform float brightness : hint_range(0.0, 4.0) = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// a skull under an umbrella, 6 m wide
float firm(vec2 g) {
	float ring = min(abs(length(g) - 3.2) - 0.10, abs(length(g) - 2.9) - 0.04);
	float dome = max(length(g - vec2(0.0, 0.3)) - 2.2, 0.55 + 0.22 * abs(sin(g.x * 2.15)) - g.y);
	float bow = 0.75 * sqrt(max(0.0, 1.0 - (g.y - 0.3) * (g.y - 0.3) / 4.84));
	float rib = min(abs(abs(g.x) - bow) - 0.03, abs(g.x) - 0.03);
	float stick = max(abs(g.x) - 0.06, abs(g.y - 0.3) - 0.6);
	float dark = 0.0;
	float head = skull((g + vec2(0.0, 1.15)) / 3.2, dark) * 3.2;
	return min(min(ring, max(dome, -rib)), min(stick, max(head, -dark * 3.2)));
}

void fragment() {
	vec2 p = at.xz;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	int room = room_of(p);
	vec3 lamp = LAMP[room];
	float dirt = fbm(p * 0.8);
	vec3 c = vec3(0.04);
	vec3 shine = vec3(0.0);
	float rough = 0.75;
	if (room == 0) {          // boards, and paper everywhere
		float plank = floor(p.x / 0.5);
		vec2 s = vec2(p.x / 0.5, p.y / 2.0 + 0.5 * mod(plank, 2.0));
		vec2 b = 0.5 - abs(fract(s) - 0.5);
		c = vec3(0.070, 0.058, 0.030) * (0.7 + 0.5 * h1(floor(s)));
		c *= 0.5 + 0.5 * smoothstep(0.0, 0.03 + px, min(b.x * 0.5, b.y * 2.0));
		for (int i = 0; i < 2; i++) {
			vec2 t = p / 1.3 + float(i) * vec2(0.37, 0.61);
			vec2 id = floor(t) + float(i) * 31.0;
			vec2 q = (fract(t) - 0.5) * 1.3 - (h2(id) - 0.5) * 0.5;
			float a = h1(id + 2.0) * 6.0;
			q = mat2(vec2(cos(a), -sin(a)), vec2(sin(a), cos(a))) * q;
			float sheet = sd_box(q, vec2(0.15, 0.21), 0.0);
			float line = max(abs(fract(q.y / 0.06) - 0.5) * 0.06 - 0.010, abs(q.x) - 0.10);
			c = mix(c, mix(vec3(0.26, 0.24, 0.16), vec3(0.07), in_it(line, px)), in_it(sheet, px) * step(0.55, h1(id + 9.0)));
		}
	} else if (room == 1) {   // padded too
		vec2 r = vec2(p.x + p.y, p.x - p.y) / 1.5;
		vec2 f = abs(fract(r) - 0.5);
		float seam = 0.5 - max(f.x, f.y);
		c = vec3(0.17, 0.055, 0.085) * (0.35 + 0.7 * smoothstep(0.0, 0.22, seam));
		c = mix(c, vec3(0.06, 0.02, 0.03), in_it(length((fract(r + 0.5) - 0.5) * 1.06) - 0.05, px));
	} else if (room == 2) {   // raised tiles, light in the gaps
		vec2 tile = floor(p / 1.2);
		vec2 q = abs(fract(p / 1.2) - 0.5) * 1.2;
		float gap = 0.6 - max(q.x, q.y);
		c = vec3(0.036, 0.045, 0.058) * (0.6 + 0.7 * h1(tile));
		float holes = length((fract(p / 0.15) - 0.5) * 0.15) - 0.035;
		c *= 1.0 - 0.6 * in_it(holes, px) * step(0.6, h1(tile + 5.0)) * clamp(1.0 - px * 12.0, 0.0, 1.0);
		float pulse = smoothstep(0.85, 1.0, sin((p.x + p.y) * 0.5 - TIME * 2.5));
		shine = lamp * in_it(gap - 0.025, px) * (0.12 + 0.35 * pulse);
		rough = 0.55;
	} else if (room == 3) {   // a ledger
		c = vec3(0.028, 0.060, 0.044) * (0.7 + 0.5 * dirt);
		float row = (0.5 - abs(fract(p.y / 0.8) - 0.5)) * 0.8;
		float column = (0.5 - abs(fract((p.x + 63.0) / 3.2) - 0.5)) * 3.2;
		c = mix(c, vec3(0.16, 0.10, 0.035), max(in_it(row - 0.015, px), in_it(abs(column - 0.05) - 0.015, px)) * 0.8);
		vec2 s = vec2(p.x / 0.28, p.y / 0.8);
		float tally = max(abs(fract(s.x) - 0.5) * 0.28 - 0.018, abs(fract(s.y) - 0.5) * 0.8 - 0.24);
		float counted = step(0.55, h1(vec2(floor(s.x / 5.0), floor(s.y)) + 3.0)) * step(mod(floor(s.x), 5.0), 3.5);
		c = mix(c, vec3(0.13, 0.12, 0.08), in_it(tally, px) * counted);
	} else if (room == 4) {   // stone, and the firm in brass
		vec2 q = abs(fract(p / 2.0) - 0.5) * 2.0;
		float odd = mod(floor(p.x / 2.0) + floor(p.y / 2.0), 2.0);
		c = mix(vec3(0.040, 0.046, 0.052), vec3(0.085, 0.078, 0.064), odd) * (0.6 + 0.8 * fbm(p * 1.6 + 3.0 * fbm(p * 0.5)));
		c *= 0.5 + 0.5 * smoothstep(0.0, 0.03 + px, 1.0 - max(q.x, q.y));
		vec2 g = vec2(p.x + 49.0, abs(p.y) - 9.5);         // one by each door, read as you come in
		g.x *= sign(p.y);
		g.y = -g.y;
		float inlay = in_it(firm(g), px) * (0.65 + 0.35 * smoothstep(0.35, 0.6, fbm(p * 2.5)));
		c = mix(c, vec3(0.40, 0.24, 0.07), inlay);
		shine = lamp * inlay * 0.06;
		rough = 0.6;
	} else if (room == 5) {   // the carpet from a hotel you shouldn't stay in
		vec2 r = vec2(1.0, 1.7320508);
		vec2 s = p / 1.5;
		vec2 a = mod(s, r) - r * 0.5;
		vec2 b = mod(s - r * 0.5, r) - r * 0.5;
		vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
		float hex = 0.5 - max(g.x, dot(g, vec2(0.5, 0.8660254)));
		c = mix(vec3(0.018, 0.060, 0.042), vec3(0.100, 0.052, 0.016), in_it(0.12 - hex, px));
		c = mix(c, vec3(0.020, 0.026, 0.022), in_it(abs(hex - 0.20) - 0.04, px));
		c = mix(c, vec3(0.10, 0.085, 0.03), in_it(0.40 - hex, px));
		c *= 0.7 + 0.5 * dirt;
	} else {                  // rubber, arrows: this way to the next stamp
		c = vec3(0.050, 0.044, 0.026) * (0.7 + 0.5 * dirt);
		c *= 0.8 + 0.3 * step(0.05, abs(fract(p.x / 0.4) - 0.5) * 0.4);
		vec2 q = vec2(fract(p.x / 3.0) * 3.0 - 1.5, abs(fract(p.y / 3.0) - 0.5) * 3.0);
		float arrow = max(abs(q.x + q.y * 0.9 - 0.3) - 0.14, q.y - 0.7);
		c = mix(c, vec3(0.20, 0.14, 0.025), in_it(arrow, px) * smoothstep(0.3, 0.6, fbm(p * 2.0)));
	}
	ALBEDO = c * (0.75 + 0.45 * dirt);
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine * brightness;
}
