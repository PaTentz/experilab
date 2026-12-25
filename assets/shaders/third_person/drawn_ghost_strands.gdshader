shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, blend_premul_alpha, world_vertex_coords;
#include "res://assets/shaders/third_person/strands.gdshaderinc"
#include "res://assets/shaders/third_person/drawn_ghost.gdshaderinc"
// What a dash leaves behind of the long soft things of a drawn body (FlowingStrands): see drawn_ghost.gdshaderinc. Their ends go first.
varying vec3 lane;

void vertex() {
	vec3 p, n, w, way = normalize(going);
	strand_vertex(UV, CUSTOM0, CUSTOM1, CUSTOM2, 0.0, p, n, w);
	VERTEX = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize(mat3(MODEL_MATRIX) * n);
	lane = lanes(VERTEX, way);
	VERTEX -= way * dragged(lane, UV.y);
}

void fragment() {
	float in_from = 1.0 - abs(UV.x * 2.0 - 1.0), k = clamp(fwidth(in_from), 0.001, 0.5);
	float on = stroke(lane, 0.35 * UV.y) * solid;
	ALBEDO = mix(line.rgb, ink.rgb, smoothstep(0.30 - k, 0.30 + k, in_from)) * on;
	ALPHA = on;
}
