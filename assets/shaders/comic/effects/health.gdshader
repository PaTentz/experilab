shader_type spatial;
// The pieces of health that come out of an enemy, flying to you or lying on the floor: pointed, the orange of your health bar, never the red of "only dodge". st_left: how much of it the game has left.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
instance uniform float st_left : instance_index(8) = 1.0;
void vertex() {
	float st_far = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX.xy *= VERTEX.z > 0.0 ? 0.12 : 1.25;
	VERTEX *= st_left * clamp(st_far / 3.0, 0.15, 1.0);
}
void fragment() {
	vec3 st_w = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = st_w.y > 0.45 ? vec3(1.0, 0.38, 0.07) : st_w.x + st_w.z > 0.0 ? vec3(0.78, 0.15, 0.014) : vec3(0.38, 0.068, 0.009);
	ALPHA = 1.0;
}
