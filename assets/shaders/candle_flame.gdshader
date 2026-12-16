shader_type spatial;
// One candle's flame: a small drop that leans and stretches. UV.y = 1 at its tip.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 foot : source_color = vec4(0.35, 0.30, 0.75, 1.0);
uniform vec4 heart : source_color = vec4(1.0, 0.74, 0.34, 1.0);
uniform vec4 tip : source_color = vec4(1.0, 0.40, 0.08, 1.0);
uniform float power : hint_range(0.0, 16.0) = 5.0;

void vertex() {
	float own = dot(MODEL_MATRIX[3].xyz, vec3(3.1, 1.7, 2.3));
	float t = TIME * 1.3 + own;
	float up = UV.y * UV.y;
	VERTEX.x += (sin(t * 5.1) + sin(t * 8.7 + 1.0) * 0.5) * 0.022 * up;
	VERTEX.z += (cos(t * 4.3) + sin(t * 9.9) * 0.5) * 0.022 * up;
	VERTEX.y += (sin(t * 7.3) * 0.5 + sin(t * 12.1) * 0.5) * 0.035 * up;
}

void fragment() {
	vec3 c = mix(foot.rgb, heart.rgb, smoothstep(0.0, 0.3, UV.y));
	c = mix(c, tip.rgb, smoothstep(0.45, 1.0, UV.y));
	ALBEDO = c * power * mix(0.35, 1.0, smoothstep(0.0, 0.3, UV.y));
}
