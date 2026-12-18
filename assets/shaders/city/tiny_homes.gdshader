shader_type spatial;
// The building for people 40 cm high: hundreds of little houses stacked on each other, each painted its
// own color, with little windows, somebody in some of them, and doors. Each house is its own small box
// (tools/city_shapes.gd): UV = metres on its face, UV2 = the face's size, colour = red: chance, green: 1 on
// the street, blue: 0 a front, 0.5 a side, 1 a roof.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform float brightness : hint_range(0.0, 6.0) = 1.35;      // how bright the windows are
uniform float lived_in : hint_range(0.0, 1.0) = 0.62;  // how many are lit
uniform float dirt : hint_range(0.0, 1.0) = 0.55;

const vec3 PAINT[8] = {vec3(0.72, 0.44, 0.08), vec3(0.70, 0.20, 0.30), vec3(0.07, 0.42, 0.42), vec3(0.28, 0.58, 0.30),
	vec3(0.75, 0.32, 0.12), vec3(0.16, 0.34, 0.62), vec3(0.55, 0.60, 0.12), vec3(0.62, 0.52, 0.42)};
const vec3 BULB[5] = {vec3(1.0, 0.42, 0.08), vec3(1.0, 0.56, 0.16), vec3(0.04, 0.85, 0.50), vec3(1.0, 0.12, 0.42), vec3(0.50, 0.85, 0.06)};

void fragment() {
	float who = COLOR.r;
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 paint = PAINT[int(who * 7.99)];
	float grime = fbm(p * 2.3 + who * 31.0);
	vec3 c = paint * paint * (0.45 + 0.95 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.85;
	if (COLOR.b > 0.75) {   // a roof: rows of tiles
		c = mix(paint.gbr, vec3(0.30, 0.10, 0.07), 0.6) * (0.5 + 0.5 * grime);
		float row = fract(p.y * 18.0);
		c *= mix(1.0, 0.45 + 0.55 * smoothstep(0.0, 0.35, row), clamp(1.0 - px * 25.0, 0.0, 1.0));
	} else if (COLOR.b < 0.25) {
		vec2 n = max(vec2(1.0), floor(UV2 / vec2(0.46, 0.50)));
		vec2 cell = UV2 / n;
		vec2 at = vec2(p.x + UV2.x * 0.5, p.y) / cell;
		vec2 id = floor(at) + floor(who * 900.0);
		vec2 q = (fract(at) - vec2(0.5, 0.0)) * cell;
		float a = h1(id);
		float b = h1(id + 71.0);
		bool door = COLOR.g > 0.5 && floor(at.y) < 0.5 && (n.x < 1.5 || mod(floor(at.x), 2.0) < 0.5);
		bool upper_door = !door && a > 0.90;   // (a door up there too, and nothing under it)
		float wide = cell.x * mix(0.22, 0.34, b);
		float d;
		if (door || upper_door) {
			wide = 0.105;
			d = sd_arch(q, wide, 0.38);
		} else if (a < 0.28) {
			wide = min(wide, 0.13);
			d = length(q - vec2(0.0, 0.29)) - wide;
		} else if (a < 0.6) {
			d = sd_arch(q - vec2(0.0, 0.14), wide, 0.30);
		} else {
			d = sd_box(q - vec2(0.0, 0.29), vec2(wide, 0.135), 0.02);
		}
		float near = clamp(1.0 - px * 9.0, 0.0, 1.0);   // (far off: just lit spots)
		float rain = smoothstep(0.35, 0.75, n2(vec2(p.x * 26.0, p.y * 1.5) + who * 9.0)) * smoothstep(wide + 0.03, wide - 0.02, abs(q.x)) * smoothstep(0.16, 0.0, q.y);
		c *= 1.0 - dirt * 0.6 * rain * near;
		c = mix(c, paint * 0.16 + 0.015, in_it(d - 0.028, px) * 0.9);   // its frame
		float sill = sd_box(q - vec2(0.0, 0.135), vec2(wide + 0.035, 0.014), 0.004);
		if (!(door || upper_door)) {
			c = mix(c, vec3(0.36, 0.33, 0.28), in_it(sill, px) * near);
		}
		float pane = in_it(d, px);
		if (door || upper_door) {
			vec3 wood = mix(paint.brg, vec3(0.25, 0.12, 0.06), 0.35) * (0.7 + 0.3 * step(0.015, abs(abs(q.x) - 0.045)));
			float knob = in_it(length(q - vec2(0.062, 0.17)) - 0.012, px);
			c = mix(c, mix(wood, vec3(0.8, 0.6, 0.2), knob), pane);
			float lamp = length(q - vec2(0.0, 0.43));
			shine += vec3(1.0, 0.62, 0.22) * (in_it(lamp - 0.018, px) * brightness + exp(-lamp * 14.0) * 0.25) * near;
		} else {
			vec3 bulb = BULB[int(h1(id + 13.0) * 4.99)];
			float on = step(1.0 - lived_in, b);
			float flicker = a > 0.55 && a < 0.6 ? 0.5 + 0.5 * n2(vec2(TIME * 7.0, b * 90.0)) : 1.0;   // (somebody's watching something)
			vec3 room = curtain(q - vec2(0.0, 0.15), vec2(wide * 2.0, 0.27), bulb, fract(a * 17.3 + b), TIME, px);
			float cross_bars = min(abs(q.x), abs(q.y - 0.29)) - 0.007;
			room = mix(bulb * 0.62, room, near) * (1.0 - 0.85 * in_it(cross_bars, px) * step(0.6, a) * near);
			c = mix(c, vec3(0.015, 0.02, 0.03), pane);
			shine += room * on * flicker * brightness * pane;
			rough = mix(rough, 0.15, pane * (1.0 - on));
		}
		float top = p.y - UV2.y + 0.045;   // a ledge along its top, in another color
		c = mix(c, paint.brg * 0.8, in_it(-top, px));
		c *= mix(1.0, 0.35, smoothstep(0.10, 0.0, -top) * step(top, 0.0) * near);
		c *= mix(0.45, 1.0, smoothstep(0.0, 0.05, UV2.x * 0.5 - abs(p.x)));
	} else {
		c *= 0.55;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	EMISSION = shine;
}
