shader_type spatial;
// Iron things you use: the ledges and bridges (a lit edge), the frames on the roofs, the beams you can hook
// (a glowing tube along them). The light's color says which, like the plain colors did.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 iron : source_color = vec4(0.085, 0.09, 0.10, 1.0);
uniform vec4 rust : source_color = vec4(0.26, 0.10, 0.035, 1.0);
uniform float rusty : hint_range(0.0, 1.0) = 0.4;
uniform vec4 tube : source_color = vec4(0.04, 0.85, 0.50, 1.0);       // the light
uniform float tube_power : hint_range(0.0, 8.0) = 1.5;
uniform float tube_wide : hint_range(0.0, 0.3) = 0.05;             // half as wide, metres
uniform bool on_every_side = false;                                // on: a tube along the middle of each long side. Off: a lit edge round its top
uniform float grid : hint_range(0.0, 2.0) = 0.5;                   // what you stand on has a pattern this big (0 = none)

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float side = COLOR.g * 10.0;
	float wear = fbm(p * 2.2 + COLOR.r * 40.0);
	vec3 c = iron.rgb * (0.6 + 0.8 * wear);
	c = mix(c, rust.rgb * (0.5 + 0.8 * n2(p * 14.0)), smoothstep(0.62 - rusty * 0.35, 0.75 - rusty * 0.2, wear));
	vec2 m = side < 3.5 ? vec2(p.x, p.y - UV2.y * 0.5) : p;
	vec2 from_edge = UV2 * 0.5 - abs(m);
	float edge = min(from_edge.x, from_edge.y);
	vec3 n = NORMAL;
	float d;
	float there = 1.0;
	if (on_every_side) {
		bool lying = UV2.x > UV2.y;
		d = abs(lying ? m.y : m.x) - tube_wide;
		there = step(1.5, max(UV2.x, UV2.y));
		float along = lying ? m.x : m.y;
		float clamp_at = abs(fract(along / 3.0) - 0.5) * 3.0 - 0.10;   // iron bands that hold it
		there *= 1.0 - in_it(clamp_at, px);
		c = mix(c, iron.rgb * 1.8, in_it(clamp_at - 0.02, px));
	} else if (side > 3.5) {
		d = side < 4.5 ? abs(edge - 0.07) - tube_wide : 10.0;
		if (grid > 0.0) {   // raised bumps, so it's clear you can stand there
			vec2 s = p / grid * 2.0;
			vec2 g = fract(s) - 0.5;
			g = mod(floor(s.x) + floor(s.y), 2.0) < 0.5 ? g : vec2(g.y, -g.x);
			float bump = sd_line(g, vec2(-0.28, -0.28), vec2(0.28, 0.28)) - 0.09;
			c *= 1.0 + 0.7 * in_it(bump, px * 4.0 / grid * 0.5) * clamp(1.0 - px * 5.0, 0.0, 1.0);
		}
	} else {
		d = UV2.y > 1.0 ? abs(UV2.y - p.y - 0.10) - tube_wide : abs(m.y) - tube_wide * 1.4;   // (a post: near its top)
	}
	float on = in_it(d, px) * there;
	float spill = exp(-max(d, 0.0) * 14.0) * there;
	vec2 bolt = vec2(fract(p.x / 0.6) - 0.5, 0.0) * 0.6;
	float bolts = length(vec2(bolt.x, from_edge.y - 0.07)) - 0.030;
	c = mix(c, iron.rgb * 2.2, in_it(bolts, px) * step(side, 3.5) * step(0.3, UV2.y) * (1.0 - on));
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.05, edge));
	NORMAL = n;
	ALBEDO = c;
	METALLIC = 0.45;
	ROUGHNESS = 0.45 + 0.3 * wear;
	EMISSION = tube.rgb * tube_power * (on + 0.07 * spill);
}
