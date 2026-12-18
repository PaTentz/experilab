shader_type spatial;
// A tongue you stand on (the spire's ledges). It comes out of the tower (committee.gdshader): the groove runs that way.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 flesh : source_color = vec4(0.60, 0.23, 0.33, 1.0);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c = flesh.rgb * (0.65 + 0.5 * fbm(at.xz * 1.6 + at.y));
	vec3 shine = vec3(0.0);
	if (side > 3.5) {
		bool along_x = abs(at.x) > abs(at.z);
		vec2 q = along_x ? vec2(at.z, abs(at.x) - 3.0) : vec2(at.x, abs(at.z) - 3.0);   // y: 0 in the mouth .. 3 its tip
		c *= mix(0.45, 1.0, smoothstep(0.0, 0.8, q.y));
		c *= 1.0 - 0.55 * smoothstep(0.22, 0.0, abs(q.x - 0.06 * sin(q.y * 3.0))) * smoothstep(2.8, 1.6, q.y);
		vec2 bud = (fract(q / 0.26 + vec2(0.5 * mod(floor(q.y / 0.26), 2.0), 0.0)) - 0.5) * 0.26;
		c = mix(c, flesh.rgb * vec3(1.5, 1.9, 1.7), in_it(length(bud) - 0.055, px) * 0.35 * clamp(1.0 - px * 9.0, 0.0, 1.0));
		c *= 0.8 + 0.3 * smoothstep(0.3, 0.6, n2(q * 2.0 + at.y));
		vec2 e = UV2 * 0.5 - abs(p);
		if (side < 4.5) {
			shine = vec3(0.04, 0.9, 0.5) * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
		}
	} else {
		c *= 0.7;
		shine = vec3(0.04, 0.9, 0.5) * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 1.1;
	}
	ALBEDO = c;
	ROUGHNESS = 0.5;
	SPECULAR = 0.15;
	EMISSION = shine + c * 0.22;
}
