// Written by tools/comic/writer from res://assets/shaders/worn_metal.gdshader: don't change it here. (made from: 5a9980e056b9ca569687116e49ba387d)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// Iron, brass, leather, bone that was used for years: what weapons and the things in dark places are made of.
// It stays on the thing as it moves (its own space, not the world's). Vertex colour: red = how worn (its edges), green = light that reaches it.
#include "res://assets/shaders/triplanar.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform vec4 colour : source_color = vec4(0.085, 0.085, 0.095, 1.0);
uniform vec4 colour_b : source_color = vec4(0.05, 0.045, 0.045, 1.0);   // the other one, in blotches (rust, old oil)
uniform vec4 worn : source_color = vec4(0.55, 0.53, 0.50, 1.0);         // where it's rubbed bare
uniform float worn_amount : hint_range(0.0, 1.0) = 0.75;
uniform float metal : hint_range(0.0, 1.0) = 0.9;
uniform float rough : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.5;
uniform float size : hint_range(0.02, 4.0) = 0.35;                      // metres one picture covers
uniform vec4 grime : source_color = vec4(0.09, 0.006, 0.006, 1.0);      // what's dried on it
uniform float grime_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec4 inner : source_color = vec4(1.0, 0.10, 0.03, 1.0);         // light from something burning inside it (blue = where it falls)
uniform float red_hot : hint_range(0.0, 12.0) = 0.0;                     // above 0: inner_light (0 to 1) heats the metal itself, dark red, orange, nearly yellow where blue is most; this bright
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);   // (one mesh's own colour for it now; alpha 0 = Inner)

varying vec3 at;
varying vec3 way;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	way = NORMAL;
}

// How bare it is there. a, b: the picture, big and small.
float bare_at(vec4 a, vec4 b, float edge) {
	float bare = smoothstep(0.45, 0.75, edge * 0.75 + (a.g - 0.5) * 0.9 + (b.g - 0.5) * 0.4) * worn_amount;
	return max(bare, smoothstep(0.80, 0.90, b.g) * worn_amount * 0.5);   // (scratches on the flat)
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
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.r + (t - 0.5) * 0.7, 0.80));
	more = mix(inner.rgb, inner_now.rgb, inner_now.a) * (0.10 + c * 4.0) * COLOR.b * inner_light;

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
