shader_type spatial;
// The edge round a black tear in the air (drawn_tears.gdshader): white while you can send it back, the colour of what is yours once you did.
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/tears.gdshaderinc"
uniform vec3 edge : source_color = vec3(0.93, 0.96, 1.0);
uniform float wide = 0.045;        // how wide it is, metres
uniform float wide_afar = 0.0030;  // ...and at least this much for every metre you're off: it can be seen from far
uniform vec3 sent_back : source_color = vec3(0.30, 0.95, 1.0);
instance uniform float yours = 0.0;

void vertex() {
	vec3 at, out_way;
	tear_vertex(VERTEX, NORMAL, at, out_way);
	VERTEX = at + out_way * max(wide, wide_afar * distance((MODEL_MATRIX * vec4(at, 1.0)).xyz, INV_VIEW_MATRIX[3].xyz));
	NORMAL = out_way;
}

void fragment() {
	ALBEDO = mix(edge, sent_back, yours);
	ALPHA *= 1.0;
}
