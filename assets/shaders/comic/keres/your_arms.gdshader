shader_type spatial;
// Her arms as you see them yourself: her body's paint. See-through (Weapon Opacity under 1) they leave whole what is behind them: with depth_draw_always they'd cut a piece out of every splash.
render_mode cull_disabled, ambient_light_disabled;
#define SAYS_WHOSE NORMAL = kind_said(KIND_YOU, st_true);
#include "res://assets/shaders/comic/keres/body.gdshaderinc"
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: her arms as you see them yourself, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
}
