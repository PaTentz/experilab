shader_type spatial;
// The arcade's outside and inside: black, with little creatures made of big pixels marching along it. Every
// one is made by chance, the same left and right. World-aligned: the pieces it's built of still meet.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 wall : source_color = vec4(0.016, 0.018, 0.030, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 0.42;

varying vec3 at;

const vec3 GLOW[4] = {vec3(0.03, 0.90, 0.55), vec3(1.0, 0.12, 0.42), vec3(1.0, 0.45, 0.06), vec3(0.45, 0.85, 0.05)};
const vec2 PLACE = vec2(0.92, 0.80);   // one creature's, metres
const float DOT = 0.080;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float side = floor(COLOR.g * 10.0 + 0.5);
	bool top = side > 3.5;
	vec2 p = top ? at.xz : (side < 1.5 ? at.zy : at.xy);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float beat = floor(TIME * 1.5);   // they march in jerks
	float row = floor(p.y / PLACE.y);
	float way = mod(row, 2.0) < 0.5 ? 1.0 : -1.0;
	vec2 s = vec2(p.x + way * beat * 0.10 + row * 0.4, p.y) / PLACE;
	vec2 cell = floor(s);
	vec2 m = (fract(s) - 0.5) * PLACE;
	vec2 pix = floor(vec2(abs(m.x), m.y) / DOT);   // x 0..3, y -4..3
	float a = h1(cell + 5.0);
	float body = step(pix.x, 2.5) * step(abs(pix.y - 1.0), 1.1);
	float on = max(step(0.44, h1(pix + cell * 13.0)), body);
	on *= step(pix.x, 3.5) * step(abs(pix.y + 0.5), 3.6);
	on *= 1.0 - step(abs(pix.x - 1.0), 0.1) * step(abs(pix.y - 1.0), 0.1);              // eyes
	on *= 1.0 - step(pix.y, -3.5) * step(0.5, fract((pix.x + beat) * 0.5 + 0.1));        // legs
	vec2 g = abs(fract(m / DOT) - 0.5) * DOT;
	float lit = on * mix(0.75, in_it(max(g.x, g.y) - DOT * 0.42, px), clamp(1.3 - px * 26.0, 0.0, 1.0));
	vec3 shine = GLOW[int(a * 3.99)] * lit * brightness * (top ? 0.30 : 1.0) * step(0.18, fract(a * 11.0));
	if (!top) {
		shine *= 0.35 + 0.65 * smoothstep(1.6, 3.2, p.y);      // (calm where you aim)
		shine *= side < 0.5 ? 1.0 - step(3.2, p.y) * step(abs(p.x - 72.0), 2.4) : 1.0;   // its name hangs there
	}
	if (top) {
		float lip = min(UV2.x * 0.5 - abs(UV.x), UV2.y * 0.5 - abs(UV.y));
		shine += GLOW[0] * in_it(abs(lip - 0.10) - 0.045, px) * 1.2;
	}
	ALBEDO = wall.rgb * (0.6 + fbm(p * 1.1));
	ROUGHNESS = 0.45;
	SPECULAR = 0.3;
	EMISSION = shine;
}
