shader_type spatial;
// Grandma's knitting (her shawl, collar, fringe and slippers): rows of little V stitches in the shape's color,
// with a second color where the shape asks for it (its alpha: the shawl's stripes).
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 stripe : source_color = vec4(0.80, 0.55, 0.10, 1.0);
uniform float stitch = 0.026;       // how wide one stitch is, metres
uniform float own_light : hint_range(0.0, 1.0) = 0.09;

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 q = vec2(atan(at.x, at.z + 0.15) * 0.62, at.y) / stitch;
	q.y *= 1.25;
	float side = fract(q.x) - 0.5;
	float slant = q.y - abs(side) * 1.1;
	float row = fract(slant) - 0.5;
	float thick = 1.0 - smoothstep(0.16, 0.50, abs(row)) * 0.75;
	thick *= 1.0 - 0.6 * smoothstep(0.34, 0.5, abs(side));
	thick *= 0.55 + 0.45 * smoothstep(0.0, 0.10, abs(side));
	float fuzz = n2(at.xy * 260.0 + at.z * 190.0);
	float worn = fbm(at.xy * 4.0 + at.z * 3.0);
	vec3 c = mix(COLOR.rgb, stripe.rgb, step(0.5, COLOR.a));
	c *= (0.22 + 0.95 * thick) * (0.72 + 0.5 * worn) * (0.85 + 0.3 * fuzz);
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	EMISSION = c * own_light;
}
