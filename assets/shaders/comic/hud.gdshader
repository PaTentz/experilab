shader_type canvas_item;
// The HUD: flat bars in a thick black frame, cut off at a slant. Never the crosshair and its ring.
varying vec2 px;
void vertex() { px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec4 c = COLOR;
	vec2 size = 1.0 / max(fwidth(UV), vec2(1e-5));
	bool box = size.x < 1400.0 && size.y < 60.0 && size.y > 3.0 && c.a > 0.02;
	float low = min(c.r, min(c.g, c.b)), high = max(c.r, max(c.g, c.b));
	if (box) {
		float cut = (1.0 - UV.y) * size.y * 0.55;
		float from_end = (1.0 - UV.x) * size.x - UV.y * size.y * 0.6;
		if (high - low > 0.15) {
			vec3 hue = mix(c.rgb, (c.rgb - low) / (high - low), 0.35);
			c.rgb = hue * (UV.y < 0.55 ? 1.0 : 0.62);
			c.rgb = mix(c.rgb, vec3(1.0, 0.93, 0.80), step(0.16, UV.y) * step(UV.y, 0.30) * step(6.0, UV.x * size.x) * step(8.0, from_end) * step(fract((px.x) / 90.0), 0.86));
		} else if (high < 0.35) {
			c.rgb = vec3(0.018, 0.015, 0.024);
			c.a = 1.0;
		}
		c.a *= smoothstep(-0.7, 0.7, from_end);
	}
	COLOR = c;
}
