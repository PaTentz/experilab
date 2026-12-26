// Written by tools/comic/writer from res://assets/shaders/cut_slit.gdshader: don't change it here. (made from: 0f31dd8802d9f20f620842bd576e54cb)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/noise1.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// The line a flying cut leaves in the floor and the wall (CutSlit): a torn gash with chipped, paler edges. Burning, its inside glows and the
// place where the blades will come fills up from the middle. Burnt out, only the gash is left. UV = metres to the side, metres along it.

instance uniform vec4 colour : source_color = vec4(1.0, 0.02, 0.02, 1.0);
instance uniform float half_wide = 0.9;
instance uniform float gash = 0.08;      // half as wide as the scar
instance uniform float heat = 1.0;       // 1 = burning, 0 = a scar
instance uniform float fill = 0.0;       // how much of where it hurts is full: 1 = now
instance uniform float ends_at = 1000000.0;

void fragment() {
	vec2 uv = pixel_look ? pixel_middle2(UV, vec2(16.0)) : UV;
	float d = abs(uv.x);
	float m = uv.y;
	float s = sign(uv.x) * 31.0;                                                        // (its two sides are torn differently)
	float thin = smoothstep(0.0, 1.2, m) * smoothstep(0.0, 1.5, ends_at - m);            // (it runs out at both ends)
	float edge = gash * (0.55 + 0.6 * noise1(m * 2.3 + s) + 0.35 * noise1(m * 9.0 + s)) * thin;
	float chip = edge + gash * 1.6 * thin * pow(noise1(m * 5.0 - s), 2.0);
	float aa = (pixel_look ? 0.0 : fwidth(d)) + 0.004;
	float in_gash = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float in_chip = 1.0 - smoothstep(chip - aa, chip + aa, d);
	float full = half_wide * fill;
	float zone = fill > 0.0 ? 0.22 : 0.0;
	zone = max(zone, fill > 0.0 ? (1.0 - smoothstep(full - aa, full + aa, d)) * 0.95 : 0.0);
	float glow = heat * exp(-max(d - edge, 0.0) * 9.0) * thin;
	float st_g = glow + (noise1(m * 14.0 + s) - 0.5) * 0.24 * step(0.01, glow);
	float st_a = clamp(fwidth(st_g), 0.004, 0.2);
	float st_wide = smoothstep(0.34 - st_a, 0.34 + st_a, st_g), st_hot = smoothstep(0.72 - st_a, 0.72 + st_a, st_g);
	vec3 st_c = mix(vec3(0.020, 0.020, 0.026), vec3(0.0016, 0.0012, 0.0022), in_gash);
	st_c = mix(st_c, colour.rgb * 0.36, step(0.1, zone) * step(zone, 0.5));
	st_c = mix(st_c, colour.rgb * 0.45, st_wide);
	st_c = mix(st_c, colour.rgb, max(st_hot, step(0.5, zone)));
	st_c = mix(st_c, vec3(1.0, 0.80, 0.62), in_gash * step(0.5, heat));
	ALBEDO = st_c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	
	ALPHA = max(max(in_gash, in_chip), max(step(0.5, zone), max(step(0.1, zone) * 0.55, st_wide)));
}
