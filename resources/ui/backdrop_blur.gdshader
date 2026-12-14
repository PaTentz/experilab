// The frosted-glass backdrop behind menus (UiStyle.backdrop): the game behind, blurred and tinted.
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint: source_color = vec4(0.08, 0.04, 0.14, 0.62);
uniform float lod = 2.6;
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, lod).rgb;
	c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))), 0.35);   // a bit washed out: the menu is the star
	COLOR = vec4(mix(c, tint.rgb, tint.a), 1.0);
}
