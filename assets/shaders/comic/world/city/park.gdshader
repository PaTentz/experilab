shader_type spatial;
render_mode cull_disabled;
// assets/shaders/city/park.gdshader, drawn (by hand: the comic's writer leaves this file alone; what moves in it has to move as in the game's). Its paint in flat steps, its folds and wrinkles as lines of a pen, strokes where it's dark (the city's sheets). What the last pass reads (how light the paint is, in ROUGHNESS): docs/comic_look.md.
// sheet: flesh_sheet = city_flesh
// sheet: cloth_sheet = city_cloth
// sheet: wood_sheet = city_wood
// sheet: iron_sheet = city_iron
// sheet: stone_sheet = city_stone
#include "res://assets/shaders/city/park_wind.gdshaderinc"
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform float size = 1.0;
uniform float grows = 0.0;
uniform bool somebody = false;   // (it's one of the people: the black line round them is as thick as an enemy's, not as a tree's)
instance uniform float shade = 1.0;
uniform vec3 hair = vec3(-1.0);
uniform vec4 dye = vec4(1.0, 1.0, 1.0, 0.0);   // (the same head on somebody else: his hair's colour; w: 1 / how light it was carved, 0: as carved)
uniform vec3 tan_of = vec3(1.0);   // (and his skin's)
uniform sampler2D flesh_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cloth_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wood_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D iron_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stone_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 way;
varying flat float kind;
varying float fold;
varying float hatch;
varying vec3 lit;
const vec3 LUM = vec3(0.3, 0.6, 0.1);
void vertex() {
	at = VERTEX; way = NORMAL; kind = UV2.x; fold = UV2.y;
	if (kind > 3.1 && kind < 3.4 && length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * tan(0.5 * 1.3) > 0.6) { VERTEX = vec3(0.0); }   // (single hairs: the game's)
	if (grows > 0.0) {   // (the game's)
		vec3 foot_at = MODEL_MATRIX[3].xyz, w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float up = (w.y - foot_at.y) / 5.0, b = blow(foot_at.xz + (w.xz - foot_at.xz) * 0.7), hard = min(b, 1.3);
		vec3 off = vec3(park_wind.x, 0.0, park_wind.z) * up * up * grows * (0.10 * hard + 0.36 * hard * hard + (0.05 + 0.13 * hard) * hard * sin(TIME * (1.5 + 0.5 * fract(foot_at.x * 0.37)) + foot_at.x));
		off += vec3(sin(TIME * 2.3 + w.x * 1.1 + w.y * 0.9), 0.6 * sin(TIME * 2.9 + w.z * 1.3), cos(TIME * 2.1 + w.z * 1.2 - w.y * 0.7)) * (0.04 + 0.05 * hard) * hard * smoothstep(0.35, 0.9, up) * grows;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
		if (kind > 6.5 && kind < 7.5 && CUSTOM0.w > 0.0) {
			vec3 stalk = CUSTOM0.xyz + inverse(mat3(MODEL_MATRIX)) * off;
			float d = distance(foot_at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz), thin = smoothstep(13.0, 23.0, d), more = smoothstep(30.0, 42.0, d), id = CUSTOM0.w;
			vec3 leaf = (VERTEX - stalk) * (id > 0.36 ? 1.0 - thin : id > 0.12 ? (1.0 + 0.60 * thin) * (1.0 - more) : 1.0 + 0.60 * thin + 1.0 * more);
			float shakes = (0.10 + 0.75 * hard) * sin(TIME * (5.0 + 3.0 * fract(id * 17.0)) + id * 80.0) + 0.7 * hard * sin(TIME * 1.9 + id * 30.0 + w.x);
			VERTEX = stalk + leaf + NORMAL * length(leaf) * 0.55 * shakes + inverse(mat3(MODEL_MATRIX)) * vec3(park_wind.x, 0.12, park_wind.z) * length(leaf) * 0.75 * smoothstep(0.25, 1.1, hard);   // (hard: they stream with it)
		}
	}
}
void fragment() {
	int k = int(kind + 0.5);
	vec3 v = COLOR.rgb, c = mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	float afar = k == 3 && hair.x >= 0.0 ? smoothstep(0.0006, 0.0016, length(fwidth(at))) : 0.0, ao = mix(COLOR.a, 0.85, 0.85 * afar);
	if (k == 3 && dye.w > 0.0) { c = mix(c, dye.rgb * dot(c, vec3(0.30, 0.59, 0.11)) * dye.w, step(2.9, kind)); }
	if (k == 0) { c *= tan_of; }
	c = mix(c, hair, 0.80 * afar * step(2.9, kind));
	float foot = length(fwidth(at)) / size, calm = smoothstep(0.0022, 0.0050, foot), simple = smoothstep(0.0028, 0.0095, foot), l = max(dot(c, LUM), 0.0002);
	vec3 hue = mix(vec3(1.0), c / l, 1.12);
	float red = smoothstep(2.6, 4.4, c.r / max(max(c.g, c.b), 0.0005));   // (red paint: darker and wine, bright red is only for "dodge")
	l *= mix(1.0, 0.72, red);
	hue = mix(hue, hue * vec3(0.84, 1.0, 1.0) + vec3(0.0, 0.08, 0.16), red);
	if (k == 9) { float w = max(fwidth(UV.x), 0.0001); l *= mix(1.0 + 1.2 * (1.0 - smoothstep(0.0014, 0.0014 + w, abs(fract(UV.x / 0.036) - 0.5) * 0.036)), 1.10, smoothstep(0.003, 0.010, w)); }   // (the suit's stripe)
	l *= mix(0.42, 1.0, smoothstep(0.10, 0.80, ao)) * shade;
	// flat steps
	float s = log2(max(sqrt(l), 0.03)) / 0.34, f = floor(s), ks = clamp(fwidth(s) * 0.7, 0.02, 0.5);
	float t = exp2((f + smoothstep(0.5 - ks, 0.5 + ks, s - f)) * 0.34) * 1.12 + 0.07;
	vec3 n = normalize(way);
	// a flat piece of light on what's wet or shiny
	vec3 eye = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));
	float g = dot(eye, normalize(vec3(-0.34, 0.62, 0.71))), kg = clamp(fwidth(g), 0.002, 0.05);
	if (k == 4) { t = mix(t, max(t, 0.82), smoothstep(0.955 - kg, 0.955 + kg, g)); }
	else if (k == 9 || k == 8) { t = mix(t, t * 1.42, smoothstep(0.93 - kg, 0.93 + kg, g)); }
	// the pen: folds and wrinkles, then strokes in the dark
	float ink = 0.0;
	hatch = 0.5;
	if (k != 7) {
		float edge = k == 3 ? 0.62 : k == 6 ? 0.40 : 0.44, kf = clamp(fwidth(fold) * 0.8, 0.02, 0.5);
		ink = smoothstep(edge - kf, edge + kf, fold) * (kind > 5.1 && kind < 5.3 ? 1.0 - smoothstep(0.005, 0.011, length(fwidth(at))) : 1.0 - simple);   // (the seams between boards: gone before they're thinner than a pixel, or they're rows of dots)
		if (k != 3 && k != 4) {
			vec3 w = abs(n);
			vec2 p = (w.y > 0.62 ? at.xz : w.x > w.z ? vec2(at.z, -at.y) : vec2(at.x, -at.y)) / size, px = dFdx(p), py = dFdy(p);
			float a = k == 5 || k == 6 ? textureGrad(wood_sheet, p, px, py).a : k == 10 ? textureGrad(stone_sheet, p, px, py).a : k == 8 ? textureGrad(iron_sheet, p, px, py).a : k == 1 || k == 9 ? textureGrad(cloth_sheet, p, px, py).a : textureGrad(flesh_sheet, p, px, py).a;
			float dark = (0.02 + 0.40 * smoothstep(0.75, 0.15, COLOR.a) + 0.14 * smoothstep(-0.25, -0.8, n.y) + 0.10 * smoothstep(0.1, -0.5, dot(n, vec3(0.45, 0.60, 0.66)))) * mix(0.30, 1.0, smoothstep(0.66, 0.46, t)), kh = clamp(fwidth(a) * 0.7, 0.02, 0.5);
			ink = max(ink, (1.0 - smoothstep(dark - kh, dark + kh, a)) * smoothstep(0.04, 0.10, dark) * (1.0 - calm));
			t *= mix(1.0, 0.74, smoothstep(0.12, 0.7, dark) * calm);
			hatch = a;
		}
	}
	float left = 1.0 - ink;
	ALBEDO = max(hue, 0.0) * t * t * left * left;
	ROUGHNESS = clamp(t, 0.05, 1.0) * 0.48;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	if (afar > 0.0) { eye = normalize(mix(eye, normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(at.x, max(at.y * 0.7, -0.01), at.z, 0.0)).xyz), 0.8 * afar)); }
	lit = eye;   // (the light falls on this one)
	NORMAL = kind_said_only(somebody ? KIND_SOMEBODY : KIND_GROWS, 1.0 - smoothstep(0.0013, 0.0030, foot), SCREEN_UV, INV_PROJECTION_MATRIX);   // (small and far: only the line round it)
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(lit, LIGHT), 0.0) / PI * mix(0.80, 1.20, hatch); }
