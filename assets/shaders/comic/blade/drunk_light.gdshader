shader_type spatial;
// The light he drinks out of the walls: solid ribbons, black round them. COLOR.a = how bright it is there: here, how wide.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
void fragment() {
	float v = abs(UV.y - 0.5) * 2.0, b = clamp(COLOR.a, 0.0, 1.0), wide = 0.85 * sqrt(b), k = clamp(fwidth(v), 0.01, 0.5);
	float line = b < 0.10 ? 0.16 : wide * 0.62;   // (the faint thread along the way: just a thin line)
	ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), vec3(0.80, 0.80, 1.0) * (b > 0.45 ? 1.15 : 0.62), smoothstep(line + k * 0.5, line - k * 0.5, v));
	ALPHA = b < 0.10 ? smoothstep(line + k, line, v) * step(0.01, b) * 0.5 : smoothstep(wide + k, wide, v);
}
