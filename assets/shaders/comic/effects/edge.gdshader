shader_type spatial;
// The light that creeps along what's about to hit you while you can still parry it: a flat white line with ink round it, through everything, as in the game.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled, fog_disabled;
void fragment() {
	float v = abs(UV.y - 0.5) * 2.0, b = clamp(COLOR.a, 0.0, 1.0), wide = 0.08 + 0.20 * b, k = clamp(fwidth(v), 0.01, 0.3);
	ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), vec3(1.6), smoothstep(wide + k * 0.5, wide - k * 0.5, v));
	ALPHA = smoothstep(wide + 0.17 + k, wide + 0.17, v) * step(0.03, b);
}
