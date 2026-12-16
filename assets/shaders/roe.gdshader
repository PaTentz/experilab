shader_type spatial;
// Eggs you can see into, each with something dark in it that keeps moving. Colour r = 1: the slime they hang in
// (b = how far along the string), g = light that reaches it.
render_mode cull_back, specular_schlick_ggx;
#include "res://assets/shaders/noise3.gdshaderinc"

uniform vec4 egg : source_color = vec4(0.95, 0.36, 0.06, 1.0);
uniform vec4 thick : source_color = vec4(0.20, 0.02, 0.005, 1.0);      // where they lie deep on each other
uniform float glow : hint_range(0.0, 6.0) = 1.0;                      // how bright they are, so you see it coming
uniform float twitch : hint_range(0.0, 4.0) = 1.0;                    // how much what's inside moves
varying vec3 at;

void vertex() {
	at = VERTEX;
	float go = sin(TIME * 9.0 + VERTEX.x * 11.0 + VERTEX.y * 7.0) * 0.5 + sin(TIME * 15.0 - VERTEX.z * 13.0) * 0.5;
	VERTEX += NORMAL * go * 0.016 * twitch * (1.0 - COLOR.r);
	VERTEX.xz += vec2(sin(TIME * 6.0 + VERTEX.y * 5.0), cos(TIME * 5.0 + VERTEX.y * 6.0)) * 0.07 * COLOR.b * COLOR.r;
}

void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float kick = noise3(at * 4.0 + vec3(0.0, TIME * 2.6 * twitch, 0.0));
	float young = smoothstep(0.80, 0.93, face + (kick - 0.5) * 0.16) * smoothstep(0.35, 0.7, COLOR.g);   // (a dark thing curled up in each)
	float vein = 1.0 - smoothstep(0.0, 0.09, abs(noise3(at * 9.0) - 0.5));
	vec3 c = mix(thick.rgb, egg.rgb, smoothstep(0.35, 0.95, COLOR.g) * (0.55 + 0.6 * noise3(at * 5.0)));
	c = mix(c, vec3(0.22, 0.01, 0.01), vein * 0.7);
	vec3 light = c * (0.10 + 0.95 * pow(1.0 - clamp(abs(face - 0.38) * 1.5, 0.0, 1.0), 2.0));   // (light gets through it where it's thin)
	light = mix(light, vec3(0.05, 0.012, 0.004), young * 0.92);
	float slime = COLOR.r;
	ALBEDO = mix(c * 0.45 * (1.0 - young * 0.9), vec3(0.32, 0.25, 0.17), slime);
	EMISSION = mix(light * glow, vec3(0.16, 0.08, 0.03) * (1.0 - COLOR.b), slime);
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
}
