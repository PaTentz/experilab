shader_type spatial;
render_mode cull_disabled;
// What people lost, riding up in the street's breath: socks, hats, letters, a fish. One mesh (tools/city_shapes.gd);
// UV2.x = which thing it is (0..1). They start small, go round, and shrink away at the top.
uniform float wide = 1.15;                                          // how far from the middle, metres
uniform float rise = 2.6;                                          // metres a second
instance uniform float high = 18.0;                                // how high the column is
instance uniform float shift : hint_range(0.0, 1.0) = 0.0;         // so two columns aren't the same

void vertex() {
	float a = fract(UV2.x * 7.31 + shift);
	float way = fract(a + TIME * rise * (0.75 + 0.5 * fract(a * 13.0)) / high);
	float turn = TIME * (0.8 + 1.4 * fract(a * 5.0)) + a * 40.0;
	float lean = TIME * (0.6 + fract(a * 9.0)) + a * 70.0;
	mat3 spin = mat3(vec3(cos(turn), 0.0, -sin(turn)), vec3(0.0, 1.0, 0.0), vec3(sin(turn), 0.0, cos(turn)));
	mat3 tip = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(lean), sin(lean)), vec3(0.0, -sin(lean), cos(lean)));
	float size = smoothstep(0.0, 0.06, way) * smoothstep(1.0, 0.86, way);
	float round_it = TIME * 0.5 * (a > 0.5 ? 1.0 : -1.0) + a * 25.0;
	vec3 at = vec3(cos(round_it) * wide * (0.35 + 0.65 * fract(a * 3.0)), way * high, sin(round_it) * wide * (0.35 + 0.65 * fract(a * 3.0)));
	// whoever rides along doesn't get a sock in the eye
	size *= smoothstep(0.9, 2.2, distance((MODEL_MATRIX * vec4(at, 1.0)).xyz, CAMERA_POSITION_WORLD));
	VERTEX = spin * tip * VERTEX * size + at;
	NORMAL = spin * tip * NORMAL;
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	EMISSION = COLOR.rgb * 0.22;
}
