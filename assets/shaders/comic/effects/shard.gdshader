shader_type spatial;
// Sparks, chunks and splinters: pointed shards in two flat tones, small when they come at your face. shard_ink: the black round them.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled;
varying vec4 st_c;
void vertex() {
	st_c = COLOR;
	float st_far = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	VERTEX.xz *= VERTEX.y > 0.0 ? 0.04 : 0.62;
	VERTEX.y *= 1.5;
	VERTEX *= clamp(st_far / 5.0, 0.12, 1.0);
}
void fragment() {
	ALBEDO = (st_c.r > 0.03 && max(st_c.g, st_c.b) < st_c.r * 0.12 ? vec3(0.16, 0.022, 0.036) : st_c.rgb) * (NORMAL.y > 0.1 ? 1.0 : 0.55);
	ALPHA = step(0.25, st_c.a);
}
