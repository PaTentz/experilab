// Written by tools/comic/writer from res://assets/shaders/hide.gdshader: don't change it here. (made from: 2bae44dc5f0bb3f5aa89a6013d58f661)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
// An empty skin (tools/bodies/hide.js): it waves as it flies, folds shut round what it catches, lies
// crumpled on the floor. Baked in: UV = where on the skin (metres, x across, y from head to tail);
// colour r = how far inside its torn edge (0.5 = the edge), g and b = blotches.
#include "res://assets/shaders/noise2.gdshaderinc"

uniform vec4 skin : source_color = vec4(0.46, 0.33, 0.25, 1.0);
uniform vec4 old_skin : source_color = vec4(0.17, 0.10, 0.075, 1.0);   // its blotches, its edges
uniform vec4 raw : source_color = vec4(0.36, 0.028, 0.025, 1.0);       // the inside of it
uniform vec4 blood : source_color = vec4(0.12, 0.004, 0.006, 1.0);
uniform float rim : hint_range(0.0, 2.0) = 0.4;
uniform bool whole = false;                  // claws and teeth: no torn edge, bone
instance uniform float shift = 0.0;
instance uniform float wave = 1.0;           // how much it waves
instance uniform float wrap = 0.0;           // 0 = spread, 1 = folded shut toward its inside
instance uniform float flop = 0.0;           // 1 = lying crumpled

varying vec3 at;

vec3 bend(vec3 p, float t) {
	float side = abs(p.x);
	float out_ = smoothstep(0.1, 1.5, side);
	float tail = smoothstep(-0.9, 1.6, p.z);
	float fly = wave * (1.0 - wrap * 0.8) * (1.0 - flop);
	fly *= mix(0.3, 1.0, smoothstep(-1.1, -0.4, p.z));   // (its face keeps still)
	p.y += fly * (sin(p.z * 2.6 - t * 7.0) * mix(0.05, 0.24, tail) + sin(t * 6.0 - side * 2.2) * 0.34 * out_ + sin(p.z * 8.0 - t * 13.0 + side * 5.0) * 0.035);
	p.y += flop * ((noise(p.xz * 2.3 + shift) - 0.35) * 0.34 + (noise(p.xz * 6.0 + shift) - 0.5) * 0.10 + sin(t * 17.0 + side * 6.0) * 0.015);
	p.xz *= 1.0 - flop * 0.16;
	float k = wrap * 1.5 + 0.0001;
	float a = p.x * k;
	p = vec3(sin(a) / k + sin(a) * p.y, (cos(a) - 1.0) / k + cos(a) * p.y, p.z);
	float kz = wrap * 0.55 + 0.0001;
	float b = p.z * kz;
	return vec3(p.x, (cos(b) - 1.0) / kz + cos(b) * p.y, sin(b) / kz + sin(b) * p.y);
}

void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	float t = TIME + shift;
	at = VERTEX + shift;
	vec3 n = NORMAL;
	vec3 x = normalize(cross(vec3(0.0, 0.0, 1.0), n) + vec3(1e-5));
	vec3 z = cross(n, x);
	vec3 p = bend(VERTEX, t);
	vec3 dx = bend(VERTEX + x * 0.03, t) - p;
	vec3 dz = bend(VERTEX + z * 0.03, t) - p;
	vec3 m = normalize(cross(dz, dx));
	NORMAL = dot(m, n) < -0.9 && wrap < 0.1 ? -m : m;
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

	vec2 on = (UV - 0.5) * 4.2;
	float torn_ = COLOR.r - (0.5 + (noise(on * 31.0 + shift) - 0.5) * 0.30);
	if (torn_ < 0.0) { discard; }
	bool in_side = !FRONT_FACING;
	ink_of = max(in_side ? s.g : s.r, 0.5 + (0.055 - torn_) * 9.0);   // (a line round its torn edge)
	st_strokes = 0.5 + (s.b - 0.5) * 0.6;
	if (in_side) { c = st_tone(st_b[0], st_b[1], st_b[2], t); }
	own_light = 0.02;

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
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.08);   // (a torch would turn its paint into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
