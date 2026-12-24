shader_type spatial;
// The cracks a crybaby leaves in the floor (tools/bodies/crybaby_crash.js), flat black over whatever is right there on the floor: a thin box round them, and what stands in it is asked of the depth
// picture. (The game's own floor cracks are only a soft shade in the comic look.)
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D picture : filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.018, 0.015, 0.024);
instance uniform float wide = 8.0;   // how wide it all is, metres
instance uniform float open = 1.0;   // how far out from the middle it's there, 0..1

void fragment() {
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	vec3 at = transpose(mat3(MODEL_MATRIX)) * ((INV_VIEW_MATRIX * vec4(v.xyz / v.w, 1.0)).xyz - MODEL_MATRIX[3].xyz);
	if (abs(at.y) > 0.07 || length(at.xz) > wide * 0.5 * open) { discard; }
	float dot_ = length(v.xyz / v.w) * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);   // (how big one dot of your screen is there, metres)
	float a = textureLod(picture, at.xz / wide + 0.5, max(log2(dot_ * float(textureSize(picture, 0).x) / wide), 0.0)).a;
	ALBEDO = ink;
	ALPHA *= smoothstep(0.35, 0.65, a);
}
