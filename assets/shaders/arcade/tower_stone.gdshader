shader_type spatial;
// The tower machine's cut stones: each its own grey, ink in the chips, moss creeping over what lies flat.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 stone : source_color = vec4(0.30, 0.28, 0.36, 1.0);
uniform vec4 moss : source_color = vec4(0.22, 0.40, 0.08, 1.0);
uniform float own_light : hint_range(0.0, 1.0) = 0.14;

varying vec3 up_is;

void vertex() {
	up_is = NORMAL;
}

void fragment() {
	float f = fbm(UV * 14.0 + COLOR.r * 40.0);
	vec3 c = stone.rgb * (0.55 + 0.7 * COLOR.r) * (0.55 + 0.9 * f);
	float crack = abs(n2(UV * 9.0 + COLOR.r * 17.0) - 0.5);
	c *= mix(0.25, 1.0, smoothstep(0.0, 0.035, crack));
	float green = smoothstep(0.35, 0.75, up_is.y * 0.8 + (f - 0.45) * 1.3);
	c = mix(c, moss.rgb * (0.4 + 1.1 * f), green);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	EMISSION = c * own_light;
}
