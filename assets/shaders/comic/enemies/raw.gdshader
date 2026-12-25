shader_type spatial;
// Enemies of raw flesh, drawn by hand: meat, tendon, bone and what is deep and dark in them, each in three tones.
// The sheet: red = ink (over a half is black, so an edge stays sharp however near you are), green = the brush strokes light breaks up into, blue = how light the paint is there.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/wounds.gdshaderinc"
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 meat[3] : source_color;
uniform vec3 tendon[3] : source_color;
uniform vec3 bone[3] : source_color;
uniform vec3 dark[3] : source_color;
instance uniform float shift = 0.0;
instance uniform float floor_y = -100000.0;
instance uniform float lit = 0.0;
instance uniform float burn = 0.0;                         // it burns red, "only dodge": its paint goes white under the red, only its lines stay black
instance uniform vec4 over : source_color = vec4(0.0);     // a colour laid over its paint (that red, the white of your hit): alpha = how much. FighterFeel sets both
varying float world_y;
varying float st_strokes;
vec3 st_tone(vec3 a, vec3 b, vec3 c, float t) { float k = clamp(fwidth(t), 0.004, 0.4); return mix(mix(a, b, smoothstep(0.36 - k, 0.36 + k, t)), c, smoothstep(0.66 - k, 0.66 + k, t)); }
void vertex() { st_on = VERTEX; st_out = NORMAL; world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	if (world_y < floor_y) { discard; }
	vec4 s = texture(sheet, UV);
	float is_bone = COLOR.r, pale = COLOR.b + (s.b - 0.5) * 0.6, kb = clamp(fwidth(is_bone), 0.01, 0.4), kp = clamp(fwidth(pale), 0.01, 0.4), kd = clamp(fwidth(COLOR.a), 0.01, 0.4);
	float t = s.b;
	vec3 c = st_tone(meat[0], meat[1], meat[2], t);
	c = mix(c, st_tone(tendon[0], tendon[1], tendon[2], t), smoothstep(0.62 - kp, 0.62 + kp, pale));
	c = mix(c, st_tone(dark[0], dark[1], dark[2], t), smoothstep(0.5 - kd, 0.5 + kd, COLOR.a));
	c = mix(c, st_tone(bone[0], bone[1], bone[2], s.b + 0.06), smoothstep(0.5 - kb, 0.5 + kb, is_bone));
	float ki = clamp(fwidth(s.r) * 0.7, 0.01, 0.5);
	float left = 1.0 - smoothstep(0.5 - ki, 0.5 + ki, s.r);
	st_wounded(c, left);
	float ink = (1.0 - left) * (1.0 - burn * smoothstep(6.0, 12.0, -VERTEX.z));
	c = mix(c, mix(over.rgb, vec3(1.0), burn), max(over.a, burn));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = s.g;
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * red * (1.0 - 0.85 * burn);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(st_v, 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * (max(burn * 0.75, over.a * 0.70) + (lit * 0.5 + 0.006) * (1.0 - burn));   // (a breath of its own light: in the dark it still has its colour)
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.35);   // (a torch would turn its flesh into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
