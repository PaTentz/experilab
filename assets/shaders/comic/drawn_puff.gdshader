shader_type spatial;
// A puff of air or dust (WindbagAir): a little cloud in two flat colours that breaks up into holes as it goes. INSTANCE_CUSTOM: x = how far it's gone (0..1), y = its own number.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.98, 0.95, 0.86);
uniform vec3 under : source_color = vec3(0.78, 0.72, 0.58);
varying vec3 at;
varying vec3 up_way;
varying float gone;

void vertex() {
	at = VERTEX * 4.6 + INSTANCE_CUSTOM.y * 31.0;
	up_way = mat3(MODEL_MATRIX) * VERTEX;
	gone = INSTANCE_CUSTOM.x;
	VERTEX *= smoothstep(1.0, 6.5, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));   // (small near you: it never hides him)
}

void fragment() {
	float holes = 0.5 + 0.5 * sin(at.x * 1.7 + sin(at.y * 1.3) * 1.4) * sin(at.y * 1.9 + sin(at.z * 1.1) * 1.5) * sin(at.z * 1.6 + sin(at.x * 1.5) * 1.3);
	if (holes < smoothstep(0.30, 1.0, gone) * 1.05) { discard; }
	float n = normalize(up_way).y, k = max(fwidth(n), 0.01);
	vec3 c = mix(under, paint, smoothstep(-0.38 - k, -0.38 + k, n)), a;
	float r;
	comic_paint(c, 1.0, a, r);
	st_strokes = 0.5;
	st_true = normalize((VIEW_MATRIX * vec4(up_way, 0.0)).xyz);   // (round, whatever its lumps: the light on it is one clean shape)
	NORMAL = kind_said(KIND_FLIES, st_true);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.0;
	EMISSION = c * 0.45;
}
