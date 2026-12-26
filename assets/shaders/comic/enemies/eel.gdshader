// Written by tools/comic/writer from res://assets/shaders/eel.gdshader: don't change it here. (made from: f4b469e4021964763ad784e51d8067f2)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// Grey eels, wet, all in one mesh (many_legs.gdshaderinc walks them). Colour a = 1 its throat, 0.75 an eye, 0.5 a tooth.
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/many_legs.gdshaderinc"

uniform vec4 back : source_color = vec4(0.235, 0.26, 0.27, 1.0);
uniform vec4 belly : source_color = vec4(0.40, 0.42, 0.40, 1.0);
uniform vec4 gullet : source_color = vec4(0.17, 0.05, 0.07, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.7;
varying vec3 at;

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	at = vec3(UV * 6.0, COLOR.r * 40.0);
	VERTEX = many_legs(VERTEX, COLOR, TIME);
}


uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 st_a[3] : source_color;
uniform vec3 st_b[3] : source_color;
uniform vec3 st_c[3] : source_color;
uniform vec3 st_d[3] : source_color;
instance uniform float burn : instance_index(10) = 0.0;   // it burns red, "only dodge": its paint goes white under the red, only its lines stay black
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);    // a colour laid over its paint (that red, the white of your hit): alpha = how much. FighterFeel sets both
varying float st_strokes;
vec3 st_tone(vec3 a, vec3 b, vec3 c, float t) { float k = clamp(fwidth(t), 0.004, 0.4); return mix(mix(a, b, smoothstep(0.36 - k, 0.36 + k, t)), c, smoothstep(0.66 - k, 0.66 + k, t)); }
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.004, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	vec4 s = texture(st_sheet, UV);
	float t = s.b, ink_of = s.r, white_ = max(over.a, burn), own_light = 0.006, as_light = 0.0;   // (a breath of its own light: in the dark it still has its colour)
	vec3 c = st_tone(st_a[0], st_a[1], st_a[2], t), more = vec3(0.0);
	st_strokes = s.g;

	float under = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) + (s.g - 0.5) * 0.35;
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), 1.0 - st_past(under, -0.22));
	float bit = st_past(COLOR.a, 0.38), gullet_ = st_past(COLOR.a, 0.87);
	c = mix(mix(c, st_tone(st_d[0], st_d[1], st_d[2], t + 0.2), bit), st_tone(st_c[0], st_c[1], st_c[2], t), gullet_);
	ink_of = mix(ink_of, 0.0, bit * (1.0 - gullet_));

	float ki = clamp(fwidth(ink_of) * 0.7, 0.01, 0.5);
	float left = 1.0 - smoothstep(0.5 - ki, 0.5 + ki, ink_of);
	st_wounded(c, left);
	float ink = (1.0 - left) * (1.0 - burn * smoothstep(6.0, 12.0, -VERTEX.z));
	c = mix(c, mix(over.rgb, vec3(1.0), burn), white_);
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * red * (1.0 - 0.85 * burn);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(max(st_v, as_light), 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * white_ * 0.72 + (c * own_light + more * (1.0 - ink)) * (1.0 - burn);
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.35);   // (a torch would turn its paint into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
