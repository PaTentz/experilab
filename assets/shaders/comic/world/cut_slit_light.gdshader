// Written by tools/comic/writer from res://assets/shaders/cut_slit_light.gdshader: don't change it here. (made from: f8e548c739c416a320f4066d1a1141aa)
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
	ALPHA = (UV.y < 0.22 ? 0.42 : UV.y < 0.55 ? 0.22 : 0.09);   // (thin: you have to see who is behind it)
}
