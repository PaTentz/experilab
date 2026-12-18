shader_type spatial;
// The big copiers outside the offices. The light goes over, and it's always the same picture.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 plastic : source_color = vec4(0.50, 0.47, 0.36, 1.0);
uniform vec4 lamp : source_color = vec4(0.10, 0.90, 0.45, 1.0);

const vec3 EDGE = vec3(0.04, 0.90, 0.50);

// what people always copy
float cheeks(vec2 q) {
	float d = length((vec2(abs(q.x) - 0.17, q.y)) * vec2(1.0, 0.92)) - 0.22;
	return max(d, -max(abs(q.x) - 0.012, abs(q.y + 0.04) - 0.17));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c = plastic.rgb * (0.6 + 0.6 * fbm(p * 1.6));
	vec3 shine = vec3(0.0);
	if (side > 3.5) {   // the glass on top
		float g = in_it(sd_box(p, UV2 * 0.5 - 0.40, 0.08), px);
		float bar = (fract(TIME * 0.16) * 1.6 - 0.8) * UV2.x;
		vec3 bed = vec3(0.01, 0.03, 0.02) + lamp.rgb * 0.5 * exp(-abs(p.x - bar) * 2.2);
		bed *= 1.0 - 0.8 * in_it(cheeks(p * 0.42), px);
		shine = bed * g * 1.2;
		c = mix(c, vec3(0.01), g);
		vec2 e = UV2 * 0.5 - abs(p);
		shine += EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
	} else {
		c *= 0.45 + 0.55 * smoothstep(0.01, 0.04 + px, abs(p.y - 1.72));
		c *= 0.45 + 0.55 * smoothstep(0.01, 0.03 + px, abs(p.y - 0.72));
		float slot = sd_box(p - vec2(0.0, 1.28), vec2(0.75, 0.30), 0.04);
		c = mix(c, vec3(0.008), in_it(slot, px));
		float come = smoothstep(0.1, 0.8, fract(TIME * 0.16 + COLOR.r));
		vec2 s = p - vec2(0.0, 1.95 - 0.70 * come);
		float sheet = in_it(max(sd_box(s, vec2(0.52, 0.40), 0.01), slot), px);
		vec3 paper = mix(vec3(0.48, 0.45, 0.34), vec3(0.05), in_it(abs(cheeks(s)) - 0.014, px) * 0.9);
		c = mix(c, paper, sheet);
		shine = paper * 0.10 * sheet + lamp.rgb * 0.10 * in_it(slot, px) * (1.0 - sheet);
		float button = length(vec2((fract(p.x / 0.22) - 0.5) * 0.22, p.y - 2.02)) - 0.05;
		shine += mix(lamp.rgb, vec3(1.0, 0.5, 0.05), step(0.5, h1(vec2(floor(p.x / 0.22), 3.0)))) * in_it(button, px) * step(abs(p.x), 0.77);
		float tray = abs(sd_box(p - vec2(0.0, 0.36), vec2(0.9, 0.24), 0.03)) - 0.02;
		c = mix(c, c * 0.4, in_it(tray, px));
		c = mix(c, vec3(0.07), in_it(sd_box(p - vec2(0.0, 0.48), vec2(0.22, 0.035), 0.02), px));
		shine += EDGE * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = 0.7;
	SPECULAR = 0.12;
	EMISSION = shine;
}
