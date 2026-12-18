shader_type spatial;
// One of the nine tallest buildings in town: wooden blocks, three to a layer, every other layer turned. Some have
// been pulled out to go on top again, and somebody lives in the gap.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.46, 0.29, 0.13, 1.0);
uniform float layer = 1.25;

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	vec3 c;
	vec3 shine = vec3(0.0);
	float piece = UV2.x / 3.0;
	if (side > 3.5) {
		float i = floor(p.x / piece + 1.5);
		float gap = (0.5 - abs(fract(p.x / piece + 1.5) - 0.5)) * piece;
		c = wood_color.rgb * (0.5 + 0.25 * h1(vec2(i, 2.0))) * (0.6 + 0.6 * n2(vec2(p.x * 7.0, p.y * 0.7 + i * 9.0)));
		c *= 0.15 + 0.85 * smoothstep(0.0, 0.06 + px, gap);
	} else {
		float i = floor(p.y / layer);
		vec2 q = vec2(p.x, (fract(p.y / layer) - 0.5) * layer);
		bool ends = mod(i + (side > 1.5 ? 1.0 : 0.0), 2.0) < 0.5;
		float k = 0.0;
		vec2 half_size = vec2(UV2.x * 0.5, layer * 0.5);
		if (ends) {
			k = clamp(floor(p.x / piece + 1.5), 0.0, 2.0);
			q.x = p.x - (k - 1.0) * piece;
			half_size.x = piece * 0.5;
			k = mod(side, 2.0) < 0.5 ? k : 2.0 - k;   // (the same block comes out on the other side)
		}
		float a = h1(vec2(i * 3.0 + k, side > 1.5 ? 5.0 : 2.0));
		float d = sd_box(q, half_size - 0.025, 0.09);
		vec3 tone = wood_color.rgb * (0.55 + 0.6 * a);
		if (ends) {
			float rings = length(q * vec2(1.0, 1.8) + vec2(a - 0.5, 1.6 + a)) * 9.0 + 2.0 * n2(q * 2.0);
			c = tone * (0.75 + 0.22 * sin(rings) * clamp(1.0 - px * 6.0, 0.0, 1.0));
			float painted = in_it(abs(d + 0.17) - 0.05, soft);
			c = mix(c, PAINT[int(a * 4.99)] * 1.2, painted);
		} else {
			c = tone * (0.6 + 0.6 * n2(vec2(q.x * 0.6 + i * 7.0, q.y * 11.0)));
			float burnt = in_it(abs(sd_box(q, vec2(1.5, 0.30), 0.28)) - 0.04, soft);   // (the maker's mark)
			c *= 1.0 - 0.6 * burnt;
		}
		c *= 0.55 + 0.45 * smoothstep(0.0, 0.10, -d);
		bool gone = ends && i > 2.5 && i < 11.0 && fract(a * 7.7) < 0.42;
		if (gone) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
			float is_in = in_it(d - 0.02, soft);
			vec2 deep = q + behind(into, 0.9);
			vec3 lamp = mix(vec3(1.0, 0.46, 0.10), vec3(0.10, 0.75, 0.70), step(0.7, fract(a * 17.0)));
			vec3 seen = lamp * (0.10 + 0.75 * exp(-dot(deep - vec2(0.8 * sin(a * 40.0), 0.35), deep - vec2(0.8 * sin(a * 40.0), 0.35)) * 1.1));
			seen *= 0.5 + 0.5 * smoothstep(0.0, 0.03, abs(fract(deep.x / 0.5) - 0.5) * 0.5);
			vec2 w = (deep - vec2(0.9 * sin(TIME * 0.21 + a * 50.0), -0.62)) / 1.05;
			seen *= 1.0 - 0.94 * in_it(somebody(w, fract(a * 29.0), TIME * 0.5) * 1.05, max(soft, 0.02));
			shine = seen * is_in;
			c = mix(c, vec3(0.006), is_in);
		} else {
			c = mix(vec3(0.008, 0.005, 0.004), c, in_it(d, soft));
		}
		shine += c * 0.10;
	}
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.10;
	EMISSION = shine;
}
