shader_type spatial;
// A pool or a splash of blood on the ground (ComicEffects): a box, and the ground inside it is painted, flat and dark-edged like the drops round it (world/blood_mark).
// Its picture (tools/comic/pools.gd) says in each spot how far it is to the pool's edge.
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, depth_test_disabled, cull_front;
#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform sampler2D shape : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest, repeat_disable;
instance uniform vec3 whose = vec3(0.0245, 0.0014, 0.0023);   // the colour of it, as light
instance uniform float there = 1.0;                           // 1 = all of it, 0 = dried up (from its edge in)
const float FAR = 48.0;       // (as in tools/comic/pools.gd)

varying flat vec3 mid;        // the box as the camera has it: its middle,
varying flat vec3 to_x;       // ...how far along each side a spot is (dot with it: -0.5 to 0.5),
varying flat vec3 to_y;
varying flat vec3 to_z;
varying flat vec3 up;
varying flat vec3 big;        // ...how long its sides are (m),
varying flat vec3 paint;
varying flat float a_metre;   // the picture's pixels in a metre
varying flat float pixel_at;  // how wide a pixel of the screen is, one metre away

void vertex() {
	mat3 to = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX);
	mid = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	big = max(vec3(length(to[0]), length(to[1]), length(to[2])), vec3(1e-3));
	to_x = to[0] / (big.x * big.x);
	to_y = to[1] / (big.y * big.y);
	to_z = to[2] / (big.z * big.z);
	up = to[1] / big.y;
	paint = st_paint(whose) * 0.82;
	a_metre = float(textureSize(shape, 0).x) / big.x;
	pixel_at = 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
}

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_tex, SCREEN_UV, 0.0).r, 1.0);
	vec3 o = v.xyz / v.w - mid;
	vec3 p = vec3(dot(o, to_x), dot(o, to_y), dot(o, to_z));
	if (any(greaterThan(abs(p), vec3(0.5)))) { discard; }
	float far = length(v.xyz / v.w);
	float in_ = (textureLod(shape, p.xz + 0.5, log2(max(pixel_at * far * a_metre * 1.5, 1.0))).r + there - 1.5) * 2.0 * FAR / a_metre;   // (metres from its edge)
	if (in_ < -0.05) { discard; }
	vec4 is = textureLod(normal_tex, SCREEN_UV, 0.0);
	vec3 n = is.xyz * 2.0 - 1.0;
	if (dot(n, up) < 0.35 || (is.a > 0.495 && is.a < 0.77 && abs(p.y * big.y) > 0.06)) { discard; }   // (not up a wall; and not on what is drawn by hand and stands or lies in it: him, a dead one, your hands)
	float k = max(0.7 * pixel_at * far * far / max(-dot(n, v.xyz / v.w), 0.12 * far), 0.001);   // (half a pixel, as wide as it is down there)
	float deep = smoothstep(-k, k, in_ - 0.10 - 0.05 * sin(p.x * 17.0 + p.z * 5.0) * cos(p.z * 13.0));
	ALBEDO = paint * mix(mix(0.18, 1.0, smoothstep(-k, k, in_ - 0.016)), 0.62, deep);
	ALPHA = smoothstep(-k, k, in_);
}
