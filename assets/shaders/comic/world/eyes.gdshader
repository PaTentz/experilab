// Written by tools/comic/writer from res://assets/shaders/eyes.gdshader: don't change it here. (made from: 4403c2c5ecb09eea9d573d8e83bc4030)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
// Eyeballs that look at something (the Witness). Each is a true ball, so which way a point faces says where on
// the eye it is. Baked in: colour = the way its socket faces, alpha = its own number; UV.x = how big it is.
#include "res://assets/shaders/noise3.gdshaderinc"

uniform vec4 white : source_color = vec4(0.62, 0.56, 0.44, 1.0);
uniform vec4 vein : source_color = vec4(0.30, 0.05, 0.03, 1.0);
uniform vec4 iris : source_color = vec4(0.55, 0.36, 0.08, 1.0);
uniform vec4 iris_b : source_color = vec4(0.10, 0.22, 0.20, 1.0);      // the other colour they come in
uniform vec4 lid : source_color = vec4(0.22, 0.18, 0.15, 1.0);
uniform float iris_size : hint_range(0.05, 1.5) = 0.62;                // radians from its middle
uniform float pupil : hint_range(0.0, 1.0) = 0.42;                     // share of the iris
uniform float slit : hint_range(0.0, 1.0) = 0.0;                       // 1 = a slit like a goat's, lying down
uniform float lids : hint_range(0.0, 1.0) = 0.55;                      // how far open they are at rest (1 = no lids at all)
uniform float glow : hint_range(0.0, 8.0) = 0.0;                       // light from its iris
uniform float rove : hint_range(0.0, 1.5) = 0.75;                      // how far they look about when they aren't watching

instance uniform float watch : hint_range(0.0, 1.0) = 0.0;             // 0 = each looks somewhere else, 1 = all at `target`
instance uniform vec3 target = vec3(0.0);                              // in the world
instance uniform float burn : hint_range(0.0, 1.0) = 0.0;              // they light up (just before the gaze)

instance uniform float shut_tight : hint_range(0.0, 1.0) = 0.0;        // squeezed shut, whatever else they do (they don't all do it at once)

varying vec3 ball_way;
varying vec3 gaze;
varying vec3 out_way;
varying vec3 long_way;
varying float own;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	ball_way = NORMAL;
	own = COLOR.a;
	out_way = normalize(COLOR.rgb * 2.0 - 1.0);
	vec3 middle = VERTEX - NORMAL * UV.x;
	long_way = abs(out_way.y) > 0.5 ? normalize(vec3(middle.x, 0.0, middle.z) + vec3(1e-4)) : normalize(cross(vec3(0.0, 1.0, 0.0), out_way));
	vec3 up_way = cross(out_way, long_way);
	// where it looks: about, in jumps; or at you
	float beat = TIME * (0.5 + hash(own) * 0.7) + own * 37.0;
	float n0 = floor(beat), k = smoothstep(0.0, 0.12, fract(beat));
	vec2 a = mix(vec2(hash(n0 + own), hash(n0 + own + 5.3)), vec2(hash(n0 + 1.0 + own), hash(n0 + own + 6.3)), k) * 2.0 - 1.0;
	vec3 about = normalize(out_way + (long_way * a.x + up_way * a.y * 0.6) * rove);
	vec3 at_you = normalize((inverse(MODEL_MATRIX) * vec4(target, 1.0)).xyz - middle);
	at_you = normalize(out_way * max(dot(at_you, out_way), 0.35) + (at_you - out_way * dot(at_you, out_way)));   // (as far round as an eye can turn)
	gaze = normalize(mix(about, at_you, smoothstep(0.0, 1.0, clamp(watch * 1.6 - own * 0.6, 0.0, 1.0))));
}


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
