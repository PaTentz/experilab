shader_type spatial;
// Who's in the lava baths, their ducks and the lanterns, in the colors their shape brings (tools/city_shapes.gd).
// Alpha: 1 = it glows.
#include "res://assets/shaders/city/city.gdshaderinc"
#include "res://assets/shaders/city/lava_light.gdshaderinc"

uniform float rim : hint_range(0.0, 1.0) = 0.0;                     // light round its edge, for what's far away
uniform bool in_the_lava = true;                                   // lit from below

varying vec3 at;
varying float up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y;
}

void fragment() {
	vec3 c = COLOR.rgb * (0.75 + 0.5 * fbm(UV * 3.0));
	vec3 shine = COLOR.rgb * step(0.5, COLOR.a) * 1.4;
	if (in_the_lava) {
		shine += c * (lava_light(at, 1.0, TIME) * (0.6 - 0.6 * up) * 4.0 + vec3(1.0, 0.35, 0.06) * exp(-max(at.y, 0.0) * 4.0) * 1.5) * step(COLOR.a, 0.5);
		shine += c * 0.10;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	shine += rim * (c * 0.25 + vec3(0.02, 0.16, 0.12) * edge + c * edge * 0.7);
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.2;
	EMISSION = shine;
}
