shader_type spatial;
// Old wet stones out of the water, with barnacles and weed on them. Water runs down them all the time.
// Baked into the mesh: colour r = worn edges, g = light that reaches it, b = 0 stone, 0.5 weed, 1 barnacle.
render_mode cull_back, specular_schlick_ggx;
#include "res://assets/shaders/noise3.gdshaderinc"

uniform vec4 stone : source_color = vec4(0.30, 0.315, 0.30, 1.0);
uniform vec4 slime : source_color = vec4(0.055, 0.085, 0.05, 1.0);       // what grows low on them and in their joints
uniform vec4 shell : source_color = vec4(0.52, 0.50, 0.44, 1.0);          // the barnacles
uniform vec4 weed : source_color = vec4(0.05, 0.06, 0.025, 1.0);
uniform float wet : hint_range(0.0, 1.0) = 0.6;
uniform float runs : hint_range(0.0, 3.0) = 0.7;                          // how fast the water runs down it
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float ao = COLOR.g;
	float barn = smoothstep(0.75, 0.95, COLOR.b);
	float leaf = smoothstep(0.3, 0.45, COLOR.b) * (1.0 - smoothstep(0.6, 0.75, COLOR.b));
	float big = noise3(at * 3.1);
	float fine = noise3(at * 23.0);
	float grain = noise3(at * 61.0);
	float pit = smoothstep(0.62, 0.78, noise3(at * 15.0 + 7.0));   // (holes the sea ate in it)
	float own = noise3(floor(vec3(atan(at.z, at.x) * 1.6, at.y * 2.7, 1.0)) * 3.7);
	vec3 c = stone.rgb * (0.35 + 0.9 * big) * (0.5 + 0.8 * fine) * (0.7 + 0.5 * grain) * (0.75 + 0.5 * own) * (1.0 - pit * 0.7);
	float low = smoothstep(1.0, 0.15, at.y + (big - 0.5) * 0.9);
	c = mix(c, slime.rgb * (0.6 + 0.8 * fine), clamp(low * 0.75 + (1.0 - ao) * 0.6, 0.0, 0.92));
	c = mix(c, stone.rgb * 1.9, COLOR.r * 0.22 * (1.0 - low * 0.6));
	vec3 s = shell.rgb * (0.45 + 0.6 * noise3(at * 34.0)) * mix(vec3(0.62, 0.72, 0.62), vec3(1.0), ao);
	c = mix(c, s, barn);
	c = mix(c, weed.rgb * (0.6 + fine), leaf);
	float a = atan(at.z, at.x);
	float run = noise3(vec3(a * 9.0, at.y * 1.6 + TIME * runs, 3.0)) * noise3(vec3(a * 23.0, at.y * 3.0 + TIME * runs * 1.7, 9.0));   // (runs of water)
	run = smoothstep(0.22, 0.42, run) * (1.0 - barn);
	float e = 0.02;
	vec3 slope = vec3(noise3((at + vec3(e, 0, 0)) * 23.0) - fine, noise3((at + vec3(0, e, 0)) * 23.0) - fine, noise3((at + vec3(0, 0, e)) * 23.0) - fine);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * slope, 0.0)).xyz * mix(1.5, 0.5, run));
	ALBEDO = c * mix(1.0, 0.55, run * wet) * mix(0.35, 1.0, ao);
	ROUGHNESS = mix(mix(0.85, 0.5, wet) + 0.35 * (grain - 0.5), 0.14, run * wet);
	ROUGHNESS = mix(ROUGHNESS, 0.55, barn);
	SPECULAR = 0.45;
	AO = ao;
	AO_LIGHT_AFFECT = 0.7;
	float side = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.10, 0.16, 0.17) * side * 0.16 * ao;   // (so it stands out in the dark)
}
