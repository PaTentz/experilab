shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Light standing up out of a burning line (CutSlit), as high as its blades will reach: what you have to be over. UV.y: 0 = the floor, 1 = its top.

instance uniform vec4 colour : source_color = vec4(1.0, 0.02, 0.02, 1.0);
instance uniform float tall = 1.8;
instance uniform float rise = 1.0;

void vertex() {
	VERTEX -= NORMAL * tall * (1.0 - rise) * UV.y;
}

void fragment() {
	ALBEDO = colour.rgb;
	ALPHA = 0.34 * (1.0 - UV.y) * (1.0 - UV.y);   // (thin: you have to see who is behind it)
}
