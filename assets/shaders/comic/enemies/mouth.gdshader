// Written by tools/comic/writer from res://assets/shaders/choir_mouth.gdshader: don't change it here. (made from: 6ad9c894175695f87e760977d088270e)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// The Choir's gums, its human teeth and the black threads in it (tools/bodies/choir.js: colour r = 0 gum,
// 1 tooth, 0.5 thread; g = how deep in the gum; b = its own number).

#include "res://assets/shaders/choir_common.gdshaderinc"

uniform vec4 gum : source_color = vec4(0.36, 0.25, 0.29, 1.0);
uniform vec4 gum_dark : source_color = vec4(0.10, 0.05, 0.075, 1.0);
uniform vec4 tooth : source_color = vec4(0.80, 0.73, 0.56, 1.0);
uniform vec4 tooth_old : source_color = vec4(0.40, 0.27, 0.12, 1.0);
uniform vec4 thread : source_color = vec4(0.012, 0.012, 0.016, 1.0);
uniform vec4 note : source_color = vec4(0.55, 1.0, 0.80, 1.0);

varying vec3 at;

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	at = VERTEX;
	VERTEX = swim(VERTEX);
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

	float tooth_ = st_past(COLOR.r, 0.72), thread_ = st_past(COLOR.r, 0.28) * (1.0 - tooth_);
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t - 0.28 * smoothstep(0.55, 0.9, COLOR.g)), tooth_);
	ink_of = max(ink_of, thread_);
	own_light = 0.02;
	more = note.rgb * floor(lit * lit * 4.0 + 0.5) * 0.25 * mix(0.10, 0.45, tooth_);   // (the light comes down through them, in steps)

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
