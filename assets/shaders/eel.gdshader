shader_type spatial;
// Grey eels, wet, all in one mesh (many_legs.gdshaderinc walks them). Colour a = 1 its throat, 0.75 an eye, 0.5 a tooth.
render_mode cull_back, specular_schlick_ggx;
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/many_legs.gdshaderinc"

uniform vec4 back : source_color = vec4(0.235, 0.26, 0.27, 1.0);
uniform vec4 belly : source_color = vec4(0.40, 0.42, 0.40, 1.0);
uniform vec4 gullet : source_color = vec4(0.17, 0.05, 0.07, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.7;
varying vec3 at;

void vertex() {
	at = vec3(UV * 6.0, COLOR.r * 40.0);
	VERTEX = many_legs(VERTEX, COLOR, TIME);
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float under = smoothstep(0.1, -0.75, dot(NORMAL, up));
	float spots = noise3(at * vec3(2.2, 2.2, 1.0)) * 0.6 + noise3(at * vec3(6.0, 6.0, 1.0)) * 0.4;
	vec3 c = back.rgb * (0.62 + 0.7 * spots);
	c = mix(c, belly.rgb, under * 0.85);
	float a = COLOR.a;
	c = mix(c, gullet.rgb, smoothstep(0.87, 0.95, a));
	float eye = smoothstep(0.65, 0.72, a) * (1.0 - smoothstep(0.78, 0.86, a));
	float tooth = smoothstep(0.4, 0.46, a) * (1.0 - smoothstep(0.54, 0.6, a));
	c = mix(c, vec3(0.62, 0.66, 0.58), max(eye, tooth));
	ALBEDO = c * mix(0.3, 1.0, COLOR.g);
	ROUGHNESS = mix(1.0 - gloss, 0.45, tooth) + 0.12 * spots;
	SPECULAR = 0.75;
	AO = COLOR.g;
	AO_LIGHT_AFFECT = 0.6;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	EMISSION = (vec3(0.10, 0.14, 0.16) * side * 0.22 + vec3(0.55, 0.62, 0.5) * eye * 0.35) * COLOR.g;
}
