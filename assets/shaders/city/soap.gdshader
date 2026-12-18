shader_type spatial;
// A bar of soap for somebody very big, used: soft edges, cracks, foam that slides down, a hair or two.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 soap : source_color = vec4(0.80, 0.36, 0.52, 1.0);

void fragment() {
	float side = COLOR.g * 10.0;
	vec2 p = side < 3.5 ? UV - vec2(0.0, UV2.y * 0.5) : UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec2 from = UV2 * 0.5 - abs(p);
	vec2 bend = smoothstep(vec2(0.45), vec2(0.0), from) * sign(p);
	NORMAL = normalize(NORMAL + (TANGENT * bend.x + BINORMAL * bend.y) * 0.8);
	float marble = fbm(p * 0.8 + vec2(fbm(p * 1.3 + side), side) * 2.0);
	vec3 c = soap.rgb * (0.65 + 0.6 * marble);
	c *= 1.0 - 0.5 * smoothstep(0.03, 0.0, abs(n2(p * 1.1 + side * 5.0) - 0.5)) * smoothstep(0.45, 0.6, marble);
	float hair = abs(p.x - 0.5 * sin(p.y * 2.3 + side * 4.0) - 0.25 * sin(p.y * 5.1) - 0.5) - 0.012;
	c = mix(c, vec3(0.02), in_it(hair, px) * step(abs(p.y), 0.95));
	vec2 f = vec2(p.x, p.y + TIME * 0.05);
	float foam = smoothstep(0.1, 0.5, n2(vec2(p.x * 1.5, side * 3.0)) + (p.y - UV2.y * 0.5) * 0.9) * step(side, 3.5);
	vec2 cell = fract(f / 0.22) - 0.5;
	foam *= 0.5 + 0.5 * in_it((length(cell) - 0.36) * 0.22, px);
	c = mix(c, vec3(0.62, 0.50, 0.56), foam * 0.7);
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.2;
	EMISSION = c * 0.22;
}
