shader_type spatial;
render_mode unshaded;
// The bulbs round Grandma's sign: the light runs round them (where each one is in the row: its color's red); one is dead (green).
uniform vec4 lit : source_color = vec4(1.0, 0.80, 0.22, 1.0);
uniform float speed = 1.6;
uniform float glow = 1.6;

void fragment() {
	float on = 0.35 + 0.65 * step(0.5, fract(COLOR.r * 12.0 - TIME * speed));
	on *= 1.0 - COLOR.g * 0.93;
	ALBEDO = lit.rgb * on * glow;
}
