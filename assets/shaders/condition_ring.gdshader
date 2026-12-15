// A condition's build-up ring over a body (ConditionLook.show_meters): a faint track, filled
// round clockwise from the top as far as `fill` (0..1). Always facing you and always the same
// size on screen (`size_px`), moved `offset_px` from its spot (beside the enemy's small health
// bar), so it reads the same near and far and never covers the bar.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, blend_mix, shadows_disabled, skip_vertex_transform;

uniform vec4 tint : source_color = vec4(1.0);
uniform float fill = 0.0;
uniform float opacity = 1.0;   // (the Lab: meter_opacity)
uniform float size_px = 22.0;
uniform vec2 offset_px = vec2(0.0);

void vertex() {
	// (the mesh is a 1 x 1 quad: VERTEX.xy is -0.5..0.5)
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float per_px = 2.0 * max(-c.z, 0.05) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX = c + vec3(VERTEX.xy * size_px + offset_px, 0.0) * per_px;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float band = smoothstep(0.58, 0.66, r) * (1.0 - smoothstep(0.88, 0.96, r));
	float t = fract(atan(p.x, -p.y) / 6.2831853 + 1.0);
	float on = step(t, fill);
	// filled: the colour with a dark rim; still empty: a dark track
	float edge = 1.0 - smoothstep(0.84, 0.96, r);
	ALBEDO = mix(vec3(0.05, 0.04, 0.07), mix(vec3(0.05, 0.04, 0.07), tint.rgb, edge), on);
	ALPHA = band * mix(0.55, 1.0, on) * tint.a * opacity;
}
