shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never;
// A cut that stays in the wall of a boss's hall (WallCuts): a thin torn gap, and the pale, still light behind it. UV = metres to its side, metres
// along it. UV2.x = how long it is (below 0: it has no ends), UV2.y = its own number.

uniform vec3 colour : source_color = vec3(0.86, 0.84, 0.96);   // (WallCuts.LIGHT)
uniform float bright = 1.0;
uniform float gap = 0.055;       // half as wide as it's open, metres
instance uniform float shown = 1.0;
instance uniform float drunk = 0.0;   // its light ran out (into the boss, phase 3): a dark line

float rand(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float d = abs(UV.x);
	float m = UV.y;
	float s = sign(UV.x) * 31.0 + UV2.y;
	float thin = UV2.x < 0.0 ? 1.0 : smoothstep(0.0, 1.6, m) * smoothstep(0.0, 1.6, UV2.x - m);
	float edge = gap * (0.45 + 0.8 * noise1(m * 1.7 + s) + 0.3 * noise1(m * 8.0 + s)) * thin;
	float chip = edge + gap * 1.8 * thin * pow(noise1(m * 4.0 - s), 2.0);
	float aa = fwidth(d) + 0.003;
	float open = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float stone = 1.0 - smoothstep(chip - aa, chip + aa, d);
	float halo = exp(-max(d - edge, 0.0) * 8.0) * smoothstep(0.6, 0.3, d) * thin;
	float uneven = 0.6 + 0.4 * noise1(m * 0.7 + UV2.y * 3.0);
	ALBEDO = mix(vec3(0.16, 0.16, 0.17), vec3(0.002), open);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	EMISSION = colour * bright * shown * (1.0 - drunk) * uneven * (open * 1.1 + halo * 0.16);
	ALPHA = clamp(max(max(open, stone * 0.8), halo * 0.16 * bright * shown * (1.0 - drunk)), 0.0, 1.0) * smoothstep(0.0, 0.15, shown);
}
