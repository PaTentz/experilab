shader_type spatial;
// The inside of a drawn body: torn ends, holes, guts, lumps (assets/models/gore). Threads of ink along the meat, flat tones between them, pale where COLOR.r is bone.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
uniform vec3 low : source_color = vec3(0.10, 0.025, 0.045);
uniform vec3 base : source_color = vec3(0.24, 0.060, 0.080);
uniform vec3 high : source_color = vec3(0.46, 0.180, 0.180);
uniform vec3 bone : source_color = vec3(0.80, 0.70, 0.55);
uniform float threads = 34.0;   // how many threads a metre has, across. More = finer meat
instance uniform float shift = 0.0;
instance uniform float floor_y = -100000.0;
varying float world_y;

void vertex() { world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }

void fragment() {
	if (world_y < floor_y) { discard; }
	vec2 uv = UV + vec2(shift * 0.37, shift);
	float wave = comic_noise(uv * vec2(9.0, 4.0)) * 1.6;
	float line = comic_noise(vec2(uv.x * threads + wave, uv.y * 3.0)), far = smoothstep(0.10, 0.32, fwidth(uv.x) * threads);
	float kt = clamp(fwidth(line), 0.01, 0.4);
	float ink = (1.0 - smoothstep(0.27 - kt, 0.27 + kt, line)) * (1.0 - far);
	float band = comic_noise(vec2(uv.x * 15.0 + wave * 0.6 + 4.0, uv.y * 1.8));
	vec3 c = comic_tone(low, base, high, band * 0.75 + COLOR.g * 0.25);
	c = mix(c, bone, step(0.5, COLOR.r));
	st_strokes = band;
	vec3 a;
	float r;
	comic_paint(c, 1.0 - ink, a, r);
	ALBEDO = a;
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
