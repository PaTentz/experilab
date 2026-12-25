shader_type spatial;
// The black star behind the parry glint (white on white would be lost), turned to you, the same size on the screen near or far.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
void vertex() {
	float st_s = length(MODEL_MATRIX[0].xyz) * abs((VIEW_MATRIX * MODEL_MATRIX[3]).z);
	vec4 st_c = VIEW_MATRIX * MODEL_MATRIX[3];
	POSITION = PROJECTION_MATRIX * (st_c + vec4(VERTEX.xy * st_s, 0.0, 0.0));
}
void fragment() {
	vec2 o = (UV - 0.5) * 2.0;
	float a = atan(o.y, o.x);
	float r = 0.34 + 0.30 * pow(abs(cos(a * 2.0)), 6.0) + 0.22 * pow(abs(cos(a * 7.0 + 0.6)), 3.0);
	ALBEDO = vec3(0.01);
	ALPHA = smoothstep(0.02, -0.02, length(o) - r);
}
