shader_type spatial;
// The three lemons off her sign. `lit`: the two at work are lamps; the third, on its break, isn't. Leaves: its alpha.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform float lit : hint_range(0.0, 2.0) = 1.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float pores = n2(at.xy * 120.0 + at.z * 90.0);
	vec3 c = COLOR.rgb * (0.82 + 0.25 * pores);
	ALBEDO = c;
	ROUGHNESS = 0.45;
	SPECULAR = 0.3;
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	EMISSION = c * (0.10 + lit * (1.0 - COLOR.a) * (1.05 - 0.55 * rim));
}
