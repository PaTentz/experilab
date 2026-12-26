shader_type spatial;
// Keres's body, drawn as a comic. See-through too it hides what of her is behind it (depth_draw_always): or her black lines are drawn over her hair.
render_mode cull_disabled, ambient_light_disabled, depth_draw_always;
#define SAYS_WHOSE NORMAL = kind_said(KIND_YOU, st_true);
#include "res://assets/shaders/comic/keres/body.gdshaderinc"
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: her arms as you see them yourself, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
}
