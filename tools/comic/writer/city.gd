extends RefCounted
## VERTIGO in the comic. Every building keeps its own picture (the game's shaders in assets/shaders/city/), but in flat paint: windows and signs shine by themselves, dirt is a
## few flat patches, and strokes of a pen lie on it (assets/textures/comic/places/: a sheet for walls, stone, iron, wood, flesh, cloth, leaves, grass).
## The black line round everything that's painted on a wall comes from the last pass (screen.gdshaderinc, `town`).
const TILES := {"city_wall": 8.0, "city_stone": 8.0, "city_iron": 8.0, "city_wood": 6.0, "city_flesh": 6.0, "city_cloth": 6.0, "park_leaf": 5.0, "park_grass": 5.0}   # metres (T in places.js)
# which strokes lie on what (all the others: city_wall; "": none)
const HANDS := {
	"street": "city_stone", "old_wall": "city_stone", "garden_wall": "city_stone", "dig_site": "city_stone", "fossils": "city_stone", "arrivals_floor": "city_stone", "office_floor": "city_stone", "soap": "",
	"iron_part": "city_iron", "glass_wall": "city_iron", "rocket_tower": "city_iron", "vending_machine": "city_iron", "elevators": "city_iron", "drawer_flats": "city_iron", "riding_up": "city_iron", "copier": "city_iron", "arrivals_ceiling": "city_iron",
	"block_tower": "city_wood", "dig_things": "city_wood", "crayon_tower": "city_wood", "tall_things": "city_wood",
	"meat_house": "city_flesh", "teeth_house": "city_flesh", "hands_tower": "city_flesh", "tongue": "city_flesh", "committee": "city_flesh", "bath_thing": "city_flesh", "hung_skin": "city_flesh", "far_thing": "",
	"committee_suit": "city_cloth", "big_bed": "city_cloth", "knitted_house": "city_cloth", "soul_club": "city_cloth", "ice_cream_tower": "city_flesh",
}
const MOVES := ["bath_thing", "far_thing", "hung_skin", "riding_up", "tongue", "big_lamp"]   # (what isn't one with the city: its strokes go along with it)

const SURFACE_HEAD := """
varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
"""
const SURFACE_END := """
	{
		const vec3 LUM = vec3(0.3, 0.6, 0.1);
		// what shines by itself is paint too, always lit
		float st_lp = dot(ALBEDO, LUM), st_lg = dot(EMISSION, LUM);
		float st_g = st_lg / max(st_lp * 0.45 + st_lg, 0.0005) * smoothstep(0.004, 0.012, st_lg), st_kg = clamp(fwidth(st_g) * 0.7, 0.01, 0.3);
		float st_on = smoothstep(0.5 - st_kg, 0.5 + st_kg, st_g);
		vec3 st_c = mix(ALBEDO + EMISSION * 0.5, EMISSION, st_on);
		float st_l = max(dot(st_c, LUM), 0.0002);
		float st_far = min(fwidth(st_lg) * 0.8, 0.8) * st_on * smoothstep(0.03, 0.08, length(fwidth(st_at)));   // (a thin light from far stays as strong as from near)
		vec3 st_hue = max(mix(vec3(1.0), st_c / st_l, mix(1.18, 0.92, smoothstep(0.25, 0.55, st_l))), 0.0);
		float st_red = smoothstep(2.2, 4.0, st_c.r / max(max(st_c.g, st_c.b), 0.0005)) * (1.0 - st_on);   // (red paint: darker and wine, bright red is only for "dodge")
		st_l = st_l * mix(1.0, 0.62, st_red) + st_far;
		st_hue = mix(st_hue, st_hue * vec3(0.80, 1.0, 1.0) + vec3(0.0, 0.10, 0.22), st_red);
		// flat steps, each a little lighter than the last (never enough for a line between two)
		float st_s = log2(max(sqrt(st_l), 0.03)) / 0.34, st_f = floor(st_s), st_ks = clamp(fwidth(st_s) * 0.7, 0.02, 0.5);
		float st_v = exp2((st_f + smoothstep(0.5 - st_ks, 0.5 + st_ks, st_s - st_f)) * 0.34);
		st_v = mix(st_v * 1.12 + 0.09, clamp(st_v * 1.08, 0.30, 1.0), st_on);
		// the pen
		float st_ink = 0.0;
		st_hatch = 0.5;
		if (STROKES) {
			vec3 st_n3 = normalize(st_way), st_w = abs(st_n3);
			vec2 st_p = (st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? vec2(st_at.z, -st_at.y) : vec2(st_at.x, -st_at.y)) / TILE;
			vec4 st_t = texture(st_sheet, st_p);
			float st_foot = length(fwidth(st_at)), st_calm = smoothstep(0.016, 0.040, st_foot), st_simple = smoothstep(0.020, 0.075, st_foot);
			float st_k = clamp(fwidth(st_t.r) * 0.8, 0.004, 0.45);
			st_ink = smoothstep(0.5 - st_k, 0.5 + st_k, st_t.r) * (1.0 - st_simple);
			float st_dark = 0.02 + 0.14 * smoothstep(-0.25, -0.7, st_n3.y) + 0.14 * smoothstep(0.1, -0.5, dot(st_n3, SUN)) + st_more;
			if (BLOCK && st_w.y < 0.62) {   // (a wall: darker at its foot, under its top edge and along its corners)
				st_dark += 0.42 * smoothstep(min(1.5, UV2.y * 0.4), 0.0, UV.y) + 0.26 * smoothstep(0.9, 0.1, UV2.y - UV.y) * step(1.6, UV2.y) + 0.22 * smoothstep(0.7, 0.0, UV2.x * 0.5 - abs(UV.x)) * step(2.0, UV2.x);
			}
			st_dark *= mix(0.25, 1.0, smoothstep(0.62, 0.46, st_v));   // (light paint is a face, a sign, a tooth: hardly a stroke on it)
			float st_kh = clamp(fwidth(st_t.a) * 0.7, 0.02, 0.5);
			st_ink = max(st_ink, (1.0 - smoothstep(st_dark - st_kh, st_dark + st_kh, st_t.a)) * smoothstep(0.04, 0.10, st_dark) * (1.0 - st_calm));
			st_v *= mix(1.0, 0.72, smoothstep(0.12, 0.7, st_dark) * st_calm * (1.0 - st_on));      // (far away: a darker tone instead of strokes)
			float st_kt = clamp(fwidth(st_t.b) * 0.7, 0.01, 0.12), st_kp = clamp(fwidth(st_t.g) * 0.8, 0.004, 0.45);
			st_v *= mix(1.0, mix(0.93, 1.07, smoothstep(0.5 - st_kt, 0.5 + st_kt, st_t.b)), 1.0 - st_on);
			st_v *= mix(1.0, 1.22, smoothstep(0.5 - st_kp, 0.5 + st_kp, st_t.g) * (1.0 - st_simple) * (1.0 - st_on));
			st_ink *= 1.0 - st_on;
			st_hatch = st_t.a;
		}
		float st_left = 1.0 - st_ink;
		vec3 st_out = st_hue * st_v * st_v;
		st_shine = 0.0;
		ALBEDO = st_out * (1.0 - st_on) * st_left * st_left;
		EMISSION = st_out * max(st_on, 0.36 * smoothstep(0.10, 0.16, st_g) * st_left * st_left);   // (light that falls on it from something the game paints there: the lava)
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;
		st_true = normalize(st_n);
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
"""
const LIGHT := """
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.70, 1.30, st_hatch);
}
"""
# The pond: flat deep water, two tones, pale rings of ripples that drift.
const WATER := """shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
varying vec3 at;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz * vec2(0.55, 0.80);
	float w = n2(p + TIME * vec2(0.10, 0.06)) * 0.7 + n2(p * 2.1 - TIME * 0.12) * 0.3, k = clamp(fwidth(w), 0.002, 0.2);
	float deep = smoothstep(0.52 - k, 0.52 + k, w), far = smoothstep(0.03, 0.12, k);
	float line = (1.0 - smoothstep(0.012, 0.012 + k, abs(w - 0.62))) * step(0.42, n2(p * 1.3 + 40.0)) * (1.0 - far);
	vec3 c = mix(vec3(0.010, 0.075, 0.130), vec3(0.018, 0.125, 0.190), deep);
	c = mix(c, vec3(0.045, 0.200, 0.265), line);
	ALBEDO = c;
	SPECULAR = 0.0;
	ROUGHNESS = sqrt(dot(c, vec3(0.3, 0.6, 0.1))) * 0.48;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_PLACE, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
"""
# Dirt in the game is soft clouds: here a few patches with an edge.
const FBM := """float fbm(vec2 p) {
	return n2(p) * 0.5 + n2(p * 2.03 + 7.1) * 0.27 + n2(p * 4.1 + 3.7) * 0.15 + n2(p * 8.3 + 1.9) * 0.08;
}"""
const FLAT_FBM := """float fbm(vec2 p) {
	float v = n2(p) * 0.66 + n2(p * 2.03 + 7.1) * 0.34, k = clamp(fwidth(v) * 0.7, 0.004, 0.2);
	return 0.40 + 0.12 * smoothstep(0.40 - k, 0.40 + k, v) + 0.12 * smoothstep(0.62 - k, 0.62 + k, v);
}"""
# What needs its own word before it's dressed: [this, becomes this].
const FIRST := {
	# (leaves and blocks from far: their tone, not a line round each)
	"old_wall": [["clamp(1.4 - px * 8.0, 0.0, 1.0)", "clamp(1.5 - px * 45.0, 0.0, 1.0)"], ["c *= 0.35 + 0.65 * smoothstep(0.0, 0.06 + px, d);", "c *= mix(0.80, 0.30 + 0.70 * smoothstep(0.0, 0.05 + px, d), clamp(1.8 - px * 36.0, 0.0, 1.0));"]],
	"iron_part": [["rust.rgb * (0.5 + 0.8 * n2(p * 14.0))", "mix(rust.rgb, iron.rgb, 0.45 + 0.42 * smoothstep(0.1, 0.4, iron.r))"]],
	"office_walls": [["mix(smoothstep(0.25, 0.55, slat), 0.66,", "mix(smoothstep(0.10, 0.26, slat), 0.80,"]],
	"street": [["vec3(0.018, 0.018, 0.022)", "vec3(0.0006)"], ["(vec2(n2(p * 5.0 + TIME * 0.9), n2(p * 5.0 - TIME * 0.8 + 20.0)) - 0.5) * 0.035", "(vec2(n2(p * 1.7 + TIME * 0.35), n2(p * 1.7 - TIME * 0.3 + 20.0)) - 0.5) * 0.030"], ["	float rough = mix(0.58 + 0.25 * grime, 0.14, pool);", "	float rough = 0.5;\n	st_more = pool > 0.5 ? 0.0 : 0.34 * smoothstep(0.24, 0.0, hex.x * slab) * step(0.0, dot(p / slab - hex.yz, vec2(0.6, 0.8))) + 0.10 * step(0.62, own);   // (each stone: strokes along its dark side)"],
		["(vec2(n2(p * 9.0), n2(p * 9.0 + 30.0)) - 0.5) * 0.12", "vec2(0.0)"]],
}
# What isn't a surface: the sky, light in the air, steam. Flat shapes with an edge.
const AIR := {
	"sky": [["	float t = y;\n", "	float t = y + (textureLod(noise, vec2(atan(d.z, d.x) / TAU * 5.0, y * 1.2), 3.0).r - 0.5) * 0.16 + (textureLod(noise, vec2(atan(d.z, d.x) / TAU * 23.0, y * 5.0), 2.0).r - 0.5) * 0.03;\n	t = max(floor(t * 9.0 + 0.5) / 9.0, 0.0);\n"],
		["float n = texture(noise, uv + (q - 0.5) * 2.0 * vein_warp + vec2(clock * 0.004)).r;", "float n = textureLod(noise, uv * vec2(0.20, 0.34) + (q - 0.5) * 0.35 * vein_warp + vec2(clock * 0.004), 2.5).r * 0.86 + textureLod(noise, uv * 0.9, 2.0).r * 0.14;"],
		["float line = pow(ridge, vein_thin) * cover;", "float line = step(0.88, ridge) * step(0.12, cover) * 0.12;"],
		["float haze = pow(ridge, vein_thin * 0.2) * 0.06 * cover;", "float haze = step(0.66, ridge) * 0.12 * step(0.05, cover);"],
		["mix(vein_a, vein_b, smoothstep(0.62, 0.72, q.x + (vein_mix - 0.3)))", "mix(vein_a, vein_b, step(0.67, q.x + (vein_mix - 0.3)))"],
		["float lit = smoothstep(0.45, 0.75, n);", "float lit = step(0.50, n) * 0.45 + step(0.60, n) * 0.55;"],
		["(0.75 + 0.5 * crater)", "(crater > 0.55 ? 1.05 : crater > 0.42 ? 0.80 : 0.55)"],
		["c += halo_color * exp(-ang / max(moon_halo * moon_size * 3.0, 0.001)) * moon * (1.0 - eclipse * 0.6);", "float st_o = exp(-ang / max(moon_halo * moon_size * 3.0, 0.001)) + (crater - 0.5) * 0.06;\n		c += halo_color * (st_o > 0.40 ? 0.42 : st_o > 0.20 ? 0.22 : st_o > 0.08 ? 0.08 : 0.0) * moon * (1.0 - eclipse * 0.6);"]],
	"light_beam": [["ALBEDO = tint.rgb * power * facing * facing * along * outside", "float st_e = facing > 0.72 ? 0.62 : facing > 0.34 ? 0.34 : 0.0;\n	ALBEDO = tint.rgb * power * st_e * (floor(along * 5.0 + 0.6) / 5.0) * outside"]],
	"updraft": [["	float bands = 0.5 + 0.5 * sin((UV.y * 9.0 + TIME * speed * 6.0));", "	float st_x = abs(UV.x * 2.0 - 1.0), bands = step(0.35, sin(UV.y * 11.0 + TIME * speed * 6.0 + st_x * st_x * 2.2));"],
		["float edge = pow(1.0 - abs(UV.x * 2.0 - 1.0), 0.6);", "float edge = step(st_x, 0.93) * 0.5 + step(st_x, 0.55) * 0.5;"], ["(0.05 + 0.14 * bands)", "(0.03 + 0.09 * bands)"]],
	"steam": [["	ALPHA = a * thick * smoothstep(0.8, 3.0, away);", "	float st_a = shape * (0.35 + 0.65 * puffs) * smoothstep(0.0, 0.10, p.y) * smoothstep(1.0, 0.45, p.y), st_k = clamp(fwidth(st_a), 0.004, 0.1);\n	ALBEDO = mix(vec3(0.004, 0.004, 0.006), tint.rgb * (st_a > 0.34 ? 0.95 : 0.62), smoothstep(0.17 - st_k, 0.17 + st_k, st_a));\n	ALPHA = smoothstep(0.13 - st_k, 0.13 + st_k, st_a) * 0.80 * smoothstep(0.8, 3.0, away);"]],
}
