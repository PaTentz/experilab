// Written by tools/comic/writer from res://assets/shaders/old_wood.gdshader: don't change it here. (made from: 81e5c5fbdedfb3291aba513b4fe4b134)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// Old boards that were painted once: the paint cracks and peels, worst at the feet and edges. Grain runs up (Y).
// Vertex colour: red = its worn edges, green = light that reaches it.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 paint : source_color = vec4(0.075, 0.105, 0.085, 1.0);
uniform vec4 paint_old : source_color = vec4(0.16, 0.05, 0.035, 1.0);     // the coat under it
uniform vec4 wood : source_color = vec4(0.20, 0.145, 0.10, 1.0);
uniform vec4 wood_dark : source_color = vec4(0.045, 0.030, 0.022, 1.0);
uniform float painted : hint_range(0.0, 1.0) = 0.6;                      // how much of it is left
uniform float foot_rot : hint_range(0.0, 4.0) = 1.2;                     // metres up from its foot that are black with rot
uniform bool lying = false;                                              // its grain runs sideways (X)

varying vec3 at;
varying vec3 way;

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	at = lying ? VERTEX.yxz : VERTEX;
	way = lying ? NORMAL.yxz : NORMAL;
}

vec3 tri(vec3 p, vec3 w) {
	return texture(stone, p.zy).rgb * w.x + texture(stone, p.xz).rgb * w.y + texture(stone, p.xy).rgb * w.z;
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

	c = mix(st_tone(st_a[0], st_a[1], st_a[2], t * 2.0), st_tone(st_b[0], st_b[1], st_b[2], t * 2.0 - 1.0), st_past(t, 0.5));   // (bare wood under a half, the paint that's left on it over it)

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
