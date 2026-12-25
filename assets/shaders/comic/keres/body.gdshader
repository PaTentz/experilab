shader_type spatial;
// Keres's body, drawn as a comic. See-through too it hides what of her is behind it (depth_draw_always): or her black lines are drawn over her hair.
render_mode cull_disabled, ambient_light_disabled, depth_draw_always;
#define SAYS_WHOSE NORMAL = kind_said(KIND_YOU, st_true);
#include "res://assets/shaders/comic/keres/body.gdshaderinc"
