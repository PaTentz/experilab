shader_type spatial;
// A thread of dark blood in the air (ScapegoatThreads), one colour with a wet light along its upper side. The same again, a bit bigger and seen from inside, is
// the edge round it (drawn_thread_edge.gdshader). A see-through one on purpose: so it stays as it is in the comic's picture.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/thread.gdshaderinc"
uniform vec3 blood : source_color = vec3(0.17, 0.026, 0.036);
uniform vec3 wet : source_color = vec3(0.42, 0.17, 0.16);

void vertex() {
	vec3 at, out_way;
	thread_vertex(VERTEX, CAMERA_POSITION_WORLD, 0.0, at, out_way);
	VERTEX = at;
	NORMAL = out_way;
}

void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(-0.35, 0.0, 0.5));
	float g = dot(normalize(NORMAL), up), k = max(fwidth(g), 0.004);
	ALBEDO = mix(blood, wet, smoothstep(0.86 - k, 0.86 + k, g));
	ALPHA *= 1.0;
}
