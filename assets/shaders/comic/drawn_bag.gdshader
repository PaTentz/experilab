shader_type spatial;
// A skin that fills with air (Windbag), drawn by hand twice on one layout: loose, with its folds (sheet), and taut, with its veins (taut). `full` goes from the
// one to the other. The rest is as in drawn_body.gdshader: red = ink, green = the brush strokes light breaks up into, blue = how light the paint is;
// COLOR.a says which of its materials a spot is.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D taut : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 low[8] : source_color;    // each material's paint in the dark places
uniform vec3 base[8] : source_color;   // its own colour
uniform vec3 high[8] : source_color;   // where it catches the light
uniform float glow[8];
uniform vec3 gleam : source_color = vec3(1.0, 0.97, 0.84);   // the light on it when it's stretched
uniform vec3 thin = vec3(1.14, 0.98, 0.58);   // its paint times this when it's stretched
uniform vec3 raw_low : source_color = vec3(0.085, 0.020, 0.040);
uniform vec3 raw_high : source_color = vec3(0.30, 0.070, 0.090);
uniform float cut_size = 0.42;
instance uniform float full = 0.0;     // 0 = loose, 1 = stretched tight
instance uniform vec3 sway = vec3(0.0);   // metres its top hangs over to one side
instance uniform float flaps = 0.0;    // metres its loose skin flaps in the air
instance uniform float burn = 0.0;     // (these as in drawn_body.gdshader)
instance uniform vec4 over : source_color = vec4(0.0);
instance uniform float cuts = 0.0;
instance uniform float floor_y = -100000.0;
instance uniform float shift = 0.0;
varying vec3 at;
varying vec3 out_way;
varying float world_y;
varying vec3 seen_out;   // which way it faces, as you see it

void vertex() {
	at = VERTEX;
	out_way = NORMAL;
	st_on = VERTEX;
	st_out = NORMAL;
	float h = max(VERTEX.y, 0.0) * 0.4;
	VERTEX += sway * h * h;
	vec3 off = COLOR.a < 0.05 ? NORMAL : normalize(at - vec3(0.0, 1.2, 0.0));   // (what sits on the skin goes with it, and keeps its shape)
	VERTEX += off * flaps * (0.6 * sin(dot(at, vec3(3.1, 4.3, 2.7)) - TIME * 31.0) + 0.4 * sin(dot(at, vec3(-5.0, 2.1, 6.3)) + TIME * 43.0));
	seen_out = MODELVIEW_NORMAL_MATRIX * NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < floor_y) { discard; }
	float tight = smoothstep(0.15, 0.80, full);
	vec4 s = mix(texture(sheet, UV), texture(taut, UV), tight);
	int i = clamp(int(COLOR.a * 10.0 + 0.5), 0, 7);
	vec3 c = comic_tone(low[i], base[i], high[i], s.b);
	float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
	if (i == 0 && tight > 0.0) {   // (thin: a warmer yellow; and the light on it: one long curved spot and a small one, as on a balloon)
		c = mix(c, c * thin, tight);
		vec2 n = normalize(seen_out).xy;
		float r = length(n), a = atan(n.y, n.x) - 2.25;
		float d = min(length(vec2(a / 0.46, (r - 0.66) / (0.075 * sqrt(max(1.0 - a * a * 3.2, 0.05))))) - tight, length(vec2((a + 0.68) / 0.10, (r - 0.66) / 0.055)) - tight), k = max(fwidth(d), 0.01);
		c = mix(c, gleam, 1.0 - smoothstep(-k, k, d));
	}
	if (cuts > 0.0) {
		float cut = comic_cuts(at, normalize(out_way), cut_size, cuts), kc = max(fwidth(cut), 0.0005), rim = cut_size * 0.022;
		c = mix(c, mix(raw_high, raw_low, smoothstep(rim * 2.2 - kc, rim * 2.2 + kc, cut + (s.g - 0.5) * rim * 2.0)), step(0.0, cut));
		left = mix(left, 1.0, step(rim, cut)) * (1.0 - smoothstep(-rim - kc, -rim + kc, cut) * (1.0 - smoothstep(rim - kc, rim + kc, cut)));
	}
	st_wounded(c, left);
	c = mix(c, mix(over.rgb, vec3(1.0), burn), max(over.a, burn));
	left = mix(left, 1.0, burn * smoothstep(14.0, 30.0, -VERTEX.z));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = mix(s.g, 0.5, i == 0 ? tight * 0.75 : 0.0);
	vec3 a;
	float r;
	comic_paint(c, left, a, r);
	ALBEDO = a * red * (1.0 - 0.85 * burn);
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * left * max(max(glow[i], i == 0 ? mix(0.05, 0.16, tight) : 0.05), max(burn * 0.75, over.a * 0.70));
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
