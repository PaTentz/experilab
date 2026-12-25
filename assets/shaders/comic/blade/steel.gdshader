shader_type spatial;
// His blade, drawn by hand, and what burns in it.
// The sheet: red = ink (over a half is black, so an edge stays sharp however near you are), green = the brush strokes light breaks up into, blue = how light the paint is there.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float least = 0.45;   // the steel is never darker than this
instance uniform float burn = 0.0;                         // it burns red, "only dodge": its paint goes white under the red, only its lines stay black
instance uniform vec4 over : source_color = vec4(0.0);     // a colour laid over its paint (that red, the white of your hit): alpha = how much. FighterFeel sets both
uniform vec3 high : source_color = vec3(0.95, 0.90, 0.77);
uniform vec3 base : source_color = vec3(0.86, 0.77, 0.60);
uniform vec3 low : source_color = vec3(0.60, 0.47, 0.42);
uniform vec3 cord : source_color = vec3(0.17, 0.12, 0.13);
uniform vec3 cord_high : source_color = vec3(0.52, 0.42, 0.38);
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);
uniform vec3 inner : source_color = vec3(1.0, 0.035, 0.02);
varying float world_y;
varying vec3 way;
void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
varying float st_strokes;
void fragment() {
	
	vec4 s = texture(sheet, UV2);
	float k = max(fwidth(s.b), 0.004);
	vec3 c = mix(low, base, smoothstep(0.36 - k, 0.36 + k, s.b));
	c = mix(c, high, smoothstep(0.66 - k, 0.66 + k, s.b));
	float cords = 0.0;
	c = mix(c, mix(cord, cord_high, smoothstep(0.45, 0.55, way.y)), cords);
	float ki = clamp(fwidth(s.r) * 0.7, 0.01, 0.5);
	float ink = smoothstep(0.5 - ki, 0.5 + ki, s.r) * (1.0 - cords) * (1.0 - burn);
	c = mix(c, mix(over.rgb, vec3(1.0), burn) * mix(1.0, 0.30, cords), max(over.a, burn));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = mix(s.g, 0.5, cords);
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * red * (1.0 - 0.85 * burn);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(st_v, 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = mix(inner, inner_now.rgb, inner_now.a) * smoothstep(0.35, 0.45, COLOR.b) * inner_light * (1.0 - burn) + c * red * max(max(burn * 0.75, over.a * 0.70), least);
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
