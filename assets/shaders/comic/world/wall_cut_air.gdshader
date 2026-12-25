// Written by tools/comic/writer from res://assets/shaders/wall_cut_air.gdshader: don't change it here. (made from: 7660ab12c6ca5ae960906847ed3a3a14)
shader_type spatial;
// The light that falls into the hall through a cut in its wall (WallCuts): a thin, still sheet in the air, gone after a few metres. UV = metres
// along the cut, how far in it is (0..1). UV2.x = how long the cut is (below 0: it has no ends).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 colour : source_color = vec3(0.86, 0.84, 0.96);   // (WallCuts.LIGHT)
uniform float power = 0.12;
instance uniform float shown = 1.0;
instance uniform float drunk = 0.0;   // its light ran out (into the boss, phase 3)

void fragment() {
	float ends = UV2.x < 0.0 ? 1.0 : smoothstep(0.0, 2.2, UV.x) * smoothstep(0.0, 2.2, UV2.x - UV.x);
	float near = smoothstep(1.0, 6.0, -VERTEX.z);   // (not in your face when you run through it)
	ALBEDO = colour * power * shown * (1.0 - drunk) * ends * (UV.y < 0.18 ? 0.80 : UV.y < 0.45 ? 0.34 : UV.y < 0.75 ? 0.12 : 0.0) * near;
}
