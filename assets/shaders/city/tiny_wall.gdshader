shader_type spatial;
// What's behind the tiny houses, and the tiny neighborhood on their roof: dark plaster with pipes on the
// sides; streets, gardens and pools on top, seen from above.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 plaster : source_color = vec4(0.16, 0.12, 0.13, 1.0);

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 1.7);
	vec3 c = plaster.rgb * (0.6 + 0.8 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.9;
	if (COLOR.g > 0.35 && COLOR.g < 0.45) {
		vec2 block = vec2(2.0, 1.6);   // (the same blocks tools/city_shapes.gd stands the houses on)
		vec2 id = floor(p / block);
		vec2 q = (fract(p / block) - 0.5) * block;
		float road = sd_box(q, block * 0.5 - 0.16, 0.08);
		float a = h1(id + 3.0);
		vec3 lawn = mix(vec3(0.10, 0.22, 0.06), vec3(0.20, 0.28, 0.07), n2(p * 30.0)) * (0.7 + 0.5 * grime);
		if (a > 0.86) {
			float pool = sd_box(q, vec2(0.62, 0.40), 0.22);
			lawn = mix(vec3(0.40, 0.36, 0.30), lawn, in_it(-(pool - 0.07), px));
			float wet = in_it(pool, px);
			float ripples = smoothstep(0.35, 0.0, abs(n2(p * 11.0 + TIME * 0.5) - n2(p * 13.0 - TIME * 0.4)));
			lawn = mix(lawn, vec3(0.0, 0.10, 0.12), wet);
			shine += vec3(0.05, 0.75, 0.80) * (0.45 + 0.8 * ripples) * wet;
			rough = mix(rough, 0.05, wet);
		}
		c = mix(vec3(0.055, 0.055, 0.065) * (0.7 + 0.6 * grime), lawn, in_it(road, px));
		c = mix(c, vec3(0.34, 0.32, 0.30), in_it(abs(road - 0.02) - 0.012, px));
		vec2 lane = (fract(p / block + 0.5) - 0.5) * block;
		float dash_x = in_it(abs(lane.y) - 0.008, px) * step(0.5, fract(p.x * 5.0));
		float dash_y = in_it(abs(lane.x) - 0.008, px) * step(0.5, fract(p.y * 5.0));
		c = mix(c, vec3(0.5, 0.45, 0.2), max(dash_x, dash_y) * step(0.0, road) * clamp(1.0 - px * 20.0, 0.0, 1.0));
		vec2 lamp = (fract(p / block * 2.0) - 0.5) * block * 0.5;   // street lamps
		float pole = length(lamp - vec2(0.0, 0.26));
		shine += vec3(1.0, 0.6, 0.2) * (exp(-pole * 16.0) * 0.35 + in_it(pole - 0.012, px) * 2.0);
		float edge = min(UV2.x * 0.5 - abs(p.x), UV2.y * 0.5 - abs(p.y));   // a wall round the whole thing, with a light
		c = mix(c, vec3(0.20, 0.15, 0.14), in_it(edge - 0.16, px));
		shine = mix(shine, vec3(0.75, 0.12, 0.38) * 1.5, in_it(edge - 0.05, px));
	} else {
		float pipe = abs(fract(p.x * 1.3 + 0.2 * step(0.5, fract(p.y * 0.21))) - 0.5) / 1.3 - 0.03;
		c = mix(c, vec3(0.22, 0.12, 0.06), in_it(pipe, px));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	EMISSION = shine;
}
