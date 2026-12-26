extends RefCounted
## Enemies drawn by hand whose own shader moves them (cloth, wax, eels, a door...): how they move is the game's, up to its colours; their paint and ink come after it.

## A kind of piece (the name of its shader) -> [what of PAINT it's painted with, the game's shader that moves it, how much of a coloured light it takes on (little: a red lamp is in it)].
const KINDS := {
	"stone": [["stone"], "well_stone", 0.35],
	"eel": [["eel"], "eel", 0.35],
	"pale": [["pale"], "hatchling", 0.35],
	"skin": [["skin"], "hide", 0.08],
	"claw": [["worn"], "hide", 0.35],
	"metal": [["worn"], "worn_metal", 0.35],
	"iron": [["worn", "inner"], "worn_metal", 0.35],
	"wood": [["wood"], "old_wood", 0.35],
	"mouth": [["mouth"], "choir_mouth", 0.35],
	"earth": [["earth"], "", 0.35],
	"wax": [["wax"], "wax", 0.35],
	"lace": [["lace"], "wedding_cloth", 0.35],
}
const HEAD := """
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
"""
const WOUNDS := "#include \"res://assets/shaders/comic/wounds.gdshaderinc\"\n"
const TAIL := """
	float ki = clamp(fwidth(ink_of) * 0.7, 0.01, 0.5);
	float left = 1.0 - smoothstep(0.5 - ki, 0.5 + ki, ink_of);
	WOUNDED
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
	NORMAL = kind_said(WHOSE, st_true);
}
void light() {
	vec3 st_light = mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, HUE);   // (a torch would turn its paint into the red that says dodge)
	DIFFUSE_LIGHT += st_light * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
"""
const PAINT := {
	"stone": """
	float low = at.y + (noise3(at * 3.1) - 0.5) * 1.1;
	c = mix(c, st_tone(st_d[0], st_d[1], st_d[2], t), 1.0 - st_past(low, 0.42));
	float a_ = atan(at.z, at.x), run = noise3(vec3(a_ * 9.0, at.y * 1.1 + TIME * 0.7, 3.0)) * noise3(vec3(a_ * 23.0, at.y * 1.6 + TIME * 1.3, 9.0));   // (water runs down it)
	c = mix(c, c * 1.35 + vec3(0.02, 0.07, 0.06), st_past(run, 0.40));
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.b, 0.34));
	c = mix(c, st_tone(st_c[0], st_c[1], st_c[2], t + 0.1), st_past(COLOR.b, 0.72));
""",
	"earth": "",
	"eel": """
	float under = dot(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) + (s.g - 0.5) * 0.35;
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), 1.0 - st_past(under, -0.22));
	float bit = st_past(COLOR.a, 0.38), gullet_ = st_past(COLOR.a, 0.87);
	c = mix(mix(c, st_tone(st_d[0], st_d[1], st_d[2], t + 0.2), bit), st_tone(st_c[0], st_c[1], st_c[2], t), gullet_);
	ink_of = mix(ink_of, 0.0, bit * (1.0 - gullet_));
""",
	"pale": """
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.b + (s.g - 0.5) * 0.2, 0.62));
	float bit = st_past(COLOR.a, 0.38), mouth_ = st_past(COLOR.a, 0.72);
	c = mix(mix(c, st_tone(st_d[0], st_d[1], st_d[2], t + 0.2), bit), st_tone(st_c[0], st_c[1], st_c[2], t), mouth_);
	own_light = 0.05;   // (you see them run in the dark)
""",
	"skin": """
	vec2 on = (UV - 0.5) * 4.2;
	float torn_ = COLOR.r - (0.5 + (noise(on * 31.0 + shift) - 0.5) * 0.30);
	if (torn_ < 0.0) { discard; }
	bool in_side = !FRONT_FACING;
	ink_of = max(in_side ? s.g : s.r, 0.5 + (0.055 - torn_) * 9.0);   // (a line round its torn edge)
	st_strokes = 0.5 + (s.b - 0.5) * 0.6;
	if (in_side) { c = st_tone(st_b[0], st_b[1], st_b[2], t); }
	own_light = 0.02;
""",
	"worn": "	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.r + (t - 0.5) * 0.7, 0.80));\n",
	"inner": "	more = mix(inner.rgb, inner_now.rgb, inner_now.a) * (0.10 + c * 4.0) * COLOR.b * inner_light;\n",
	"wood": """
	c = mix(st_tone(st_a[0], st_a[1], st_a[2], t * 2.0), st_tone(st_b[0], st_b[1], st_b[2], t * 2.0 - 1.0), st_past(t, 0.5));   // (bare wood under a half, the paint that's left on it over it)
""",
	"mouth": """
	float tooth_ = st_past(COLOR.r, 0.72), thread_ = st_past(COLOR.r, 0.28) * (1.0 - tooth_);
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t - 0.28 * smoothstep(0.55, 0.9, COLOR.g)), tooth_);
	ink_of = max(ink_of, thread_);
	own_light = 0.02;
	more = note.rgb * floor(lit * lit * 4.0 + 0.5) * 0.25 * mix(0.10, 0.45, tooth_);   // (the light comes down through them, in steps)
""",
	"wax": """
	c = mix(c, st_tone(st_b[0], st_b[1], st_b[2], t), st_past(COLOR.b, 0.32));
	c = mix(c, st_tone(st_c[0], st_c[1], st_c[2], t), st_past(COLOR.a, 0.5));
	c = mix(c, st_tone(st_d[0], st_d[1], st_d[2], t + 0.08), st_past(COLOR.r, 0.5));
	own_light = 0.010 + 0.45 * lit * (1.0 - st_past(COLOR.a, 0.5));
""",
	"lace": """
	float strips = abs(noise(vec2(at.x + at.z, at.y * 0.16) * 7.0) * 2.0 - 1.0) * 0.62 + noise(vec2((at.x + at.z) * 26.0, at.y * 2.5)) * 0.38;
	float end = 0.50 - (COLOR.r * 1.22 - strips * smoothstep(0.0, 0.55, COLOR.r) * 0.95 * (0.5 + torn));
	if (end < 0.0) { discard; }
	ink_of = max(ink_of, 0.5 + (0.045 - end) * 8.0 * step(0.05, COLOR.r));   // (a line where it's torn off)
	if (!FRONT_FACING) { c = st_tone(st_a[0], st_a[1], st_a[2], t - 0.26); }
	float glows = min(glow.a * 1.8, 1.0);   // (nothing is laid over cloth: its rig says what it glows in)
	more = glow.rgb * glows;
	c *= 1.0 - glows;
	as_light = 0.55 * glows;
""",
}
const EYES := """
varying float st_strokes;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);   // (your hit's white, the red of "only dodge": FighterFeel)
const bool OWN_BURN = true;   // (its `burn` is how brightly it looks: its rig's to say, not FighterFeel's)
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	vec3 d = normalize(ball_way), up_way = cross(out_way, long_way), side = d - gaze * dot(d, gaze);
	float r = acos(clamp(dot(d, gaze), -1.0, 1.0)) / iris_size, own_pupil = pupil * (1.0 - 0.45 * watch);
	float p = mix(r, length(vec2(dot(side, long_way) * 0.55, dot(side, up_way) * 2.6)) / iris_size, slit);
	bool black_one = white.r < 0.1;
	vec3 in_world = mat3(INV_VIEW_MATRIX) * NORMAL;
	vec3 c = black_one ? mix(vec3(0.010, 0.008, 0.016), vec3(0.045, 0.036, 0.070), st_past(in_world.y, 0.35)) : mix(vec3(0.36, 0.30, 0.22), mix(vec3(0.79, 0.70, 0.52), vec3(1.0, 0.95, 0.80), st_past(in_world.y, 0.40)), st_past(in_world.y, -0.30));
	float ink = 0.0;
	vec3 col = mix(vec3(0.86, 0.46, 0.06), vec3(0.16, 0.44, 0.40), step(0.72, hash(own + 2.0)) * (black_one ? 0.0 : 1.0));
	float in_iris = 1.0 - st_past(r, 1.0), rays_ = st_past(fract(atan(dot(side, up_way), dot(side, long_way)) * 2.55 + own * 5.0) + (r - 0.8) * 1.6, 0.62);
	c = mix(c, mix(col * 1.35, col * 0.55, rays_), in_iris);
	ink = max(ink, 1.0 - st_past(abs(r - 1.02), black_one ? 0.05 : 0.11));
	ink = max(ink, 1.0 - st_past(p, own_pupil));
	float spot = 1.0 - st_past(length(vec2(dot(side, long_way) + 0.20 * iris_size, dot(side, up_way) - 0.34 * iris_size)), 0.17 * iris_size);   // (a white spot in it, always the same side)
	float bright = in_iris * (burn * 2.2 + (black_one ? 0.35 : 0.0));
	float u = dot(d, long_way), v = dot(d, up_way), blink_t = fract(TIME * (0.13 + hash(own + 8.0) * 0.12) + own * 7.0);
	float open = lids * (1.0 + 0.9 * watch) * (1.0 - smoothstep(0.02, 0.0, abs(blink_t - 0.5) - 0.012) * (1.0 - watch));
	open *= 1.0 - smoothstep(own * 0.4, own * 0.4 + 0.6, shut_tight);
	float edge = open * 0.95 * sqrt(max(1.0 - u * u * 1.15, 0.0)), from = abs(v + 0.06) - edge, shut = lids >= 1.0 && shut_tight <= 0.0 ? 0.0 : st_past(from, 0.0);
	float fold = st_past(sin(from * 30.0 + noise3(d * 5.0) * 2.0), 0.72) * step(0.05, from);
	vec3 lid_c = mix(vec3(0.17, 0.10, 0.09), mix(vec3(0.42, 0.27, 0.19), vec3(0.66, 0.46, 0.31), st_past(in_world.y, 0.45)), st_past(in_world.y, -0.25));
	c = mix(mix(c, vec3(1.0), spot), lid_c, shut);
	ink = mix(ink * (1.0 - spot), max(fold, 1.0 - st_past(from, 0.055)), shut);
	st_strokes = 0.5;
	float laid = over.a * 0.55;   // (half: you still see where it looks)
	c = mix(c, over.rgb, laid);
	ALBEDO = c;
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = (c * max(0.02, laid) + col * bright * (1.0 - shut) * (1.0 - laid)) * (1.0 - ink);
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() { DIFFUSE_LIGHT += mix(vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), LIGHT_COLOR, 0.35) * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI; }
"""
## Eggs: orange, a black thing curled up in each, a black line where they lie on each other.
const EGGS := """
instance uniform float st_kind : instance_index(15) = 2.0;   // (one he throws flies: ComicWorld)
instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0), kick = noise3(at * 4.0 + vec3(0.0, TIME * 2.6 * twitch, 0.0));
	float young = st_past(face + (kick - 0.5) * 0.34, 0.90) * step(0.45, COLOR.g), slime = step(0.5, COLOR.r);
	vec3 c = mix(vec3(0.50, 0.13, 0.02), mix(vec3(0.86, 0.36, 0.05), vec3(1.0, 0.66, 0.20), st_past(face, 0.72)), st_past(face, 0.36));
	c = mix(c, mix(vec3(0.30, 0.22, 0.15), vec3(0.55, 0.42, 0.28), st_past(face, 0.5)), slime);
	float ink = max(young, max(1.0 - st_past(COLOR.g, 0.30), 1.0 - st_past(face, 0.16))) * (1.0 - slime * 0.5);
	ALBEDO = c;
	ROUGHNESS = ink > 0.5 ? 0.54 : 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	c = mix(c, over.rgb, over.a);
	EMISSION = c * 0.55 * max(glow, over.a) * (1.0 - ink) * (1.0 - slime * (1.0 - over.a));
	st_true = normalize(NORMAL);
	NORMAL = kind_said(st_kind, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
"""
## Glass: clear, with white shapes that shine on it, a black line round it and black cracks. Drawn over the picture (it's see-through): its ink is said outright.
const GLASS := """
uniform float line = 1.0;   // how thick the black line round it is
instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float face = clamp(dot(n, VIEW), 0.0, 1.0), cloud = noise3(at * vec3(2.2, 1.1, 2.2) + noise3(at * vec3(3.7, 1.9, 3.7) + 4.0) * 1.6), lip = 1.0 - st_past(at.y, 0.20);
	float crack = (1.0 - st_past(abs(noise3(at * 1.5 + 11.0) - 0.5), 0.012)) * step(0.45, noise3(at * 0.9 + 3.0));
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float shine_ = st_past(noise3(vec3(r.x * 2.2, r.y * 4.0, r.z * 2.2) + 7.0) + (1.0 - face) * 0.12, 0.70);
	float ink = max(FRONT_FACING ? (1.0 - st_past(face, 0.17 * sqrt(line))) * min(line * 4.0, 1.0) : 1.0 - st_past(face, 0.17), crack), pale = max(st_past(cloud, 0.60), 1.0 - st_past(face, 0.42));
	float up_ = floor(clamp(lit * lit * (0.35 + 1.1 * exp(-pow(abs(at.y - 1.15) * 0.75, 2.0))), 0.0, 1.0) * 4.0 + 0.5) * 0.25;   // (the note growing in it, in steps)
	vec3 c = mix(vec3(0.055, 0.13, 0.15), vec3(0.23, 0.36, 0.36), pale);
	c = mix(c, note.rgb * mix(0.55, 1.0, pale), up_);
	c = mix(c, vec3(0.86, 0.98, 0.93), max(shine_ * 0.9, lip * 0.5));
	c = mix(c, over.rgb * mix(1.0, mix(0.62, 1.0, max(pale, shine_)), burn), over.a);   // (red all over: only dodge)
	ALBEDO = vec3(0.0);
	EMISSION = mix(c, vec3(0.0016, 0.0012, 0.0022), ink);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float a = max(max(mix(0.42, 0.66, pale), shine_ * 0.92), max(ink, max(up_ * 0.8, max(burn * 0.94, over.a * 0.8))));
	ALPHA *= FRONT_FACING ? a : a * 0.45;   // (it starts at 1, less when it's between you and the camera behind you: ThirdPersonSeeThrough)
}
"""
## Wet hair: black, every few strands with a band of light across.
const HAIR := """
instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	float k = COLOR.r, own = fract(COLOR.g * 7.31), band = st_past(0.10 - abs(k - 0.22 - own * 0.10), 0.0) + st_past(0.05 - abs(k - 0.62 - own * 0.16), 0.0);
	float lit_ = max(step(0.45, own) * min(band, 1.0), over.a * step(0.55, own));
	vec3 c = mix(vec3(0.05, 0.05, 0.09), mix(vec3(0.17, 0.22, 0.30), note.rgb, lit * lit * 0.8), lit_);
	c = mix(c, over.rgb, over.a * lit_);
	ALBEDO = c;
	ROUGHNESS = lit_ < 0.5 ? 0.54 : 0.62;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * (0.03 + lit * lit * 0.6 + over.a * 0.7) * lit_;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
"""
## These need no sheet: by the name of the game's shader.
const WHOLE := {"eyes": EYES, "roe": EGGS, "choir_glass": GLASS, "choir_hair": HAIR}
