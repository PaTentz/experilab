// A condition's build-up ring over a body (ConditionLook.show_meters): a faint track, filled
// round clockwise from the top as far as `fill` (0..1), always facing you.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix, shadows_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float fill = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float band = smoothstep(0.6, 0.68, r) * (1.0 - smoothstep(0.9, 0.98, r));
	float t = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
	float on = step(t, fill);
	float edge = 1.0 - smoothstep(0.86, 0.98, r);
	ALBEDO = mix(vec3(0.04, 0.03, 0.06), tint.rgb, edge);
	ALPHA = band * mix(0.3, 0.95, on) * tint.a;
}
