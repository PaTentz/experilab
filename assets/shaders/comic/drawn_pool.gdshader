shader_type spatial;
// A black pool on the floor, drawn by hand (SpreadDef.material): each of its squares is a disc with an edge that wanders a little, and all of them together are one flat black shape with a few
// calm strokes of light on it. drawn_pool_edge.gdshader lies under it, a bit wider: the one pale edge round all of it.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/pool.gdshaderinc"
uniform vec3 water : source_color = vec3(0.028, 0.031, 0.050);
uniform vec3 sheen : source_color = vec3(0.115, 0.135, 0.195);

void vertex() {
	pool_disc = pool_middle(MODEL_MATRIX);
	VERTEX = pool_corner(VERTEX, MODEL_MATRIX, pool_disc, 0.0);
	pool_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (pool_out(pool_at, pool_disc, 0.0) > 0.0) { discard; }
	float t = TIME * 0.11;
	vec2 p = pool_at.xz + vec2(pool_noise(pool_at.xz * 0.9 + t), pool_noise(pool_at.xz * 0.9 - t + 7.0)) * 0.55;
	float s = pool_noise(vec2(p.x * 0.42 + t * 0.6, p.y * 1.9)), k = clamp(fwidth(s), 0.004, 0.2);
	ALBEDO = mix(water, sheen, smoothstep(0.80 - k, 0.80 + k, s) * (1.0 - smoothstep(0.90 - k, 0.90 + k, s)));
	ALPHA *= 1.0;
}
