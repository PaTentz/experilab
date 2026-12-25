shader_type spatial;
// The Blade in his hide, drawn by hand.
// The sheet: red = ink (over a half is black, so an edge stays sharp however near you are), green = the brush strokes light breaks up into, blue = how light the paint is there.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/wounds.gdshaderinc"
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float burn = 0.0;                         // it burns red, "only dodge": its paint goes white under the red, only its lines stay black
instance uniform vec4 over : source_color = vec4(0.0);     // a colour laid over its paint (that red, the white of your hit): alpha = how much. FighterFeel sets both
uniform vec3 high : source_color = vec3(0.95, 0.90, 0.77);
uniform vec3 base : source_color = vec3(0.86, 0.77, 0.60);
uniform vec3 low : source_color = vec3(0.60, 0.47, 0.42);
uniform vec3 cord : source_color = vec3(0.17, 0.12, 0.13);
uniform vec3 cord_high : source_color = vec3(0.52, 0.42, 0.38);
instance uniform float shift = 0.0;
instance uniform float floor_y = -100000.0;   // nothing of him shows under this height
instance uniform float lit = 0.0;
varying float world_y;
varying vec3 way;
void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
varying float st_strokes;
void fragment() {
	if (world_y < floor_y) { discard; }
	vec4 s = texture(sheet, UV2);
	float k = max(fwidth(s.b), 0.004);
	vec3 c = mix(low, base, smoothstep(0.36 - k, 0.36 + k, s.b));
	c = mix(c, high, smoothstep(0.66 - k, 0.66 + k, s.b));
	float cords = smoothstep(0.3, 0.6, COLOR.a);
	c = mix(c, mix(cord, cord_high, smoothstep(0.45, 0.55, way.y)), cords);
	float ki = clamp(fwidth(s.r) * 0.7, 0.01, 0.5);
	float left = 1.0 - smoothstep(0.5 - ki, 0.5 + ki, s.r) * (1.0 - cords);
	st_wounded(c, left);
	float ink = (1.0 - left) * (1.0 - burn * smoothstep(4.0, 9.0, -VERTEX.z));
	c = mix(c, mix(over.rgb, vec3(1.0), burn) * mix(1.0, 0.30, cords), max(over.a, burn));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = mix(s.g, 0.5, cords);
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * red * (1.0 - 0.85 * burn);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(st_v, 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * max(max(burn * 0.75, over.a * 0.70), 0.0);
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
