shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always, shadows_disabled, blend_premul_alpha;
#include "res://assets/shaders/third_person/strands.gdshaderinc"
// What a dash leaves behind of long soft things (FlowingStrands): as ghost.gdshader, they thin out from their ends.
uniform vec4 hot : source_color = vec4(1.0, 0.05, 0.03, 1.0);
instance uniform float left : instance_index(0) = 1.0;   // 1 = just left behind, 0 = gone

void vertex() {
	vec3 p, n, w;
	strand_vertex(UV, CUSTOM0, CUSTOM1, CUSTOM2, 0.0, p, n, w);
	VERTEX = p;
	NORMAL = n;
}

void fragment() {
	float k = left * left * (1.0 - 0.8 * UV.y);
	ALBEDO = hot.rgb * 0.05 * k;
	ALPHA = 0.16 * k;
}
