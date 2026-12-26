// Written by tools/comic/writer from res://assets/shaders/wax.gdshader: don't change it here. (made from: f4849eaa7ad7205e7154c4d0c9d4fd0c)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// Old candle wax grown over somebody and over what they wore (the VOW: the groom, the bride). Baked into the mesh as in
// flesh.gdshader: UV = round a shape and along it (metres); colour = bone, light that reaches it, linen (0.45), cloth.
#include "res://assets/shaders/noise3.gdshaderinc"

group_uniforms Wax;
uniform vec4 wax : source_color = vec4(0.62, 0.55, 0.42, 1.0);
uniform vec4 wax_deep : source_color = vec4(0.30, 0.19, 0.11, 1.0);   // where it's thick, in its creases
uniform vec4 soot : source_color = vec4(0.05, 0.04, 0.035, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.6;
uniform float through : hint_range(0.0, 1.0) = 0.35;                  // light coming through it
group_uniforms Clothes;
uniform vec4 cloth : source_color = vec4(0.030, 0.028, 0.034, 1.0);
uniform vec4 cloth_b : source_color = vec4(0.070, 0.066, 0.064, 1.0); // dust and mould on it
uniform vec4 linen : source_color = vec4(0.40, 0.36, 0.28, 1.0);
uniform vec4 stain : source_color = vec4(0.13, 0.055, 0.030, 1.0);
uniform vec4 bone : source_color = vec4(0.70, 0.62, 0.47, 1.0);
group_uniforms Edge;
uniform float rim : hint_range(0.0, 2.0) = 0.3;                       // light round its edge, so it stands out in the dark
uniform vec3 rim_colour : source_color = vec3(0.75, 0.66, 0.55);
group_uniforms Head;
uniform float watches : hint_range(0.0, 1.0) = 0.0;                   // what's over its neck turns to whoever looks at it (the guests)
uniform float neck = 0.93;                                            // how high its neck is, its own space
instance uniform float shift = 0.0;
instance uniform float lit = 0.0;                                     // light from inside it (the open one: AttackColors does its own)

varying vec3 at;

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	at = VERTEX;
	if (watches > 0.0) {
		vec3 to = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(0.0, neck, 0.0, 1.0)).xyz);
		float k = watches * smoothstep(neck - 0.05, neck + 0.16, VERTEX.y);
		float y = clamp(atan(-to.x, -to.z), -1.25, 1.25) * k, p = clamp(atan(to.y, length(to.xz)), -0.75, 0.5) * k;
		mat3 turn = mat3(vec3(cos(y), 0.0, -sin(y)), vec3(0.0, 1.0, 0.0), vec3(sin(y), 0.0, cos(y))) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(p), sin(p)), vec3(0.0, -sin(p), cos(p)));
		VERTEX = turn * (VERTEX - vec3(0.0, neck, 0.0)) + vec3(0.0, neck, 0.0);
		NORMAL = turn * NORMAL;
	}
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

	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.b, 0.32));
	c = mix(c, st_tone(st_c[0], st_c[1], st_c[2], t), st_past(COLOR.a, 0.5));
	c = mix(c, st_tone(st_d[0], st_d[1], st_d[2], t + 0.08), st_past(COLOR.r, 0.5));
	own_light = 0.010 + 0.45 * lit * (1.0 - st_past(COLOR.a, 0.5));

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
