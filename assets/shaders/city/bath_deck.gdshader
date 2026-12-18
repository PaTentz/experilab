shader_type spatial;
// The lava baths' decks, the posts under them and the blocks in the lava: worn tiles to stand on with a lit edge,
// iron and pipes below, posts that glow where they stand in the lava.
#include "res://assets/shaders/city/city.gdshaderinc"
#include "res://assets/shaders/city/lava_light.gdshaderinc"

uniform vec4 iron : source_color = vec4(0.085, 0.085, 0.095, 1.0);
uniform vec4 cream : source_color = vec4(0.50, 0.44, 0.33, 1.0);
uniform vec4 edge_light : source_color = vec4(0.04, 0.85, 0.50, 1.0);
uniform float tile = 0.5;                                          // one tile, metres

const vec3 GLAZE[3] = {vec3(0.010, 0.105, 0.110), vec3(0.150, 0.018, 0.065), vec3(0.020, 0.040, 0.140)};

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// tiles of two colors: pick = 1 where the second one goes
vec3 tiles(vec2 p, float t, float pick, vec3 glaze, float px) {
	vec2 id = floor(p / t);
	vec2 q = 0.5 * t - abs(fract(p / t) * t - 0.5 * t);
	float near = clamp(1.4 - px / t * 4.0, 0.0, 1.0);
	float a = h1(id + 31.0);
	vec3 c = mix(glaze, cream.rgb, pick) * mix(1.0, 0.65 + 0.7 * a, near);
	c = mix(c, vec3(0.05, 0.035, 0.03), step(0.95, h1(id + 8.0)) * near * 0.9);   // (some fell off)
	return c * mix(0.85, 1.0 - 0.75 * in_it(min(q.x, q.y) - 0.018, px), near);
}

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float side = floor(COLOR.g * 10.0 + 0.5);
	vec3 glaze = GLAZE[int(COLOR.r * 2.99)];
	float wear = fbm(p * 0.9 + COLOR.r * 40.0);
	vec3 rust_iron = mix(iron.rgb * (0.6 + 0.8 * wear), vec3(0.20, 0.07, 0.025), smoothstep(0.50, 0.75, wear));
	vec3 c = rust_iron;
	vec3 shine = vec3(0.0);
	float rough = 0.6;
	if (side > 4.5) {   // under it: beams across, pipes between them
		float beam = abs(fract(p.x / 2.8) - 0.5) * 2.8 - 0.14;
		float pipe = abs(fract(p.y / 2.2) - 0.5) * 2.2 - 0.13;
		c *= mix(0.45, 1.5, max(in_it(beam, px), in_it(pipe, px) * 0.8));
		c *= 1.0 - 0.5 * in_it(abs(pipe) - 0.02, px);
		shine = lava_light(at, 1.0, TIME) * (0.16 + 0.55 * max(in_it(beam, px), in_it(pipe, px)));
	} else if (side > 3.5) {   // what you stand on
		vec2 from = UV2 * 0.5 - abs(p);
		float edge = min(from.x, from.y);
		vec2 id = floor(p / tile);
		float big = max(UV2.x, UV2.y);
		// a band round it, and rings of the second color in the middle
		float ring = fract((abs(id.x + 0.5) + abs(id.y + 0.5)) * 0.125);
		float pick = big > 5.0 ? max(step(abs(edge - 0.75), 0.25), step(ring, 0.15)) : mod(id.x + id.y, 2.0);
		c = tiles(p, tile, pick, glaze, px);
		c = mix(c, c * 0.35, smoothstep(0.52, 0.72, fbm(p * 0.5 + COLOR.r * 90.0)) * 0.8);
		float d = abs(edge - 0.07) - 0.05;
		c = mix(c, iron.rgb, in_it(edge - 0.18, px));
		shine = edge_light.rgb * 1.5 * (in_it(d, px) + 0.07 * exp(-max(d, 0.0) * 14.0));
		rough = 0.5;
	} else if (UV2.x < 1.1 && UV2.y > 3.5) {   // a post: tiles going round it like on a candy stick, hot at its foot
		float turn = p.x + (side < 0.5 ? 0.0 : (side < 1.5 ? 2.0 : (side < 2.5 ? 3.0 : 1.0)));
		float pick = step(fract((floor(turn / 0.25) * 0.25 + floor(p.y / 0.25) * 0.25) * 0.25), 0.36);
		c = tiles(p, 0.25, pick, glaze, px);
		float band = min(abs(fract(p.y / 3.0) - 0.93) * 3.0 - 0.16, 0.5 - abs(p.x) - 0.05);
		c = mix(c, rust_iron, in_it(band, px));
		float hot = exp(-p.y * 1.5) * (0.65 + 0.7 * fbm(vec2(p.x * 3.0, p.y * 2.0 - TIME * 0.25)));
		shine = vec3(1.0, 0.30, 0.03) * hot * 1.3 + lava_light(at, 0.2, TIME);
		c *= 1.0 - 0.7 * exp(-p.y * 0.9);
	} else {   // an edge, or the side of a block
		float d = UV2.y > 1.0 ? abs(UV2.y - p.y - 0.10) - 0.05 : abs(p.y - UV2.y * 0.5) - 0.07;
		if (UV2.y > 1.0) {
			c = tiles(p, 0.25, step(abs(p.y - 0.85), 0.13), glaze, px);
			shine = vec3(1.0, 0.30, 0.03) * exp(-p.y * 3.0) * 0.9 + lava_light(at, 0.2, TIME);
		}
		shine += edge_light.rgb * 1.5 * (in_it(d, px) + 0.07 * exp(-max(d, 0.0) * 14.0));
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	EMISSION = shine;
}
