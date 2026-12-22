shader_type spatial;
// A column of rising air: the usual look of an Updraft. Bands of air slide up it, brightest in the
// middle of the column, fading at its two ends.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.45, 0.9, 1.0, 1.0);
uniform float speed = 0.9;   // how fast the bands rise

void fragment() {
	float bands = 0.5 + 0.5 * sin((UV.y * 9.0 + TIME * speed * 6.0));
	float edge = pow(1.0 - abs(UV.x * 2.0 - 1.0), 0.6);
	float fade = smoothstep(0.0, 0.08, 1.0 - UV.y) * smoothstep(0.0, 0.05, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = 1.0;
	ALBEDO *= (0.05 + 0.14 * bands) * fade * (0.4 + 0.6 * edge);
}
