shader_type spatial;
// The green that hangs off the tower machine: wet, brighter where it's thin, swaying a hair.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 slime : source_color = vec4(0.24, 0.47, 0.06, 1.0);
uniform float own_light : hint_range(0.0, 1.0) = 0.14;

void fragment() {
	float f = fbm(UV * 18.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 c = slime.rgb * (0.45 + 0.75 * f);
	ALBEDO = mix(c, vec3(0.02, 0.05, 0.01), smoothstep(0.55, 0.95, rim));   // (an ink edge, as it's drawn on the cover)
	ROUGHNESS = 0.42;
	SPECULAR = 0.35;
	EMISSION = c * own_light * (1.0 - rim);
}
