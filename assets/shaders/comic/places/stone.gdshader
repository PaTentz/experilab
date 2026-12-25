shader_type spatial;
// What a place is made of, drawn in ink: rock, floors, iron, flesh. Tiles laid on the world from three sides, so nothing needs a seam. The mesh says how open a spot is (COLOR.r, 0 = deep in a corner)
// and how worn (COLOR.g, 1 = an edge). The sheet: ink, pale scratches, how light the paint is, where its hatching goes black first.
render_mode specular_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 16.0;
uniform vec3 paint[4] : source_color;
uniform float tame = 0.4;   // how little a red lamp dyes it: bright red is only for "dodge"
uniform vec2 low = vec2(-100.0, -99.0);
instance uniform float rides = 0.0;
instance uniform vec2 dark_up = vec2(0.0);
varying vec3 at;
varying vec3 way;
varying float high;
varying float bare;      // (a plain box: nothing is baked in it)
varying float st_hatch;
varying float st_flat;   // the floor: it fills half your screen, so the strokes at the end of its light are fewer
void vertex() {
	high = VERTEX.y;
	at = rides > 0.5 ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = rides > 0.5 ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	bare = step(2.98, COLOR.r + COLOR.g + COLOR.b);
}
void fragment() {
	vec3 n = normalize(way), w = pow(abs(n), vec3(8.0));
	w /= w.x + w.y + w.z;
	vec2 x_ = vec2(at.z, -at.y) / tile, y_ = at.xz / tile + 0.37, z_ = vec2(at.x, -at.y) / tile + 0.61;
	vec4 sx = texture(sheet, x_), sy = texture(sheet, y_), sz = texture(sheet, z_), s = sx * w.x + sy * w.y + sz * w.z;
	s.a = w.y > max(w.x, w.z) ? sy.a : (w.x > w.z ? sx.a : sz.a);   // (strokes go one way or the other: two ways over each other are checks)
	float far = texture(sheet, x_ * 0.21).b * w.x + texture(sheet, y_ * 0.21).b * w.y + texture(sheet, z_ * 0.21).b * w.z;   // (so it isn't the same again every tile)
	// lines
	float k = clamp(fwidth(s.r) * 0.8, 0.004, 0.45), ink = smoothstep(0.5 - k, 0.5 + k, s.r);
	float open = mix(COLOR.r, 1.0, bare), worn = mix(COLOR.g, 0.0, bare);
	float dark = 0.95 * smoothstep(0.78, 0.18, open) + 0.16 * smoothstep(-0.25, -0.7, n.y) + 0.12 * smoothstep(0.58, 0.40, far);
	float kh = clamp(fwidth(s.a) * 0.7, 0.02, 0.5);
	float foot = length(fwidth(at)), calm = smoothstep(0.014, 0.030, foot), simple = smoothstep(0.018, 0.060, foot);   // (far away its hatching would only be noise: a flat darker tone instead)
	ink = max(ink, (1.0 - smoothstep(dark - kh, dark + kh, s.a)) * smoothstep(0.04, 0.10, dark) * (1.0 - calm));
	if (dark_up.y > dark_up.x) { ink = max(ink, smoothstep(0.0, 0.1, smoothstep(dark_up.x, dark_up.y, high) * 1.1 - s.a)); }
	// paint
	ink *= 1.0 - 0.45 * simple;   // (and the further, the simpler it gets: it moves less in your eye, and an enemy stands out)
	float t = mix(s.b, 0.60, simple * 0.55 * step(0.22, s.b)) + (far - 0.55) * 0.30 * step(0.22, s.b), kt = clamp(fwidth(t) * 0.7, 0.004, 0.12);
	vec3 c = mix(paint[0], paint[1], smoothstep(0.24 - kt, 0.24 + kt, t));
	c = mix(c, paint[2], smoothstep(0.50 - kt, 0.50 + kt, t));
	c = mix(c, paint[3], smoothstep(0.74 - kt, 0.74 + kt, t));
	float kp = clamp(fwidth(s.g) * 0.8, 0.004, 0.45), edge = worn * 0.85 + (s.a - 0.5) * 0.35, ke = clamp(fwidth(edge) * 0.7, 0.01, 0.2);
	c = mix(c, paint[3] * 1.12, max(smoothstep(0.5 - kp, 0.5 + kp, s.g) * (1.0 - simple), smoothstep(0.62 - ke, 0.62 + ke, edge)));
	float deep = 1.0 - (at.y - low.x) / (low.y - low.x) + (s.a - 0.5) * 0.30, kd = clamp(fwidth(deep) * 0.7, 0.01, 0.2);   // (old blood in the air down there: warmer, in two steps with a drawn edge)
	c *= mix(vec3(1.0), vec3(1.02, 0.88, 0.84), smoothstep(0.35 - kd, 0.35 + kd, deep)) * mix(vec3(1.0), vec3(1.02, 0.88, 0.84), smoothstep(0.75 - kd, 0.75 + kd, deep));
	c *= mix(1.0, 0.42, smoothstep(0.10, 0.75, dark) * calm);
	float v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.0001)), left = 1.0 - ink;
	st_hatch = s.a;
	st_flat = smoothstep(0.75, 0.95, n.y);
	ALBEDO = c * max(left * left, 0.002);
	ROUGHNESS = clamp(v * left, 0.05, 1.0) * 0.48;   // (how light its own colour is: the screen's pass takes it out again)
	METALLIC = 0.0;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_PLACE, st_true);
}
void light() {
	float red = smoothstep(2.0, 5.0, LIGHT_COLOR.r / max(max(LIGHT_COLOR.g, LIGHT_COLOR.b), 0.0001)) * tame;
	DIFFUSE_LIGHT += mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.3, 0.6, 0.1))), red) * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(mix(0.60, 1.40, st_hatch), mix(0.86, 1.14, st_hatch), st_flat);   // (where light ends it breaks up into the same strokes)
}
