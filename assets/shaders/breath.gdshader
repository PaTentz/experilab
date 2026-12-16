shader_type spatial;
// The Throat's breath: hot dirty air rushing up out of a hole, with ash in it (an Updraft's look).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 colour : source_color = vec4(0.72, 0.80, 0.92, 1.0);
uniform float power : hint_range(0.0, 3.0) = 0.30;
uniform float speed : hint_range(0.0, 5.0) = 1.0;
instance uniform float strength = 1.0;

void fragment() {
	float up = 1.0 - UV.y;
	float a = texture(stone, vec2(UV.x * 3.0 + up * 0.4, UV.y * 1.1 + TIME * 0.75 * speed)).r;
	float b = texture(stone, vec2(UV.x * 7.0 - up * 0.3, UV.y * 2.3 + TIME * 1.35 * speed)).r;
	float smoke = smoothstep(0.35, 0.85, a * 0.6 + b * 0.5);
	float bits = smoothstep(0.80, 0.90, texture(stone, vec2(UV.x * 19.0, UV.y * 5.0 + TIME * 2.1 * speed)).r);
	float ends = smoothstep(0.0, 0.10, up) * smoothstep(1.0, 0.55, up);
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 1.4);
	float close = smoothstep(1.0, 9.0, length(VERTEX));
	ALBEDO = colour.rgb * power * (smoke * 0.55 + bits * 1.1) * ends * edge * strength * close;
}
