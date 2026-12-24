shader_type spatial;
// The edge round a thread of blood (drawn_thread.gdshader): the colour of old bone, so it shows before a dark wall.
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/thread.gdshaderinc"
uniform vec3 edge : source_color = vec3(0.66, 0.59, 0.52);
uniform float wide = 0.022;          // how wide it is, metres
uniform float wide_afar = 0.0024;    // ...and at least this much for every metre you're off

void vertex() {
	vec3 at, out_way;
	thread_vertex(VERTEX, CAMERA_POSITION_WORLD, max(wide, wide_afar * distance(mix(a, b, 0.5), CAMERA_POSITION_WORLD)), at, out_way);
	VERTEX = at;
	NORMAL = out_way;
}

void fragment() {
	ALBEDO = edge;
	ALPHA *= 1.0;
}
