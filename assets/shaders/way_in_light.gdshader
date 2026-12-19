shader_type spatial;
// The light that falls into a boss's hall through the hole it cut (WayIn). UV.y: 0 = at the hole, 1 = where it's gone.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec3 colour : source_color = vec3(0.70, 0.80, 0.95);
instance uniform float power = 0.0;

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float near = smoothstep(1.0, 6.0, -VERTEX.z);
	ALBEDO = colour * power * pow(1.0 - UV.y, 1.6) * face * near;
}
