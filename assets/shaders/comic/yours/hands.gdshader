shader_type spatial;
// Your arms, your hands and what's in them, drawn by hand. Which of a piece's materials a spot is (steel, joints, cloth...) is in COLOR.a, its paints in three lists.
// The sheet: red = ink (over a half is black, so an edge stays sharp however near you are), green = the brush strokes light breaks up into, blue = how light the paint is there.
render_mode ambient_light_disabled;
#include "res://assets/shaders/comic/yours/blood.gdshaderinc"
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 low[5] : source_color;
uniform vec3 base[5] : source_color;
uniform vec3 high[5] : source_color;
uniform vec3 inner : source_color = vec3(0.72, 0.06, 0.04);
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);
instance uniform float in_front : instance_index(4) = 1.0;
varying float st_strokes;
void vertex() { st_on = VERTEX; Z_CLIP_SCALE = in_front; }
void fragment() {
	vec4 s = texture(sheet, UV2);
	int i = clamp(int(COLOR.a * 10.0 + 0.5), 0, 4);
	float k = max(fwidth(s.b), 0.004);
	vec3 c = mix(mix(low[i], base[i], smoothstep(0.36 - k, 0.36 + k, s.b)), high[i], smoothstep(0.66 - k, 0.66 + k, s.b));
	float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
	st_bloodied(c);
	float hot = COLOR.b * inner_light * 1.6 + (s.g - 0.5) * 0.35 - (left > 0.5 ? 0.10 : 0.0), kh = clamp(fwidth(hot), 0.004, 0.1);
	hot = smoothstep(0.42 - kh, 0.42 + kh, hot) * step(0.01, COLOR.b * inner_light);   // (the metal next to the fire: the strokes that run out of it are red as long as it burns)
	c = mix(c, inner, hot);
	left = max(left, hot);
	st_strokes = s.g;
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * max(left * left, 0.0001);
	ROUGHNESS = 0.54 + 0.22 * st_v * left;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * hot * 0.8;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
