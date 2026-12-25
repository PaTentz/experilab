shader_type spatial;
// The black round a shard (shard.gdshader): the same one again, a bit bigger, seen from inside.
render_mode unshaded, cull_front, depth_draw_always, shadows_disabled;
uniform float line = 1.0;   // how thick it is
varying vec4 st_c;
void vertex() {
	st_c = COLOR;
	float st_far = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	vec3 st_n = normalize(VERTEX);
	VERTEX.xz *= VERTEX.y > 0.0 ? 0.04 : 0.62;
	VERTEX.y *= 1.5;
	VERTEX *= clamp(st_far / 5.0, 0.12, 1.0);
	float st_big = length((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	VERTEX += st_n * min(0.0032 * st_far / max(st_big, 0.0001), 0.30) * line;
}
void fragment() {
	ALBEDO = vec3(0.0016, 0.0012, 0.0022);
	ALPHA = step(0.25, st_c.a);
}
