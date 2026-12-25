shader_type spatial;
// What is under his hide (his last phase): the same sheets, and over them the threads of his muscles, drawn along each of them; pale where a tendon ends.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/wounds.gdshaderinc"
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float burn = 0.0;                         // it burns red, "only dodge": its paint goes white under the red, only its lines stay black
instance uniform vec4 over : source_color = vec4(0.0);     // a colour laid over its paint (that red, the white of your hit): alpha = how much. FighterFeel sets both
uniform vec3 high : source_color = vec3(0.95, 0.90, 0.77);
uniform vec3 base : source_color = vec3(0.86, 0.77, 0.60);
uniform vec3 low : source_color = vec3(0.60, 0.47, 0.42);
uniform vec3 cord : source_color = vec3(0.17, 0.12, 0.13);
uniform vec3 cord_high : source_color = vec3(0.52, 0.42, 0.38);
instance uniform float shift = 0.0;
instance uniform float floor_y = -100000.0;   // nothing of him shows under this height
instance uniform float lit = 0.0;
varying float world_y;
varying vec3 way;
void vertex() {
	st_on = VERTEX;
	st_out = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
varying float st_strokes;
uniform vec3 tendon : source_color = vec3(0.80, 0.67, 0.55);
uniform vec3 tendon_low : source_color = vec3(0.50, 0.37, 0.35);
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	if (world_y < floor_y) { discard; }
	vec4 s = texture(sheet, UV2);
	float k = max(fwidth(s.b), 0.004);
	vec3 c = mix(low, base, smoothstep(0.36 - k, 0.36 + k, s.b));
	c = mix(c, high, smoothstep(0.66 - k, 0.66 + k, s.b));
	vec2 uv = UV + vec2(shift * 0.37, shift);
	float wave = st_noise(vec2(uv.x * 9.0, uv.y * 4.0)) * 1.6;
	float threads = st_noise(vec2(uv.x * 42.0 + wave, uv.y * 2.6)), far = smoothstep(0.10, 0.32, fwidth(uv.x) * 42.0);
	float kt = clamp(fwidth(threads), 0.01, 0.4);
	float line = (1.0 - smoothstep(0.27 - kt, 0.27 + kt, threads)) * (1.0 - far);   // (a black thread; from afar they'd be specks: gone)
	float band = st_noise(vec2(uv.x * 17.0 + wave * 0.6 + 4.0, uv.y * 1.5)), kb = clamp(fwidth(band), 0.01, 0.4);
	c = mix(low, base, smoothstep(0.40 - kb, 0.40 + kb, band + (s.b - 0.5) * 0.5));
	c = mix(c, high, smoothstep(0.70 - kb, 0.70 + kb, band + (s.b - 0.5) * 0.5));
	float pale = COLOR.b + (band - 0.5) * 0.7, kp = clamp(fwidth(pale), 0.01, 0.4);
	c = mix(c, mix(tendon_low, tendon, smoothstep(0.5 - kb, 0.5 + kb, band)), smoothstep(0.60 - kp, 0.60 + kp, pale));
	s.r = mix(s.r, s.r - 0.14, smoothstep(0.004, 0.012, fwidth(uv.x)));   // (from afar only the big black shapes stay)
	s.r = max(s.r, line);
	float cords = smoothstep(0.3, 0.6, COLOR.a);
	c = mix(c, mix(cord, cord_high, smoothstep(0.45, 0.55, way.y)), cords);
	float ki = clamp(fwidth(s.r) * 0.7, 0.01, 0.5);
	float left = 1.0 - smoothstep(0.5 - ki, 0.5 + ki, s.r) * (1.0 - cords);
	st_wounded(c, left);
	float ink = (1.0 - left) * (1.0 - burn * smoothstep(4.0, 9.0, -VERTEX.z));
	c = mix(c, mix(over.rgb, vec3(1.0), burn) * mix(1.0, 0.30, cords), max(over.a, burn));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = mix(s.g, 0.5, cords);
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	ALBEDO = c * red * (1.0 - 0.85 * burn);
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(st_v, 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * max(max(burn * 0.75, over.a * 0.70), 0.0);
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
