shader_type spatial;
// Lays the picture of the enemies you see through (SeeThroughPicture) over yours, as thinly as each of them shows. What stands in front of them stays in front.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
#include "res://assets/shaders/comic/see_through/packed.gdshaderinc"
uniform sampler2D alone : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.018, 0.015, 0.024);
uniform vec4 where = vec4(-1.0, -1.0, 1.0, 1.0);   // the part of the screen they're in
uniform int many = 0;        // how many they are
uniform vec4 middle[8];      // each one's middle (world), and how wide it is
uniform float shows[8];      // ...and how much of it you see, 0..1

void vertex() { POSITION = vec4(mix(where.xy, where.zw, VERTEX.xy * 0.5 + 0.5), 1.0, 1.0); }

void fragment() {
	vec3 c;
	float nearness, much;
	seen_heard(texture(alone, SCREEN_UV).rgb, ink, c, nearness, much);
	if (nearness <= 0.0) { discard; }
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	if (at.w / max(-at.z, 1e-4) > nearness * 1.03) { discard; }   // (a pillar, or she herself, is in front of that spot of it)
	float show = many > 0 ? shows[0] : 0.0;
	if (many > 1) {   // (whose spot it is: the nearest one's)
		vec3 spot = (INV_VIEW_MATRIX * vec4(at.xyz / (-at.z * nearness), 1.0)).xyz;
		float least = 1e9;
		for (int i = 0; i < many; i++) {
			float off = distance(spot, middle[i].xyz) / middle[i].w;
			if (off < least) { least = off; show = shows[i]; }
		}
	}
	ALBEDO = c;
	ALPHA = much * show;
}
