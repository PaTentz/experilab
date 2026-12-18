shader_type spatial;
render_mode unshaded;
// Her sign's name, as on the game's own sign: the L of LEMONS has a loose wire and goes out now and then (THREE EMONS).
uniform vec4 neon : source_color = vec4(1.0, 0.16, 0.50, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.62, 0.80, 1.0);
uniform vec2 loose = vec2(-0.06, 0.064);   // where that L is, from x to x, metres
uniform float glow = 1.25;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

void fragment() {
	float turn = fract(TIME * 0.083);   // (every 12 seconds: it buzzes, then it's out for three)
	float buzz = step(0.5, fract(sin(floor(TIME * 17.0)) * 4373.1));
	float off = step(turn, 0.35) * mix(buzz, 1.0, step(0.10, turn));
	float here = step(loose.x, at.x) * step(at.x, loose.y);
	vec3 c = mix(neon.rgb, core.rgb, step(0.9, way.z));
	ALBEDO = c * glow * mix(1.0, 0.06, here * off);
}
