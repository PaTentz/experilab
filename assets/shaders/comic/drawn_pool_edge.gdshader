shader_type spatial;
// The pale edge of a black pool (drawn_pool.gdshader): the same discs, a bit wider and a finger lower, so only its outside shows.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/pool.gdshaderinc"
uniform vec3 edge : source_color = vec3(0.60, 0.69, 0.84);
uniform float line = 0.055;        // how wide it is, metres
uniform float line_afar = 0.0035;  // ...and at least this much for every metre you're off

void vertex() {
	pool_disc = pool_middle(MODEL_MATRIX);
	VERTEX = pool_corner(VERTEX, MODEL_MATRIX, pool_disc, 0.4);
	VERTEX.y -= 0.014;
	pool_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (pool_out(pool_at, pool_disc, max(line, line_afar * length(VERTEX))) > 0.0) { discard; }
	ALBEDO = edge;
	ALPHA *= 1.0;
}
