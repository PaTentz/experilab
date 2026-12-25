// Written by tools/comic/writer from res://assets/shaders/wall_cut.gdshader: don't change it here. (made from: 96167b0afb4ce9f4dd4c81687dcffede)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/noise1.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// A cut that stays in the wall of a boss's hall (WallCuts): a thin torn gap, and the pale, still light behind it. UV = metres to its side, metres
// along it. UV2.x = how long it is (below 0: it has no ends), UV2.y = its own number.

uniform vec3 colour : source_color = vec3(0.86, 0.84, 0.96);   // (WallCuts.LIGHT)
uniform float bright = 1.0;
uniform float gap = 0.055;       // half as wide as it's open, metres
instance uniform float shown = 1.0;
instance uniform float drunk = 0.0;   // its light ran out (into the boss, phase 3): a dark line

void fragment() {
	vec2 uv = pixel_look ? pixel_middle2(UV, vec2(12.0)) : UV;
	float d = abs(uv.x);
	float m = uv.y;
	float s = sign(uv.x) * 31.0 + UV2.y;
	float thin = UV2.x < 0.0 ? 1.0 : smoothstep(0.0, 1.6, m) * smoothstep(0.0, 1.6, UV2.x - m);
	float edge = gap * (0.45 + 0.8 * noise1(m * 1.7 + s) + 0.3 * noise1(m * 8.0 + s)) * thin;
	float chip = edge + gap * 1.8 * thin * pow(noise1(m * 4.0 - s), 2.0);
	float aa = (pixel_look ? 0.0 : fwidth(d)) + 0.003;
	float open = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float stone = 1.0 - smoothstep(chip - aa, chip + aa, d);
	float halo = exp(-max(d - edge, 0.0) * 8.0) * smoothstep(0.6, 0.3, d) * thin;
	float uneven = 0.6 + 0.4 * noise1(m * 0.7 + UV2.y * 3.0);
	float st_on = shown * (1.0 - drunk);
	float st_h = halo * st_on + (noise1(m * 11.0 + s) - 0.5) * 0.30 * step(0.02, halo);   // (short strokes of light on the stone round it)
	float st_a = clamp(fwidth(st_h), 0.004, 0.2);
	float st_l = smoothstep(0.55 - st_a, 0.55 + st_a, st_h);
	vec3 st_c = mix(vec3(0.0016, 0.0012, 0.0022), colour * 0.20 * bright, st_l * (1.0 - stone));
	ALBEDO = mix(st_c, colour * bright * (uneven > 0.78 ? 1.15 : 0.72), open * step(0.5, st_on));
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	
	ALPHA = max(max(open, stone), st_l) * step(0.08, shown);
}
