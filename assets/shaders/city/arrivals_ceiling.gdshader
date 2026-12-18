shader_type spatial;
// The sewer's ceiling where the lava's over it: the same ribs, pipes and lamps as under the street, and it's coming
// through a little. Only a look, a few millimetres under the ground that is really there.
#include "res://assets/shaders/city/arrivals.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float px = max(length(dFdx(at)), length(dFdy(at))) * 0.75;
	vec3 shine;
	vec3 c = ceiling(at.xz, px, shine);
	float crack = abs(fbm(at.xz * 0.9 + 2.0) - 0.5);
	float hot = smoothstep(0.030 + px * 0.5, 0.0, crack) * smoothstep(0.45, 0.62, n2(at.xz * 0.5));
	shine += vec3(1.0, 0.36, 0.05) * (hot * 0.9 + 0.05 * smoothstep(0.12, 0.0, crack)) * (0.8 + 0.2 * sin(TIME * 0.9 + at.x));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.05;
	EMISSION = shine + c * 0.12;
}
