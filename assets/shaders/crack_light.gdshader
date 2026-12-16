shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Light coming through a crack (Knock's door): a thin bright line along Y with a soft glow beside it, broken up where
// the wood sits tight, flickering as if something moves in front of it.

uniform vec4 tint : source_color = vec4(0.45, 0.36, 1.0, 1.0);
uniform float bright : hint_range(0.0, 12.0) = 3.0;
uniform float line : hint_range(0.005, 0.5) = 0.06;        // how much of its width the bright line is
instance uniform float lit = 1.0;
instance uniform float seed = 0.0;

float hash1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float wander(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash1(i), hash1(i + 1.0), f); }

void fragment() {
	float y = UV.y * 17.0 + seed * 31.0;
	float off = abs(UV.x - 0.5 + (wander(y * 0.6) - 0.5) * 0.12) * 2.0;
	float open = smoothstep(0.22, 0.60, wander(y) * 0.65 + wander(y * 3.3 + 9.0) * 0.35);
	float moves = 0.65 + 0.35 * wander(TIME * 6.0 + UV.y * 2.5 + seed * 7.0);
	float l = smoothstep(line, line * 0.4, off) * 1.6 + pow(max(1.0 - off, 0.0), 3.0) * 0.22;
	ALBEDO = tint.rgb * l * open * moves * bright * lit * smoothstep(0.0, 0.04, UV.y) * smoothstep(1.0, 0.96, UV.y);
}
