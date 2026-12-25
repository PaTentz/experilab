extends RefCounted
## What a surface of the game becomes in the comic: big flat colours, its own dents as ink, shadows left to the last pass (screen.gdshaderinc). And what the effects become,
## each in words of its own (SWAPS): [this in the game's shader, becomes this].

const SURFACE_HEAD := """
varying float st_shine;
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
float st_vein(vec2 p) { vec2 q = p + (vec2(st_noise(p * 2.1), st_noise(p * 2.1 + 17.3)) - 0.5) * 0.9 + (vec2(st_noise(p * 7.0), st_noise(p * 7.0 + 5.1)) - 0.5) * 0.16; return st_noise(q) - 0.5; }
// a crack in stone: where a slow noise crosses its middle; `often` a metre; it swells and dies out
float st_crack(vec2 at, float often, float seed) {
	vec2 p = at * often + seed;
	float px = max(length(fwidth(at)), 0.0005), v = st_vein(p), h = 0.03;
	float slope = length(vec2(st_vein(p + vec2(h, 0.0)) - v, st_vein(p + vec2(0.0, h)) - v)) / h * often;
	float away = abs(v) / max(slope, 0.45 * often);
	float wide = (smoothstep(0.46, 0.86, st_noise(p * 0.9 + 40.0)) * (0.30 + 0.9 * st_noise(p * 5.0 + 9.0))) * 0.024 / sqrt(often / 0.42);
	return (1.0 - smoothstep(wide - px * 0.6, wide + px * 0.6, away)) * clamp(wide / px * 1.4, 0.0, 1.0);
}
"""
const SURFACE_END := """
	{
		vec3 c = ALBEDO;
		float st_l = max(dot(c, vec3(0.3, 0.6, 0.1)), 0.0001);
		vec3 st_hue = max(mix(vec3(1.0), c / st_l, IN_WORLD ? 0.15 + 1.4 * smoothstep(0.03, 0.12, st_l) : 1.5), 0.0);
		if (!IN_WORLD) { st_hue *= mix(vec3(1.12, 1.0, 0.76), vec3(1.0), smoothstep(0.2, 0.6, length(c / st_l - 1.0))); }   // (what lives is warm)
		else { st_hue *= mix(vec3(0.86, 0.97, 1.05), vec3(1.0), smoothstep(0.35, 0.9, length(c / st_l - 1.0))); }
		float st_v = floor(pow(st_l, 0.5) * 5.0 + 0.5) / 5.0;
		if (!IN_WORLD) { st_v = mix(st_v, pow(st_l, 0.5), 0.65) * 1.12; }
		else { st_v = mix(st_v, pow(st_l, 0.5), 0.35) * 1.15 + 0.10; }
		float st_cut = smoothstep(IN_WORLD ? 0.86 : 0.66, IN_WORLD ? 0.92 : 0.74, dot(normalize(NORMAL), st_n));   // (its dents and scratches: drawn in black)
		if (ROCK) {   // (the big rough stone of the rooms: its thousand little dents are noise. A few long cracks instead, thick and thin, as a pen does them)
			st_cut = smoothstep(0.50, 0.60, dot(normalize(NORMAL), st_n));
			vec3 st_w = abs(st_way);
			vec2 st_p = st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? st_at.zy : st_at.xy;
			st_cut *= 1.0 - st_crack(st_p, 0.42, 3.0) * 1.0;
			st_cut *= 1.0 - st_crack(st_p + 31.7, 1.10, 11.0) * 0.9;
		}
		float st_raw = IN_WORLD ? 0.0 : smoothstep(0.35, 0.75, (c.r - max(c.g, c.b)) / max(c.r, 0.001));   // (raw meat, blood: dark, never the red that says dodge)
		st_v *= mix(1.0, 0.62, st_raw);
		st_hue = mix(st_hue, vec3(1.0), st_raw * 0.30);
		st_v = max(st_v * mix(0.25, 1.0, st_cut), 0.07);
		st_shine = clamp(METALLIC, 0.0, 1.0) * (1.0 - smoothstep(0.25, 0.7, length(fwidth(st_n))));   // (not on what is only a few dots big, a chain's links: there it is a row of white specks)
		ALBEDO = st_hue * st_v * st_v;
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;      // (how light its own colour is: the screen's pass takes it out again; over a half = drawn by hand)
		NORMAL = normalize(mix(st_n, NORMAL, IN_WORLD ? 0.10 : 0.45));
		st_true = NORMAL;
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
"""
const LIGHT := """
void light() {
	float st_s = pow(max(dot(st_true, normalize(LIGHT + VIEW)), 0.0), 30.0) * st_shine;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(st_true, LIGHT), 0.0) + st_s * 2.0) / PI;
}
"""
# A shot: a solid streak that runs out to a point, white in its middle, black round it. (st_left: how much of it the game has left. ComicEffects says it.)
const STREAK := """
	{
		float st_f = clamp(st_left * mix(1.0, smoothstep(0.0, 1.0, 0.5 - 0.5 * z / max(e, 1e-4)), tail * step(1e-3, e)), 0.0, 1.0);
		if (hang_speed > 0.0) {
			float age = hang_t - (half_len - z) / hang_speed;
			st_f *= hang_fade > 1e-4 ? 1.0 - clamp((age - hang_stays) / hang_fade, 0.0, 1.0) : step(age, hang_stays);
		}
		float st_top = 0.72 * sqrt(st_f) * mix(0.22, 1.0, smoothstep(0.6, 6.0, length(to_mid)));
		float st_x = x - 1.0 + st_top;   // (thin where it leaves the gun: a white balloon there hid him)
		float st_k = min(clamp(fwidth(x), 0.004, 0.3), st_top * 0.12);   // (a very small one: never black all through)
		vec3 st_mid = mix(vec3(1.0, 0.70, 0.18), color.rgb, 0.35);
		ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), st_mid, smoothstep(st_k * 2.2, st_k * 3.2, st_x));
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.97, 0.88), smoothstep(0.24 - st_k, 0.24 + st_k, st_x));
		ALPHA = smoothstep(0.0, st_k, st_x + min(st_k * 2.2 * (st_line - 1.0), 0.97 - st_top)) * step(0.02, st_f);   // (thicker: outward, the streak itself stays)
	}
"""
# The pistol's little screen: the same numbers and the same pulse as the game's, in one flat colour, no lines across it.
const READOUT := [["shader_type spatial;", "shader_type spatial;\nrender_mode unshaded;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""], ["p.x += sin(p.y * 40.0 + TIME * 90.0) * 0.05 * heat;", ""],
	["sin(x * 46.0 - TIME * 70.0) * 0.55 * heat", "(abs(fract(x * 3.5 - TIME * 3.0) * 2.0 - 1.0) - 0.5) * 1.1 * min(heat, 1.0)"], ["(1.0 + 2.5 * abs(beat) + 5.0 * heat)", "(1.6 + 2.5 * abs(beat) + 3.0 * min(heat, 1.0))"],
	["float lines = 0.82 + 0.18 * sin(uv.y * 150.0);", ""], ["ROUGHNESS = 0.18;", "ROUGHNESS = KIND_SHINES;\n\tNORMAL = kind_said(KIND_YOU, normalize(NORMAL));"], ["ALBEDO = glass.rgb;", "ALBEDO = mix(vec3(0.0012), mix(c, vec3(1.0, 0.42, 0.06), 0.6) * (tick >= 0.0 && p.y < -0.6 ? 0.55 : 1.0), smoothstep(0.35, 0.60, d) * step(0.01, edge));"],
	["EMISSION = c * glow * (d * lines * (1.0 + heat) + 0.008) * edge;", ""]]
# A flash: a star with flat points, black round it. (st_warm: out of your pistol: gold and orange, so white stays for "parry now".)
const STAR := """
	{
		float st_asp = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		vec4 st_m = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0));
		vec2 st_o = (SCREEN_UV - 0.5 - st_m.xy / max(st_m.w, 0.001) * 0.5) * vec2(st_asp, 1.0);
		float st_an = atan(st_o.y, st_o.x) * 11.0 / PI;
		float st_r = abs(fract(st_an) - 0.5) * 2.0 * (0.6 + 0.4 * sin(floor(st_an) * 2.7));
		float st_big = mix(mix(0.42, 1.0, smoothstep(0.8, 4.5, length((VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0)).xyz))), 1.0, st_warm);   // (one right in front of you stays small: solid, it hid him)
		float st_x = (1.0 - (1.0 - x) / st_big) * min(shown.a * st_left * 1.3, 1.0) + 0.04 - st_r * 0.30;
		float st_top = min(shown.a * st_left * 1.3, 1.0);
		float st_k = min(clamp(fwidth(x) / st_big * 2.6, 0.008, 0.10), st_top * 0.25);
		vec3 st_out = mix(shown.rgb * 0.8, vec3(1.0, 0.30, 0.02), st_warm), st_mid = mix(mix(vec3(1.0, 0.72, 0.16), shown.rgb, 0.4), vec3(1.0, 0.66, 0.10), st_warm);
		ALBEDO = st_x > mix(0.42, 0.34, st_warm) ? vec3(1.0, 0.97, 0.86) : st_x > mix(0.20, 0.17, st_warm) ? st_mid : st_out;
		ALBEDO = st_x < 0.02 + st_k ? vec3(0.0016, 0.0012, 0.0022) : ALBEDO;
		float st_from = 0.02 + st_k * (1.0 - st_line);   // (thicker: outward)
		ALPHA *= max(step(max(st_from, 0.02), st_x), step(0.0001, x) * step(st_from, st_x)) * step(0.08, st_top);
	}
"""
# Cuts and light. A cut: a black gash, chips of stone round it; burning: red in two flat steps; where the blades come fills up with solid red.
const SLIT := [["render_mode ", "render_mode unshaded, "], ["	vec3 stone = mix(vec3(0.16, 0.155, 0.15), vec3(0.002), in_gash);", "	float st_g = glow + (noise1(m * 14.0 + s) - 0.5) * 0.24 * step(0.01, glow);\n	float st_a = clamp(fwidth(st_g), 0.004, 0.2);\n	float st_wide = smoothstep(0.34 - st_a, 0.34 + st_a, st_g), st_hot = smoothstep(0.72 - st_a, 0.72 + st_a, st_g);"],
	["ALBEDO = mix(stone, vec3(0.0), max(zone, glow));", "vec3 st_c = mix(vec3(0.020, 0.020, 0.026), vec3(0.0016, 0.0012, 0.0022), in_gash);\n	st_c = mix(st_c, colour.rgb * 0.36, step(0.1, zone) * step(zone, 0.5));\n	st_c = mix(st_c, colour.rgb * 0.45, st_wide);\n	st_c = mix(st_c, colour.rgb, max(st_hot, step(0.5, zone)));\n	st_c = mix(st_c, vec3(1.0, 0.80, 0.62), in_gash * step(0.5, heat));\n	ALBEDO = st_c;"],
	["EMISSION = colour.rgb * (zone > 0.5 ? 1.0 : zone) + mix(colour.rgb, vec3(1.0, 0.75, 0.65), in_gash * heat) * glow * 1.8;", ""],
	["ALPHA = clamp(max(max(in_gash, in_chip * 0.85), max(zone, glow * 0.8)), 0.0, 1.0);", "ALPHA = max(max(in_gash, in_chip), max(step(0.5, zone), max(step(0.1, zone) * 0.55, st_wide)));"]]
const WALL_CUT := [["render_mode ", "render_mode unshaded, "], ["ALBEDO = mix(vec3(0.16, 0.16, 0.17), vec3(0.002), open);", "float st_on = shown * (1.0 - drunk);\n	float st_h = halo * st_on + (noise1(m * 11.0 + s) - 0.5) * 0.30 * step(0.02, halo);   // (short strokes of light on the stone round it)\n	float st_a = clamp(fwidth(st_h), 0.004, 0.2);\n	float st_l = smoothstep(0.55 - st_a, 0.55 + st_a, st_h);\n	vec3 st_c = mix(vec3(0.0016, 0.0012, 0.0022), colour * 0.20 * bright, st_l * (1.0 - stone));\n	ALBEDO = mix(st_c, colour * bright * (uneven > 0.78 ? 1.15 : 0.72), open * step(0.5, st_on));"],
	["EMISSION = colour * bright * shown * (1.0 - drunk) * uneven * (open * 1.1 + halo * 0.16);", ""],
	["ALPHA = clamp(max(max(open, stone * 0.8), halo * 0.16 * bright * shown * (1.0 - drunk)), 0.0, 1.0) * smoothstep(0.0, 0.15, shown);", "ALPHA = max(max(open, stone), st_l) * step(0.08, shown);"]]
# The inside of what you cut in two: dark wine flesh with strokes in it, a pale ring of fat, bone in the middle; hot where the blade went through, for a moment.
const FACE := [["void fragment() {", """#include "res://assets/shaders/comic/kind.gdshaderinc"
varying vec3 st_at;
float st_h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float st_noise(vec3 p) { vec3 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(st_h(i), st_h(i + vec3(1, 0, 0)), f.x), mix(st_h(i + vec3(0, 1, 0)), st_h(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(st_h(i + vec3(0, 0, 1)), st_h(i + vec3(1, 0, 1)), f.x), mix(st_h(i + vec3(0, 1, 1)), st_h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { st_at = VERTEX; }
void fragment() {
	float st_out = UV.x + (st_noise(st_at * 14.0) - 0.5) * 0.16, st_mark = st_noise(st_at * 26.0 + 5.0) + (st_noise(st_at * 60.0) - 0.5) * 0.4;"""],
	["ALBEDO = inside_color.rgb + mix(glow_color.rgb, vec3(1.0), white) * rim * glow;", """vec3 st_c = st_mark > 0.56 ? vec3(0.155, 0.030, 0.045) : vec3(0.075, 0.012, 0.024);
	bool st_ink = st_mark < 0.30 || (st_out > 0.17 && st_out < 0.24);
	if (st_out <= 0.17) { st_c = st_mark > 0.4 ? vec3(0.80, 0.68, 0.46) : vec3(0.42, 0.32, 0.22); st_ink = false; }
	if (st_out > 0.84) { st_c = glow > 0.8 ? vec3(1.0, 0.42, 0.06) : vec3(0.56, 0.36, 0.26); st_ink = false; }
	if (UV.x > 0.965 && glow <= 0.8) { st_ink = true; }
	ALBEDO = st_ink ? vec3(0.002, 0.0015, 0.0025) : st_c;
	ROUGHNESS = st_ink ? 0.54 : 0.54 + 0.22 * clamp(sqrt(dot(st_c, vec3(0.3, 0.6, 0.1))), 0.10, 1.0);
	NORMAL = kind_said(KIND_ENEMY, normalize(NORMAL));"""]]
# (fewer flakes off a burning body, bigger, in three flat colours)
const FLAKES := [["uniform float now = 0.0;", "#include \"res://assets/shaders/comic/kind.gdshaderinc\"\nuniform float now = 0.0;"], ["INSTANCE_CUSTOM.w * (1.0 - age * age)", "(INSTANCE_CUSTOM.z > 0.35 ? 0.0 : 2.0) * INSTANCE_CUSTOM.w * (1.0 - age * age)"],
	["ALBEDO = mix(vec3(0.025, 0.02, 0.02), fire.rgb * glow, heat);", "ALBEDO = heat > 0.72 ? vec3(1.0, 0.82, 0.42) * 1.6 : heat > 0.25 ? vec3(1.0, 0.36, 0.03) : vec3(0.0016, 0.0012, 0.0022);\n	ROUGHNESS = KIND_SHINES;\n	NORMAL = kind_said(KIND_FLIES, vec3(0.0, 0.0, 1.0));"]]
## A body that burns away: it burns in its own drawing (ComicPieces.burns_as tells it which), black ahead of the fire, the fire two flat colours with an edge.
const BURNS := [["render_mode cull_disabled;", "render_mode cull_disabled, ambient_light_disabled;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""],
	["varying vec3 at;", """varying vec3 at;
varying float st_strokes;
vec3 st_tone(vec3 a, vec3 b, vec3 c, float t) { float k = clamp(fwidth(t), 0.004, 0.4); return mix(mix(a, b, smoothstep(0.36 - k, 0.36 + k, t)), c, smoothstep(0.66 - k, 0.66 + k, t)); }
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int st_drawn = 0;      // 1: a body with up to 8 paints (which one: COLOR.a), 2: one paint, 3: raw flesh (enemies/raw: meat, tendon, bone, dark)
uniform vec3 st_low[8] : source_color;
uniform vec3 st_mid[8] : source_color;
uniform vec3 st_high[8] : source_color;"""],
	["float n = noise(p) * 0.55 + noise(p * 2.3) * 0.28 + noise(p * 5.1) * 0.17;", "float n = noise(p * 0.7) * 0.76 + noise(p * 1.9) * 0.24;   // (one ragged edge, no lace of little holes)"]]
const BURNS_FROM := "	float hot = 1.0 - smoothstep("
const BURNS_END := """	vec4 own = base * texture(base_tex, UV);
	vec3 c = flesh ? mix(base.rgb, bone.rgb * 0.8, step(0.5, COLOR.r)) : own.rgb;
	float left = 1.0, st_g = 0.5;
	if (st_drawn > 0) {
		vec4 s = texture(st_sheet, UV);
		int i = st_drawn == 1 ? clamp(int(COLOR.a * 10.0 + 0.5), 0, 7) : 0;
		float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
		c = st_tone(st_low[i], st_mid[i], st_high[i], s.b);
		if (st_drawn == 3) {
			c = mix(c, st_tone(st_low[1], st_mid[1], st_high[1], s.b), step(0.62, COLOR.b + (s.b - 0.5) * 0.6));
			c = mix(c, st_tone(st_low[3], st_mid[3], st_high[3], s.b), step(0.5, COLOR.a));
			c = mix(c, st_tone(st_low[2], st_mid[2], st_high[2], s.b), step(0.5, COLOR.r));
		}
		left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
		st_g = s.g;
	}
	st_strokes = st_g;
	float st_k = max(fwidth(ahead), 0.0004), st_w = max(line, st_k * 1.5);
	float st_in = 1.0 - smoothstep(st_w - st_k, st_w + st_k, ahead), st_out = 1.0 - smoothstep(st_w * 2.2 - st_k, st_w * 2.2 + st_k, ahead);
	float st_black = st_w * 2.2 + scorch * (0.35 + 0.9 * st_g);
	left *= FRONT_FACING || st_drawn == 2 ? smoothstep(st_black - st_k, st_black + st_k, ahead) : 0.0;   // (the inside of a body is burnt; a skin has two sides)
	vec3 a = c * max(left * left, 0.0001);
	float r = 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0) * left;
	vec3 st_fire = mix(vec3(1.0, 0.34, 0.03), vec3(1.0, 0.82, 0.42), st_in);
	ALBEDO = mix(a, st_fire, st_out);
	ROUGHNESS = mix(r, 0.76, step(0.5, st_out));
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = mix(c * left * 0.05, st_fire * 0.95, st_out);
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.12);   // (its own fire would turn it into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
"""
## Its light, by which way its side really looks (kind.gdshaderinc): as the engine does it.
const LIT := """
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
"""
const LIT_WOOD := """
void light() {
	float st_l = max(dot(st_true, LIGHT), 0.0), st_v = max(dot(st_true, VIEW), 0.001), st_h = max(dot(st_true, normalize(LIGHT + VIEW)), 0.0);
	float st_r = ROUGHNESS * ROUGHNESS, st_d = st_h * st_h * (st_r * st_r - 1.0) + 1.0;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * st_l / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT * st_shine * st_l * 0.0196 * st_r * st_r / (PI * st_d * st_d) * 0.5 / max(mix(2.0 * st_l * st_v, st_l + st_v, st_r), 0.001);
}
"""
const ENDS := {"hook_chain": LIT, "old_wood": LIT_WOOD}   ## (what comes after all of the game's)
const SWAPS := {
	"hook_glow": [["render_mode unshaded;", "render_mode unshaded;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""], ["glow * max(lit, 0.2), clamp(lit * 2.0, 0.0, 1.0));\n", "glow * max(lit, 0.2), clamp(lit * 2.0, 0.0, 1.0));\n	ROUGHNESS = KIND_SHINES;\n	NORMAL = kind_said(KIND_YOU, normalize(NORMAL));\n"]],
	"burn_flake": FLAKES,
	"blood_mark": [["specular_disabled,", "specular_disabled, unshaded,"], ["uniform float now = 0.0;", "#include \"res://assets/shaders/comic/blood_paint.gdshaderinc\"\nuniform float now = 0.0;"], ["ALBEDO = COLOR.rgb * mix(0.62, 0.20, thick);", "ALBEDO = st_paint(COLOR.rgb) * mix(0.15, 0.82, smoothstep(0.10, 0.16, thick)) * (thick > 0.72 ? 0.62 : 1.0);"], ["mix(0.86, 0.97, thick)", "1.0"]],
	"blood_drop": [["uniform float now = 0.0;", "#include \"res://assets/shaders/comic/blood_paint.gdshaderinc\"\nuniform float now = 0.0;"], ["ALBEDO = COLOR.rgb * 0.45;", "ALBEDO = st_paint(COLOR.rgb) * 0.89;\n\tALPHA = 1.0;"]],
	"hook_chain": [["render_mode cull_disabled;", "render_mode cull_disabled, ambient_light_disabled;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""], ["varying vec3 at;", "varying vec3 at;\nvarying flat float st_odd;"], ["	at = VERTEX + vec3(", "	st_odd = float(INSTANCE_ID % 2);\n	at = VERTEX + vec3("],
		["ALBEDO = mix(mix(colour.rgb, colour_b.rgb, smoothstep(0.4, 0.62, g)) * (0.7 + 0.6 * h), worn.rgb, bare);", "ALBEDO = st_odd > 0.5 ? vec3(0.37, 0.385, 0.42) : vec3(0.165, 0.175, 0.21);"], ["METALLIC = 0.25;", ""], ["ROUGHNESS = pixel_look ? 0.8 : mix(0.55, 0.34, bare);", "ROUGHNESS = st_odd > 0.5 ? 0.527 : 0.511;"], ["SPECULAR = 0.4;", "SPECULAR = 0.0;"],
		["EMISSION = ALBEDO * sheen * (0.4 + bare);", "EMISSION = ALBEDO * sheen * 0.8;\n	st_true = normalize(NORMAL);\n	NORMAL = kind_said(KIND_YOU, st_true);"]],
	"flying_cut": [["shader_type spatial;", "shader_type spatial;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""],
		["	ALBEDO = mix(body, mix(colour.rgb, vec3(1.0), 0.6) * bright, max(lip, tip));\n", "	ALBEDO = mix(body, mix(colour.rgb, vec3(1.0), 0.6) * bright, max(lip, tip));\n	ROUGHNESS = KIND_SHINES;\n	NORMAL = kind_said(KIND_FLIES, normalize(NORMAL));\n"], ["if (back > 0.22 + streak * 0.8 - 0.06 * sin(TIME * 40.0 + there.x * 30.0 * grain)) {", "float st_by = 1.0 - smoothstep(2.0, 9.0, length(VERTEX));   // (going past you only its front stays, torn short: whole, it hid half the screen)\n	if (back > mix(0.22, 0.13, st_by) + streak * mix(0.8, 0.20, st_by) - 0.06 * (1.0 - st_by) * sin(TIME * 40.0 + there.x * 30.0 * grain)) {"]],
	"cut_face": FACE, "gun_readout": READOUT, "cut_slit": SLIT, "wall_cut": WALL_CUT,
	"cut_slit_light": [["0.34 * (1.0 - UV.y) * (1.0 - UV.y)", "(UV.y < 0.22 ? 0.42 : UV.y < 0.55 ? 0.22 : 0.09)"]],
	"wedding_cloth": [["float big = noise(uv * 2.3), mid = noise(uv * 9.0 + 3.0), fine = noise(uv * 60.0);", "float big = lace ? noise(uv * 2.3) : step(0.60, noise(uv * vec2(5.0, 0.45))), mid = lace ? noise(uv * 9.0 + 3.0) : big, fine = 0.5;"],
		["float light = mix(1.0, clamp(COLOR.g", "if (!lace) { c = c.r * vec3(0.40, 0.07, 0.19); }   // (the long carpet: dark wine, worn in long strokes. Red is only for \"dodge\")\n\tfloat light = mix(1.0, clamp(COLOR.g"],
		["if (thick < 0.45 && glow.a < 0.5) {", "if (false) {"], ["high = worked * 0.7 + thread * 0.3;", "high = step(0.5, worked);"], ["through = far * (1.0 - clamp(max(worked, smoothstep(0.35, 0.95, COLOR.a)), 0.0, 1.0));", "through = 0.0;"], ["* (0.75 + 0.35 * fine)", ""]],   # (no net of little holes: closed cloth, its flowers in a lighter tone)
	"no_room": [["float r = length(fract(p) - at);", "vec3 o = abs(fract(p) - at);\n\tfloat r = pow(pow(o.x, 0.55) + pow(o.y, 0.55) + pow(o.z, 0.55), 1.82) * 0.30;"], ["smoothstep(0.05 + wide, 0.0, r)", "step(r, 0.05 + 0.05 * fract(own * 91.0))"], ["field(d, 30.0, 0.72, 0.0) * 0.8 + field(d, 64.0, 0.45, 40.0) * 0.28 + field(d, 11.0, 0.90, 90.0) * 1.8", "field(d, 16.0, 0.86, 0.0) * 1.2 + field(d, 7.0, 0.72, 90.0) * 1.8"]],   # (behind the door: a few stars with points, not a sky of dots)
	"old_wood": [["shader_type spatial;", "shader_type spatial;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\"\ninstance uniform float st_kind : instance_index(15) = 0.0;\nvarying float st_shine;"],
		["	SPECULAR = 0.35;\n", "	st_shine = 1.0;\n	if (st_kind > 0.5) {   // (somebody's own boards: said so that the last pass hears it, kind.gdshaderinc. A place's keep a hall's paint)\n		ROUGHNESS = clamp(sqrt(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), 0.05, 1.0) * 0.48;\n		st_shine = 0.0;\n	}\n	st_true = NORMAL;\n	NORMAL = kind_said(st_kind, st_true);\n"], ["vec3 fine = tri(at * vec3(11.0, 0.7, 11.0) + 0.3, w);", "vec3 fine = vec3(0.5);"], ["vec3 chip = tri(at * vec3(1.7, 0.9, 1.7) + 0.6, w);", "vec3 chip = tri(at * vec3(0.9, 0.25, 0.9) + 0.6, w);"]],   # (its long grain, no specks)
	"torn_skin": [["render_mode ", "render_mode unshaded, "], ["shader_type spatial;", "shader_type spatial;\n#include \"res://assets/shaders/comic/kind.gdshaderinc\""], ["	SPECULAR = 0.6;\n", "	NORMAL = kind_said(KIND_PLACE, normalize(NORMAL));\n"], ["	ALBEDO = c;\n", "	float st_k = textureLod(stone, at.xz * 0.17 + 0.3, 4.0).r - 0.5, st_t = texture(stone, at.xz * 0.05 + 0.1).g;\n	ALBEDO = abs(st_k) < 0.014 + 0.05 * st_t * st_t || seam > 0.55 ? vec3(0.0) : vec3(0.050, 0.021, 0.013);\n"], ["EMISSION = ", "vec3 st_no = "], ["	BACKLIGHT = glow.rgb * 0.12;\n", ""]],   # (the skin over a way up: tan with black veins, whatever lamp is behind it: red is only for "dodge")
	"gaze_beam": [["float body = pow(face, mix(2.6, 3.0, heat)) * mix(0.55, 0.30, heat);", "float body = (step(0.30, face) * 0.40 + step(0.66, face) * 0.60) * mix(0.55, 0.42, heat);"], ["float core = smoothstep(0.90, 1.0, face) * heat;", "float core = step(0.82, face) * heat * 1.5;"],
		["mix(0.10 + dust * dust * 2.2, 0.5 + rush, heat)", "mix(0.10 + step(0.55, dust) * 0.6, 0.55 + step(0.52, rush) * 0.6, heat)"]],   # (a gaze in the air: bands with an edge)
	"gaze_rays": [["float across = 1.0 - abs(UV.x * 2.0 - 1.0);", "float across = step(abs(UV.x * 2.0 - 1.0), 0.6);"]],
	"gaze_burn": [["float patch_ = smoothstep(0.85, 0.45, r);", "float patch_ = step(r, 0.66);"], ["float glowing = smoothstep(1.0 - warm, 1.35 - warm, (1.0 - r) * 0.8 + fine * 0.7);", "float glowing = step(1.12 - warm, (1.0 - r) * 0.8 + fine * 0.5);"],
		["vec3 c = mix(deep.rgb, hot.rgb, smoothstep(0.55, 1.0, warm * glowing));", "vec3 c = mix(vec3(0.80, 0.25, 0.015), vec3(1.0, 0.72, 0.22), step(0.62, warm + (fine - 0.5) * 0.5));"], ["ALBEDO = mix(black.rgb, c * 2.2, glowing * warm);", "ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), c, glowing);"],
		["(1.0 - smoothstep(0.65, 1.0, age)) * mix(0.75, 1.0, glowing * warm)", "step(age, 0.70 + 0.28 * own)"]],   # (where a gaze burned the floor: orange, then black)
	"wall_cut_air": [["pow(1.0 - UV.y, 2.0)", "(UV.y < 0.18 ? 0.80 : UV.y < 0.45 ? 0.34 : UV.y < 0.75 ? 0.12 : 0.0)"]],
	"way_in_light": [["pow(1.0 - UV.y, 1.6)", "(UV.y < 0.2 ? 0.85 : UV.y < 0.5 ? 0.42 : UV.y < 0.8 ? 0.15 : 0.0)"]],
	"way_in_hole": [["vec2 halo = exp(-abs(s) * 5.0) * drawn * ends;", "vec2 halo = step(0.42, exp(-abs(s) * 5.0) + (noise1(at.y * 9.0) - 0.5) * 0.3) * 0.7 * drawn * ends;"], ["float glow = max(halo.x, halo.y) * on_it * 0.45;", "float glow = max(halo.x, halo.y) * on_it * 0.45;"],
		["float haze = 0.75 + 0.35 * noise1(q.x * 0.5 + 3.0) * noise1(q.y * 0.35) + 0.25 * smoothstep(tall, 0.0, q.y);", "float haze = q.y + noise1(q.x * 3.0) * 1.2 < tall * 0.35 ? 1.15 : light > 0.5 ? 0.80 : 0.06;"],
		["mix(vec3(0.0), deep >= 0.99 ? behind : stone * uneven, 1.0)", "(deep >= 0.99 ? behind : deep > 0.45 ? vec3(0.004) + colour * light * 0.16 : vec3(0.0016, 0.0012, 0.0022))"],
		["float rim = exp(-abs(inside) * 4.0) * on_it * 0.3 * light;", "float rim = step(-0.10 - 0.10 * noise1(at.y * 3.0), inside) * on_it;"], ["col = mix(colour * rim, col, hole);", "col = mix(vec3(0.0016, 0.0012, 0.0022), col, step(0.02, inside));"]],
	# third person: the arc a cut leaves (a torn orange blade shape with a pale edge and a black line round it), and the shapes a dash leaves (dark ink, a pale line round them: red is only for "dodge")
	"sword_arc": [["shader_type spatial;", "shader_type spatial;\nuniform float line = 1.0;   // how thick the black round it is"], ["	ALBEDO = glow * keep;", """	float st_a = smear * (stands ? 1.7 : 1.3) * left * (1.0 - gone), st_k = clamp(fwidth(st_a), 0.01, 0.3), st_e = edge * thin * left * (1.0 - gone), st_ke = clamp(fwidth(st_e), 0.01, 0.4);
	float st_core = smoothstep(0.45 - st_ke, 0.45 + st_ke, st_e), st_ink = 0.36 * pow(0.16 / 0.36, line), st_ki = line > 1.0 ? min(st_k, st_ink * 0.9) : st_k, st_on = max(smoothstep(st_ink - st_ki, st_ink + st_ki, st_a), st_core);
	vec3 st_c = mix(mix(vec3(0.0), vec3(0.72, 0.17, 0.025), smoothstep(0.36 - st_k, 0.36 + st_k, st_a)), vec3(1.0, 0.86, 0.62), st_core);
	ALBEDO = st_c * st_on;"""], ["	ALPHA = clamp(smear * 0.6 + edge * 0.8 * thin, 0.0, 1.0) * keep;", "	ALPHA = st_on;"]],
	"ghost": [["	ALBEDO = hot.rgb * (0.01 + rim * 0.22) * k;", "	float st_a = 0.62 * k, st_r = clamp(fwidth(rim), 0.01, 0.3);\n	ALBEDO = mix(vec3(0.006, 0.005, 0.009), vec3(0.20, 0.18, 0.21), smoothstep(0.42 - st_r, 0.42 + st_r, rim)) * st_a;"], ["	ALPHA = (0.28 + 0.25 * rim) * k;", "	ALPHA = st_a;"]],
	"soft_bullet": [["ALPHA *= a * color.a;", STREAK], ["varying vec3 at; ", "instance uniform float st_left : instance_index(8) = 1.0;\ninstance uniform float st_line : instance_index(14) = 1.0;   // how thick the black round it is\nvarying vec3 at; "]],
	"soft_glow": [["varying vec3 at; ", "instance uniform float st_left : instance_index(8) = 1.0;\ninstance uniform float st_warm : instance_index(9) = 0.0;\ninstance uniform float st_line : instance_index(14) = 1.0;   // how thick the black round it is\nvarying vec3 at; "], ["ALPHA *= a * shown.a;", STAR]],
}
