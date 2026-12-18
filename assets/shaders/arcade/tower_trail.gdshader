shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// The burst behind the cube's leap: pale strokes that thin out down towards the tower. UV = across, along.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 pale : source_color = vec4(0.80, 0.58, 0.62, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float x = UV.x - 0.5;
	float strokes = smoothstep(0.35, 0.75, n2(vec2(UV.x * 13.0, UV.y * 1.2 - TIME * 0.9)));
	float edge = smoothstep(0.5, 0.30, abs(x));
	ALBEDO = pale.rgb;
	ALPHA = strength * edge * (0.35 + 0.65 * strokes) * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.85, UV.y);
}
