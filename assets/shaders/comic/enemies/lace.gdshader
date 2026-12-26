// Written by tools/comic/writer from res://assets/shaders/wedding_cloth.gdshader: don't change it here. (made from: f55bfedced61306e789549edc20bcc68)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// The clothes of the VOW that hang loose: her lace (its skirt, its train, its veil) and the tails of his coat. It sways with
// them and lies on the floor. Baked in: UV = metres on the cloth; colour r = how near its torn end, g = light that reaches it,
// b = how far it hangs (0 = sewn on, 1 = its end), a = how thickly it's embroidered.
#include "res://assets/shaders/noise2.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.52, 0.47, 0.38, 1.0);
uniform vec4 colour_b : source_color = vec4(0.17, 0.12, 0.085, 1.0);   // rot, old stains
uniform vec4 end_colour : source_color = vec4(0.05, 0.035, 0.03, 1.0); // its torn ends
uniform bool lace = true;                                              // holes: a net with flowers in it
uniform float net : hint_range(5.0, 120.0) = 34.0;                     // meshes in a metre
uniform float flowers : hint_range(1.0, 30.0) = 5.2;                 // flowers in a metre
uniform float torn : hint_range(0.0, 1.0) = 0.5;
uniform float rim : hint_range(0.0, 2.0) = 0.25;
uniform vec3 rim_colour : source_color = vec3(0.75, 0.68, 0.60);
instance uniform float shift = 0.0;
instance uniform vec3 blow = vec3(0.0);        // how it's blown back as they go, their own space (1 = as far as it hangs)
instance uniform float ground = -1000.0;       // the floor, in its own space
instance uniform vec4 glow : source_color = vec4(0.0);   // what it glows in now (red: only dodge, light blue: open), alpha = how much

varying vec3 at;

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	at = VERTEX;
	float hang = COLOR.b;
	float t = TIME * 1.3 + shift;
	float strong = min(length(blow), 1.6);
	vec3 p = VERTEX;
	p += blow * hang * hang * 0.9;
	p.x += hang * (sin(t * 1.1 + p.y * 3.1 + (VERTEX.x + VERTEX.z) * 2.0) * 0.020 + sin(TIME * 9.0 + (VERTEX.x + VERTEX.z) * 7.0 - hang * 6.0) * 0.045 * strong);
	p.z += hang * (cos(t * 0.9 + p.y * 2.3 + (VERTEX.x + VERTEX.z) * 3.0) * 0.020 + sin(TIME * 8.0 + (VERTEX.x + VERTEX.z) * 9.0 - hang * 7.0) * 0.045 * strong);
	if (p.y < ground) {
		p.y = ground + 0.010 + 0.012 * (0.5 + 0.5 * sin((VERTEX.x + VERTEX.z) * 21.0 + VERTEX.y * 9.0));
	}
	VERTEX = p;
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

	float strips = abs(noise(vec2(at.x + at.z, at.y * 0.16) * 7.0) * 2.0 - 1.0) * 0.62 + noise(vec2((at.x + at.z) * 26.0, at.y * 2.5)) * 0.38;
	float end = 0.50 - (COLOR.r * 1.22 - strips * smoothstep(0.0, 0.55, COLOR.r) * 0.95 * (0.5 + torn));
	if (end < 0.0) { discard; }
	ink_of = max(ink_of, 0.5 + (0.045 - end) * 8.0 * step(0.05, COLOR.r));   // (a line where it's torn off)
	if (!FRONT_FACING) { c = st_tone(st_a[0], st_a[1], st_a[2], t - 0.26); }
	float glows = min(glow.a * 1.8, 1.0);   // (nothing is laid over cloth: its rig says what it glows in)
	more = glow.rgb * glows;
	c *= 1.0 - glows;
	as_light = 0.55 * glows;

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
