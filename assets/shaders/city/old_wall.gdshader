shader_type spatial;
// The city's old walls (the park's gate, the arches): dark worn blocks, something growing over them that
// opens an eye now and then, and a lit line along the top. World-aligned: what's cut into pieces still meets.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 stone_a : source_color = vec4(0.085, 0.095, 0.115, 1.0);
uniform vec4 stone_b : source_color = vec4(0.16, 0.13, 0.12, 1.0);
uniform vec4 leaf : source_color = vec4(0.05, 0.26, 0.08, 1.0);
uniform vec4 line_color : source_color = vec4(0.04, 0.85, 0.50, 1.0);
uniform float grown : hint_range(0.0, 1.0) = 0.5;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float block(vec2 p, out vec2 id) {
	vec2 s = p / vec2(1.6, 0.8);
	id.y = floor(s.y);
	s.x += 0.5 * mod(id.y, 2.0) + 0.2 * h1(vec2(id.y, 2.0));
	id.x = floor(s.x);
	return -sd_box((fract(s) - 0.5) * vec2(1.6, 0.8), vec2(0.78, 0.38), 0.08);
}

float high(vec2 p) {
	vec2 id;
	return smoothstep(0.0, 0.10, block(p, id)) * 0.05;
}

void fragment() {
	float side = floor(COLOR.g * 10.0 + 0.5);
	bool top = side > 3.5;
	vec2 p = top ? at.xz : (side < 1.5 ? at.zy : at.xy);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec2 id;
	float d = block(p, id);
	float grime = fbm(p * 0.9);
	vec3 c = mix(stone_a.rgb, stone_b.rgb, h1(id + 8.0)) * (0.5 + 0.9 * grime);
	c *= 0.35 + 0.65 * smoothstep(0.0, 0.06 + px, d);
	vec3 shine = vec3(0.0);
	float lip = min(UV2.x * 0.5 - abs(UV.x), UV2.y * 0.5 - abs(UV.y));
	if (!top) {
		float e = max(px, 0.02);
		float way = side < 0.5 || side > 2.5 ? -1.0 : 1.0;   // (which way the face's own u runs)
		NORMAL = tilted(NORMAL, TANGENT * way, BINORMAL, high(p), high(p + vec2(e, 0.0)), high(p + vec2(0.0, e)), e);
		lip = UV2.y - UV.y;
		float ivy = smoothstep(0.28, 0.50, fbm(p * vec2(0.45, 0.30) + 3.0) - 0.25 + 0.4 * grown);
		vec2 cell = floor(p / 0.30);
		vec2 q = (fract(p / 0.30) - 0.5) * 0.30 - (h2(cell) - 0.5) * 0.10;
		float there = in_it(length(q * vec2(1.0, 1.3)) - 0.13, px) * step(h1(cell + 4.0), ivy);
		c = mix(c, leaf.rgb * (0.5 + 0.9 * h1(cell + 1.0)), mix(ivy * 0.6, there, clamp(1.4 - px * 8.0, 0.0, 1.0)));
		float open = smoothstep(0.0, 0.2, sin(TIME * 0.35 + h1(cell) * 30.0));   // one between the leaves
		float eye = in_it(length(q * vec2(1.0, 5.0 - 4.0 * open)) - 0.085, px) * step(0.030, length(q));
		shine = vec3(0.75, 0.65, 0.08) * there * step(0.994, h1(cell + 77.0)) * eye * open * 0.9;
	}
	shine += line_color.rgb * in_it(abs(lip - 0.10) - 0.045, px) * 1.2;
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	EMISSION = shine;
}
