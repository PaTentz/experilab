shader_type spatial;
// Skin that has never seen light: pale, wet, thin enough to see the dark inside it. Colour a = 1 its mouth, 0.5 a tooth.
render_mode cull_back, specular_schlick_ggx;
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/many_legs.gdshaderinc"

uniform vec4 skin : source_color = vec4(0.60, 0.55, 0.50, 1.0);
uniform vec4 inside : source_color = vec4(0.17, 0.08, 0.13, 1.0);     // what shows through it
uniform vec4 gullet : source_color = vec4(0.10, 0.015, 0.03, 1.0);
uniform float glow : hint_range(0.0, 2.0) = 0.16;                     // light of its own, so you see them run in the dark
varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX = many_legs(VERTEX, COLOR, TIME);
}

void fragment() {
	float ao = COLOR.g;
	float veins = 1.0 - smoothstep(0.0, 0.07, abs(noise3(at * 11.0) - 0.5));
	veins = max(veins, 0.7 - smoothstep(0.0, 0.12, abs(noise3(at * 24.0) - 0.5)));
	float guts = smoothstep(0.45, 0.7, noise3(at * vec3(9.0, 7.0, 5.0) + vec3(0.0, 0.0, TIME * 0.8)));
	vec3 c = mix(skin.rgb, inside.rgb, clamp(guts * 0.6 + veins * 0.55 + (1.0 - ao) * 0.8, 0.0, 0.9) * (1.0 - step(0.004, COLOR.r) * 0.6));
	c = mix(c, inside.rgb * 1.3, COLOR.b * 0.85);   // (its legs darken to their feet)
	float mouth = smoothstep(0.7, 0.95, COLOR.a);
	float tooth = smoothstep(0.35, 0.45, COLOR.a) * (1.0 - smoothstep(0.55, 0.65, COLOR.a));
	c = mix(c, gullet.rgb, mouth);
	c = mix(c, vec3(0.75, 0.70, 0.55), tooth);
	ALBEDO = c * mix(0.4, 1.0, ao);
	ROUGHNESS = 0.3 + 0.25 * noise3(at * 40.0);
	SPECULAR = 0.7;
	AO = ao;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = c * (glow + side * 0.25) * ao * (1.0 - mouth);
}
