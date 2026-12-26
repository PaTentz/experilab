// Written by tools/comic/writer from res://assets/shaders/way_in_light.gdshader: don't change it here. (made from: 5f37c54ef581056b6012b9a0ad3a49e0)
shader_type spatial;
// The light that falls into a boss's hall through the hole it cut (WayIn). UV.y: 0 = at the hole, 1 = where it's gone.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 colour : source_color = vec3(0.70, 0.80, 0.95);
instance uniform float power = 0.0;

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float near = smoothstep(1.0, 6.0, -VERTEX.z);
	ALBEDO = colour * power * (UV.y < 0.2 ? 0.85 : UV.y < 0.5 ? 0.42 : UV.y < 0.8 ? 0.15 : 0.0) * face * near;
}
