shader_type spatial;
// Dust you throw up as you land (scenes/fx/land_dust_drawn.tscn): round puffs that overlap into one cloud, in two flat colours. Each grows and shrinks away with its particle; it never goes see-through.
render_mode ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.60, 0.54, 0.55);   // where the light is
uniform vec3 under : source_color = vec3(0.47, 0.41, 0.44);   // its underside
varying vec3 up_way;

void vertex() {
	up_way = mat3(MODEL_MATRIX) * NORMAL;
}

void fragment() {
	float n = normalize(up_way).y, k = max(fwidth(n), 0.01);
	vec3 c = mix(under, paint, smoothstep(0.22 - k, 0.22 + k, n)), a;
	float r;
	comic_paint(c, 1.0, a, r);
	st_strokes = 0.0;
	st_true = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // (one light on all of the cloud, and no line where two puffs meet)
	NORMAL = kind_said(KIND_FLIES, st_true);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.0;
	EMISSION = c * 0.30;
}
