shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// The line a blade drags through the wall (WallLine): white where it's fresh, then only the pale light behind the gap, then nothing.
// UV = metres to its side, metres along it. UV2.x = how fresh it is (1 = now), UV2.y = 0 at its ends.

uniform vec3 colour : source_color = vec3(0.62, 0.74, 0.95);
uniform float bright = 2.2;
uniform float gap = 0.15;

float rand(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void fragment() {
	float d = abs(UV.x);
	float m = UV.y;
	float s = sign(UV.x) * 31.0;
	float left = UV2.x;
	float thin = smoothstep(0.0, 0.5, left) * UV2.y;
	float edge = gap * (0.5 + 0.8 * noise1(m * 1.7 + s) + 0.3 * noise1(m * 8.0 + s)) * thin;
	float aa = fwidth(d) + 0.003;
	float open = 1.0 - smoothstep(edge - aa, edge + aa, d);
	float halo = exp(-max(d - edge, 0.0) * 7.0) * smoothstep(0.88, 0.35, d) * thin;
	float fresh = pow(left, 6.0);
	ALBEDO = mix(colour, vec3(1.0), fresh) * bright * (0.35 + 0.65 * left);
	ALPHA = clamp(max(open, halo * (0.12 + 0.4 * fresh)) * smoothstep(0.0, 0.2, left), 0.0, 1.0);
}
