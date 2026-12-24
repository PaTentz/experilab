shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, blend_premul_alpha;
// What a dash leaves of him behind (ThirdPersonGhosts): a dark shape with a red outline, that thins out from his feet up.
uniform vec4 hot : source_color = vec4(1.0, 0.05, 0.03, 1.0);
instance uniform float left : instance_index(0) = 1.0;   // 1 = just left behind, 0 = gone
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float k = left * left;
	ALBEDO = hot.rgb * (0.01 + rim * 0.22) * k;
	ALPHA = (0.28 + 0.25 * rim) * k;
}
