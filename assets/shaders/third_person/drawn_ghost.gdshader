shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, blend_premul_alpha, world_vertex_coords;
#include "res://assets/shaders/third_person/drawn_ghost.gdshaderinc"
// What a dash leaves of a drawn body behind: see drawn_ghost.gdshaderinc.
uniform float line_wide : hint_range(0.0, 1.0) = 0.42;   // how far the pale line comes in from its edge
varying vec3 lane;

void vertex() {
	vec3 way = normalize(going);
	lane = lanes(VERTEX, way);
	VERTEX -= way * dragged(lane, smoothstep(-0.3, 0.7, -dot(NORMAL, way)));
}

void fragment() {
	float edge = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), k = clamp(fwidth(edge), 0.01, 0.3);
	float on = stroke(lane, 0.0) * solid;
	ALBEDO = mix(ink.rgb, line.rgb, smoothstep(1.0 - line_wide * 0.5 - k, 1.0 - line_wide * 0.5 + k, edge)) * on;
	ALPHA = on;
}
