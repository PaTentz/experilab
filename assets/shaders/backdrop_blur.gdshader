// The frosted-glass backdrop behind menus: the game behind, blurred and tinted.
shader_type canvas_item;
#include "res://assets/shaders/pixels.gdshaderinc"
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint: source_color = vec4(0.08, 0.04, 0.14, 0.62);
uniform float lod = 2.6;
void fragment() {
	vec3 c = textureLod(screen, pixel_look ? pixel_middle2(SCREEN_UV, vec2(128.0, 72.0)) : SCREEN_UV, pixel_look ? 2.0 : lod).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.35);   // a bit washed out: the menu is the star
	if (pixel_look) {
		c = floor(sqrt(c) * 12.0 + 0.5) / 12.0;
		c *= c;
	}
	COLOR = vec4(mix(c, tint.rgb, tint.a), 1.0);
}
