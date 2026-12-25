shader_type spatial;
// The black round a piece of health (health.gdshader).
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled;
uniform float line = 1.0;   // how thick it is
instance uniform float st_left : instance_index(8) = 1.0;
void vertex() {
	float st_far = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	vec3 st_n = normalize(VERTEX);
	VERTEX.xy *= VERTEX.z > 0.0 ? 0.12 : 1.25;
	VERTEX *= st_left * clamp(st_far / 3.0, 0.15, 1.0);
	VERTEX += st_n * min(0.0036 * st_far, 0.03) * line * step(0.02, st_left);
}
void fragment() {
	ALBEDO = vec3(0.0016, 0.0012, 0.0022);
	ALPHA = 1.0;
}
