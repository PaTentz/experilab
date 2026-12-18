shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;
// Steam out of a grate in the street: one standing quad that turns to you, its origin at the grate. Thins
// out when you run through it.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 tint : source_color = vec4(0.35, 0.75, 0.62, 1.0);
uniform float thick : hint_range(0.0, 1.0) = 0.40;
uniform float rise : hint_range(0.0, 4.0) = 0.9;
instance uniform float shift = 0.0;
varying float away;

void vertex() {
	vec3 to = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	vec2 flat_way = normalize(to.xz + 1e-4);
	VERTEX = (VERTEX.x * vec3(flat_way.y, 0.0, -flat_way.x) + vec3(0.0, VERTEX.y, 0.0));
	away = length(to.xz);
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 1.0 - UV.y);
	float bend = (n2(vec2(p.y * 2.0 - TIME * rise * 0.6, shift)) - 0.5) * 0.5 * p.y;
	float wide = 0.10 + 0.34 * p.y;
	float shape = smoothstep(wide, wide * 0.15, abs(p.x - bend));
	float puffs = fbm(vec2(p.x * 4.0 - bend * 3.0, p.y * 3.0 - TIME * rise) + shift * 7.0);
	float a = shape * smoothstep(0.25, 0.75, puffs) * smoothstep(0.0, 0.06, p.y) * smoothstep(1.0, 0.35, p.y);
	ALBEDO = tint.rgb * (0.5 + 0.5 * puffs);
	ALPHA = a * thick * smoothstep(0.8, 3.0, away);
}
