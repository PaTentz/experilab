shader_type spatial;
// The tower machine's round wall, as on its cover: crooked bricks with ink between them, stormy violet up
// high, red further down, embers glowing out of the door at the foot. UV = metres (round it, up it).
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 high : source_color = vec4(0.30, 0.22, 0.42, 1.0);
uniform vec4 low : source_color = vec4(0.34, 0.14, 0.13, 1.0);
uniform vec4 ember : source_color = vec4(1.0, 0.34, 0.06, 1.0);
uniform float ember_glow : hint_range(0.0, 4.0) = 1.1;
uniform float own_light : hint_range(0.0, 1.0) = 0.16;   // how much of its color shows with no lamp near

const vec2 BRICK = vec2(0.1885, 0.084);   // (20 of them round it)

float height(vec2 p, out vec2 id) {
	p += (vec2(n2(p * 5.0), n2(p * 5.0 + 31.0)) - 0.5) * 0.022;   // (laid by hand)
	float row = floor(p.y / BRICK.y);
	p.x += row * BRICK.x * 0.5;
	id = vec2(mod(floor(p.x / BRICK.x), 20.0), row);
	vec2 m = (fract(p / BRICK) - 0.5) * BRICK;
	float d = sd_box(m, BRICK * 0.5 - 0.006, 0.012);
	return smoothstep(0.004, -0.012, d) * (0.75 + 0.25 * h1(id));
}

void fragment() {
	vec2 id;
	vec2 no;
	float h = height(UV, id);
	float px = max(length(dFdx(UV)), length(dFdy(UV)));
	float keep = clamp(1.4 - px * 90.0, 0.0, 1.0);
	NORMAL = normalize(mix(NORMAL, tilted(NORMAL, TANGENT, BINORMAL, h * 0.012, height(UV + vec2(0.004, 0.0), no) * 0.012, height(UV + vec2(0.0, 0.004), no) * 0.012, 0.004), keep));
	float up = smoothstep(0.5, 2.1, UV.y + (n2(UV * 3.0) - 0.5) * 0.5);
	vec3 c = mix(low.rgb, high.rgb, up) * (0.65 + 0.6 * h1(id + 3.0)) * (0.75 + 0.5 * fbm(UV * 22.0));
	c = mix(vec3(0.012, 0.008, 0.016), c, smoothstep(0.15, 0.6, h));
	float wet = smoothstep(0.62, 0.8, n2(vec2(UV.x * 16.0, UV.y * 1.3)));   // rain has run down it

	// The way in: an arch, dark, with the fire behind it.
	float door = sd_arch(UV - vec2(0.0, 0.10), 0.17, 0.56);
	float frame = in_it(abs(door - 0.035) - 0.032, px);
	float seams = step(0.12, fract(atan(UV.x, UV.y - 0.45) * 3.5));
	c = mix(c, vec3(0.20, 0.17, 0.22) * (0.4 + 0.6 * seams), frame);
	float inside = in_it(door, px);
	float fire = smoothstep(0.62, 0.05, UV.y + 0.10 * n2(vec2(UV.x * 9.0, UV.y * 5.0 - TIME * 0.6)));
	vec3 hot = ember.rgb * fire * fire * (0.75 + 0.25 * n2(vec2(TIME * 2.0, 4.0)));
	ALBEDO = mix(c, vec3(0.004), inside);
	ROUGHNESS = mix(mix(0.85, 0.5, wet), 1.0, inside);
	SPECULAR = 0.3 * (1.0 - inside);
	EMISSION = mix(c * own_light + ember.rgb * c * exp(-max(door, 0.0) * 9.0) * 1.2, hot, inside) * mix(1.0, ember_glow, inside);
}
