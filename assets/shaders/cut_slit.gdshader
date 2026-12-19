shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
// The line a flying cut leaves in the floor and the wall (CutSlit): a torn gash with chipped, paler edges. Burning, its inside glows and the
// place where the blades will come fills up from the middle. Burnt out, only the gash is left. UV = metres to the side, metres along it.

instance uniform vec4 colour : source_color = vec4(1.0, 0.02, 0.02, 1.0);
instance uniform float half_wide = 0.9;
instance uniform float gash = 0.08;      // half as wide as the scar
instance uniform float heat = 1.0;       // 1 = burning, 0 = a scar
instance uniform float fill = 0.0;       // how much of where it hurts is full: 1 = now
instance uniform float ends_at = 1000000.0;

float rand(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float d = abs(UV.x);
	float m = UV.y;
	float s = sign(UV.x) * 31.0;                                                        // (its two sides are torn differently)
	float thin = smoothstep(0.0, 1.2, m) * smoothstep(0.0, 1.5, ends_at - m);            // (it runs out at both ends)
	float edge = gash * (0.55 + 0.6 * noise1(m * 2.3 + s) + 0.35 * noise1(m * 9.0 + s)) * thin;
	float chip = edge + gash * 1.6 * thin * pow(noise1(m * 5.0 - s), 2.0);
	float aa = fwidth(d) + 0.004;
	float in_gash = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float in_chip = 1.0 - smoothstep(chip - aa, chip + aa, d);
	float full = half_wide * fill;
	float zone = fill > 0.0 ? 0.22 : 0.0;
	zone = max(zone, fill > 0.0 ? (1.0 - smoothstep(full - aa, full + aa, d)) * 0.95 : 0.0);
	float glow = heat * exp(-max(d - edge, 0.0) * 9.0) * thin;
	vec3 stone = mix(vec3(0.16, 0.155, 0.15), vec3(0.002), in_gash);
	ALBEDO = mix(stone, vec3(0.0), max(zone, glow));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = colour.rgb * (zone > 0.5 ? 1.0 : zone) + mix(colour.rgb, vec3(1.0, 0.75, 0.65), in_gash * heat) * glow * 1.8;
	ALPHA = clamp(max(max(in_gash, in_chip * 0.85), max(zone, glow * 0.8)), 0.0, 1.0);
}
