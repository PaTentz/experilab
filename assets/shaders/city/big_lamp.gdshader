shader_type spatial;
// The lamp over the Welcome Committee (the island above the spire): enamel on top, a bulb underneath, and what
// comes to every lamp at night.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 enamel : source_color = vec4(0.035, 0.17, 0.14, 1.0);
uniform vec4 light : source_color = vec4(1.0, 0.60, 0.20, 1.0);

const vec3 EDGE = vec3(0.04, 0.90, 0.50);

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c = enamel.rgb * (0.6 + 0.6 * fbm(p * 0.9));
	vec3 shine = vec3(0.0);
	float chip = smoothstep(0.66, 0.69, fbm(p * 1.4 + 11.0));
	c = mix(c, vec3(0.13, 0.055, 0.025), chip);
	if (side > 4.5) {          // from below
		float r = length(p);
		float shade = in_it(r - 5.5, px);
		vec3 inner = light.rgb * (0.10 + 0.55 * exp(-r * 0.45)) * (0.9 + 0.1 * cos(r * 9.0));
		float bulb = in_it(r - 1.5, px);
		inner = mix(inner, light.rgb * 1.5, bulb);
		float wire = abs(length(p - vec2(0.0, 0.0)) - 0.6 - 0.16 * sin(atan(p.y, p.x) * 9.0)) - 0.05;
		inner = mix(inner, vec3(1.0, 0.85, 0.5) * 2.0, in_it(wire, px));
		for (int i = 0; i < 7; i++) {   // moths, the size of a dog
			float f = float(i);
			float t = TIME * (0.25 + 0.06 * f) + f * 2.4;
			vec2 m = vec2(cos(t), sin(t * 1.3 + f)) * (2.2 + 1.6 * h1(vec2(f, 2.0)));
			vec2 q = p - m;
			float turn = t * 2.0 + f;
			q = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn))) * q;
			float flap = 0.35 + 0.65 * abs(sin(TIME * (9.0 + f)));
			float moth = min(length(q * vec2(3.2, 1.0)) - 0.28, length(vec2(abs(q.x) / flap - 0.30, q.y - 0.06) * vec2(1.0, 1.3)) - 0.28);
			inner *= 1.0 - 0.93 * in_it(moth, px);
		}
		shine = inner * shade;
		c = mix(c * 0.6, vec3(0.05), shade);
		shine += EDGE * 0.5 * in_it(abs(min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y)) - 0.10) - 0.045, px);
	} else if (side > 3.5) {   // its top
		float ring = abs(fract(length(p) / 1.4) - 0.5) * 1.4;
		c *= 0.7 + 0.4 * smoothstep(0.0, 0.05 + px, ring);
		float slot = max(abs(fract(atan(p.y, p.x) / TAU * 12.0) - 0.5) * length(p) * 0.52 - 0.14, abs(length(p) - 3.4) - 0.55);
		shine = light.rgb * 0.55 * in_it(slot, px);
		c = mix(c, vec3(0.01), in_it(slot, px));
		vec2 e = UV2 * 0.5 - abs(p);
		shine += EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
	} else {
		c *= 0.6 + 0.5 * smoothstep(0.0, UV2.y, p.y);
		c = mix(c, vec3(0.40, 0.25, 0.08) * (0.6 + 0.5 * fbm(p * 2.0)), in_it(abs(p.y - 0.28) - 0.12, px));
		shine = light.rgb * 0.5 * in_it(p.y - 0.10, px) + EDGE * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 1.1;
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.12;
	EMISSION = shine + c * 0.10;
}
