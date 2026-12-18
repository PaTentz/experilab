shader_type spatial;
// What floats outside the glass walls: odd houses, a tram, a living airship. Colour = red: windows here (how
// many), green: which color of light, blue: how much of the second skin, alpha: 1 = a thing that only glows.
// UV = metres round it and up it (tools/city_shapes.gd).
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 skin_a : source_color = vec4(0.16, 0.20, 0.17, 1.0);
uniform vec4 skin_b : source_color = vec4(0.28, 0.16, 0.10, 1.0);
uniform vec2 window = vec2(1.6, 2.2);                              // one window every so many metres
uniform float brightness : hint_range(0.0, 6.0) = 1.3;
uniform float ribs : hint_range(0.0, 1.0) = 0.3;                   // lines round it

const vec3 BULB[5] = {vec3(1.0, 0.48, 0.12), vec3(0.06, 0.90, 0.52), vec3(1.0, 0.16, 0.44), vec3(0.52, 0.90, 0.08), vec3(0.10, 0.60, 1.0)};

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 bulb = BULB[int(COLOR.g * 4.99)];
	float wear = fbm(p * 0.35);
	vec3 c = mix(skin_a.rgb, skin_b.rgb, COLOR.b) * (0.55 + 0.8 * wear);
	c *= 1.0 - ribs * 0.6 * smoothstep(0.15, 0.0, abs(fract(p.y / window.y) - 0.5) * window.y - 0.9);
	vec3 shine = vec3(0.0);
	if (COLOR.a > 0.5) {
		shine = bulb * brightness * 1.3;
	} else if (COLOR.r > 0.02) {
		vec2 id = floor(p / window);
		vec2 q = (fract(p / window) - 0.5) * window;
		float a = h1(id + 3.0);
		float d = a < 0.4 ? length(q) - window.x * 0.30 : sd_arch(q + vec2(0.0, window.y * 0.30), window.x * 0.24, window.y * 0.62);
		float on = step(1.0 - COLOR.r, h1(id + 17.0));
		float near = clamp(1.3 - px / window.x * 2.0, 0.0, 1.0);
		float pane = mix(0.20, in_it(d, px), near);
		vec3 light_here = mix(bulb, BULB[int(h1(id + 5.0) * 4.99)], step(0.7, a));
		shine = light_here * brightness * pane * on * (0.6 + 0.5 * a);
		c = mix(c, c * 0.3, in_it(abs(d) - 0.10, px) * near);
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	shine += (vec3(0.02, 0.16, 0.12) + c * 0.6) * (0.16 + 0.9 * edge);
	ALBEDO = c;
	ROUGHNESS = 0.75;
	EMISSION = shine;
}
