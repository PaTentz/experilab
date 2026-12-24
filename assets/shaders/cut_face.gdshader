shader_type spatial;
// The inside of a body cut in two (BodyCutter): hot at the skin, darker toward the middle, cooling
// down as `glow` goes to 0. UV.x: 0 in the middle, 1 at the skin.
render_mode unshaded, cull_disabled, shadows_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 glow_color : source_color = vec4(1.0, 0.45, 0.1, 1.0);
uniform vec4 inside_color : source_color = vec4(0.03, 0.03, 0.035, 1.0);
uniform float glow = 4.0;
uniform float width = 0.45;

void fragment() {
	float rim = smoothstep(1.0 - width, 1.0, UV.x);
	if (pixel_look) {
		rim = floor(rim * 4.0 + 0.5) / 4.0;
	}
	float white = clamp(glow * 0.12, 0.0, 0.6) * rim;
	ALBEDO = inside_color.rgb + mix(glow_color.rgb, vec3(1.0), white) * rim * glow;
}
