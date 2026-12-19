shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// RITUAL LOOP's fire, in the game's own colors and its own big pixels: every spot has some heat, and the cold eats into
// it from above, moving up. Where the heat is: from a picture (the burning letters), a wall (the ring), or one flame.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform int kind = 0;                     // 0 a wall of fire, 1 one flame, 2 from the picture
uniform sampler2D fuel : filter_linear, repeat_disable, hint_default_black;
uniform vec2 pixels = vec2(140.0, 14.0);  // how many of its pixels it's wide and high
uniform float speed = 22.0;               // pixels a second it climbs
uniform float cold = 1.0;                 // more: lower flames
uniform float bright = 1.5;
instance uniform float strength : hint_range(0.0, 2.0) = 1.0;

const vec3 HEAT[12] = {vec3(0.157, 0.024, 0.031), vec3(0.290, 0.031, 0.0), vec3(0.431, 0.063, 0.0), vec3(0.596, 0.102, 0.0), vec3(0.753, 0.173, 0.0), vec3(0.878, 0.267, 0.0), vec3(0.941, 0.376, 0.0), vec3(1.0, 0.541, 0.039), vec3(1.0, 0.659, 0.110), vec3(1.0, 0.8, 0.235), vec3(1.0, 0.886, 0.478), vec3(1.0, 0.984, 0.816)};

void fragment() {
	vec2 cell = floor(vec2(UV.x, 1.0 - UV.y) * pixels);
	vec2 p = (cell + 0.5) / pixels;
	float t = floor(TIME * 18.0) / 18.0;
	float hot;
	if (kind == 2) {
		float away = (n2(vec2(cell.x * 0.16, cell.y * 0.12 - t * 3.0)) - 0.5) * 0.045 * smoothstep(0.25, 0.8, p.y);   // (the flames sway)
		hot = texture(fuel, vec2(p.x + away, 1.0 - p.y)).r;
	} else if (kind == 1) {
		float lean = (n2(vec2(t * 2.0, p.y * 2.0)) - 0.5) * 0.5 * p.y;
		float wide = 0.42 * sqrt(max(0.0, 1.0 - p.y)) * smoothstep(-0.10, 0.22, p.y);
		hot = (1.0 - p.y * 0.75) * (1.0 - smoothstep(wide * 0.35, wide + 0.001, abs(p.x - 0.5 - lean)));
	} else {
		hot = 1.0 - p.y;
	}
	vec2 q = vec2(cell.x * 0.33, cell.y * 0.20 - t * speed * 0.20);
	float eat = n2(q + vec2(n2(q * 0.6 + t) * 1.5, 0.0)) * 0.62 + n2(q * 2.3 + 11.0) * 0.38;
	float h = hot * (0.62 + 0.75 * eat) * strength - (1.0 - hot) * cold * (1.0 - eat) * 1.3;
	if (h < 0.16)
		discard;
	vec3 c = HEAT[int(clamp((h - 0.10) * 11.5, 0.0, 11.0))];
	ALBEDO = pow(c, vec3(2.2)) * bright;
}
