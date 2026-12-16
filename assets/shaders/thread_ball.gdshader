shader_type spatial;
// The ball of thread a Knot is tied round: every winding glows, the dark between them doesn't. It beats.
// Baked into the mesh: colour r = the dark between the threads, g = light.
uniform vec4 colour : source_color = vec4(0.70, 1.0, 0.80, 1.0);
uniform float energy : hint_range(0.0, 8.0) = 1.0;
instance uniform float lit = 0.35;    // how bright now

void fragment() {
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(colour.rgb * 0.5, vec3(0.005), COLOR.r);
	ROUGHNESS = 0.35;
	float beat = 0.8 + 0.2 * sin(TIME * 5.0 + UV.y * 9.0);
	EMISSION = colour.rgb * energy * lit * beat * (0.35 + 0.65 * edge) * (1.0 - COLOR.r) * (0.4 + 0.6 * COLOR.g);
}
