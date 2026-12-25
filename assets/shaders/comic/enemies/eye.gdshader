shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform vec3 tint : source_color;
void fragment() { ALBEDO = tint; ROUGHNESS = KIND_SHINES; NORMAL = kind_said(KIND_ENEMY, normalize(NORMAL)); }
