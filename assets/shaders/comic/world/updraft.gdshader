// Written by tools/comic/writer from res://assets/shaders/updraft.gdshader: don't change it here. (made from: 002a37df9f37b339e7f537d748ce9b57)
shader_type spatial;
// A column of rising air: the usual look of an Updraft. Bands of air slide up it, brightest in the
// middle of the column, fading at its two ends.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.45, 0.9, 1.0, 1.0);
uniform float speed = 0.9;   // how fast the bands rise

void fragment() {
	float st_x = abs(UV.x * 2.0 - 1.0), bands = step(0.35, sin(UV.y * 11.0 + TIME * speed * 6.0 + st_x * st_x * 2.2));
	float edge = step(st_x, 0.93) * 0.5 + step(st_x, 0.55) * 0.5;
	float fade = smoothstep(0.0, 0.08, 1.0 - UV.y) * smoothstep(0.0, 0.05, UV.y);
	ALBEDO = tint.rgb;
	ALPHA = 1.0;
	ALBEDO *= (0.03 + 0.09 * bands) * fade * (0.4 + 0.6 * edge);
}
