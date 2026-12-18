shader_type spatial;
// Skins washed while you wait: the house is four big washing machines a side, and what goes round in them has a face.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 enamel : source_color = vec4(0.13, 0.25, 0.235, 1.0);
uniform vec4 chrome : source_color = vec4(0.28, 0.29, 0.30, 1.0);
uniform vec4 suds : source_color = vec4(0.10, 0.62, 0.66, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.20, 0.44, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 SKIN[4] = {vec3(0.72, 0.42, 0.28), vec3(0.32, 0.52, 0.22), vec3(0.74, 0.42, 0.10), vec3(0.62, 0.30, 0.42)};

// one skin, wet and crumpled; x = how deep inside, y = its holes
vec2 skin(vec2 p, float a) {
	p += (vec2(n2(p * 2.2 + a * 30.0 + TIME * 0.3), n2(p * 2.2 + a * 70.0 - TIME * 0.25)) - 0.5) * 0.35;
	vec2 q = vec2(abs(p.x), p.y);
	float d = sd_box(p, vec2(0.22, 0.36), 0.12);
	d = melt(d, sd_line(q, vec2(0.12, 0.25), vec2(0.62, 0.42)) - 0.085, 0.12);
	d = melt(d, sd_line(q, vec2(0.12, -0.28), vec2(0.34, -0.86)) - 0.10, 0.12);
	d = melt(d, length(p - vec2(0.0, 0.62)) - 0.22, 0.10);
	float holes = min(length(vec2(q.x - 0.085, p.y - 0.66)) - 0.045, length((p - vec2(0.0, 0.53)) * vec2(0.8, 1.2)) - 0.060);
	return vec2(d, holes);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 0.8 + side * 6.0);
	vec3 c = enamel.rgb * (0.6 + 0.7 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.5;
	float metal = 0.0;
	if (side > 3.5) {   // the lids
		vec2 q = (fract(p / 4.0) - 0.5) * 4.0;
		float gap = 2.0 - max(abs(q.x), abs(q.y));
		c *= 0.35 + 0.65 * smoothstep(0.03, 0.10 + px, gap);
		float grille = max(sd_box(q, vec2(1.2, 1.2), 0.15), abs(fract(q.y / 0.3) - 0.5) * 0.3 - 0.08);
		c = mix(c, vec3(0.012), in_it(grille, px));
		float foam = smoothstep(0.56, 0.66, fbm(p * 0.55 + vec2(0.0, TIME * 0.02)));
		float bubbles = 0.5 + 0.5 * n2(p * 7.0);
		c = mix(c, vec3(0.30, 0.42, 0.42) * bubbles, foam * 0.8);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = suds.rgb * in_it(grille, px) * 0.05 + lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		float n = floor(p.x / 4.0);
		vec2 q = vec2((fract(p.x / 4.0) - 0.5) * 4.0, p.y - 3.9);
		float a = h1(vec2(n, side) + 2.0);
		float gap = sd_box(vec2(q.x, p.y - 4.45), vec2(1.93, 4.35), 0.25);
		c *= mix(0.12, 1.0, in_it(gap, px));
		c = mix(c, vec3(0.22, 0.09, 0.02), smoothstep(0.55, 0.8, fbm(vec2(p.x * 2.2, p.y * 0.35) + 9.0)) * 0.7);
		// the board with its knobs
		float board = sd_box(q - vec2(0.0, 3.65), vec2(1.72, 0.55), 0.10);
		c = mix(c, vec3(0.03, 0.035, 0.04), in_it(board, px));
		vec2 knob = q - vec2(-1.1, 3.65);
		float way = TIME * 0.12 + a * TAU;
		c = mix(c, chrome.rgb, in_it(length(knob) - 0.34, px));
		c = mix(c, vec3(0.02), in_it(sd_line(knob, vec2(0.0), vec2(cos(way), sin(way)) * 0.28) - 0.035, px));
		float lampn = floor((q.x + 0.4) / 0.42);
		float bulb = length(vec2((fract((q.x + 0.4) / 0.42) - 0.5) * 0.42, q.y - 3.65)) - 0.11;
		float lit = step(lampn, floor(fract(TIME * 0.05 + a) * 5.0)) * step(0.0, lampn) * step(lampn, 4.0);
		float near = step(0.0, lampn) * step(lampn, 4.0);
		shine += mix(vec3(1.0, 0.50, 0.08), vec3(0.10, 0.9, 0.45), step(3.5, lampn)) * in_it(bulb, px) * near * (0.12 + 1.3 * lit);
		// the door
		float r = length(q);
		float ring = abs(r - 1.66) - 0.20;
		float bright = 0.5 + 0.5 * sin(atan(q.y, q.x) * 2.0 + 1.0);
		float in_ring = in_it(ring, px);
		c = mix(c, chrome.rgb * (0.35 + 0.9 * bright), in_ring);
		metal = in_ring * 0.6;
		float glass = r - 1.48;
		if (glass < px) {
			float spin = TIME * (0.8 + 0.5 * a) * (a > 0.5 ? 1.0 : -1.0) + a * 20.0;
			float level = -0.15 + 0.10 * sin(q.x * 2.5 + TIME * 2.0) + 0.06 * sin(q.x * 5.0 - TIME * 3.1);
			float water = in_it(q.y - level, 0.05 + px);
			vec3 drum = suds.rgb * (0.16 + 0.10 * step(0.5, fract(atan(q.y, q.x) * 5.0 / TAU + spin * 0.8))) * (1.2 - 0.5 * r);
			drum = mix(drum, suds.rgb * (0.42 + 0.25 * n2(q * 3.0 + TIME)), water);
			for (int i = 0; i < 3; i++) {
				float k = float(i);
				float w = spin + k * TAU / 3.0;
				vec2 at = vec2(cos(w), sin(w)) * (0.62 + 0.10 * sin(TIME + k));
				float t = w * 1.3 + k;
				vec2 s = mat2(vec2(cos(t), -sin(t)), vec2(sin(t), cos(t))) * (q - at);
				vec2 d = skin(s, fract(a + k * 0.37));
				vec3 col = SKIN[int(fract(a * 5.0 + k * 0.29) * 3.99)];
				float m = in_it(d.x, max(px, 0.015));
				drum = mix(drum, col * (0.30 + 0.45 * smoothstep(0.0, 0.15, -d.x)) * mix(vec3(1.0), suds.rgb * 1.3, water * 0.5), m);
				drum = mix(drum, vec3(0.01), in_it(d.y, max(px, 0.01)) * m);
			}
			float foam = in_it(abs(q.y - level - 0.05) - 0.08 * n2(q * 9.0 + vec2(TIME, 0.0)) - 0.03, px + 0.02);
			drum = mix(drum, vec3(0.45, 0.60, 0.60), foam * 0.7);
			float g = in_it(glass, px);
			shine = mix(shine, drum * brightness, g);
			c = mix(c, vec3(0.01), g);
		}
		// what runs out at the bottom
		float leak = smoothstep(0.50, 0.75, n2(vec2(p.x * 1.8, p.y * 0.12 + TIME * 0.05) + side * 9.0)) * smoothstep(1.9, 0.2, p.y);
		c = mix(c, vec3(0.22, 0.36, 0.36), leak * 0.6);
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
