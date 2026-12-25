// Written by tools/comic/writer from nothing of the game's: don't change it here. (made from: 52c9a9d181130ba75a42c82133c50186)
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform vec4 colour : source_color = vec4(1.0);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 uv_scale = vec3(1.0);
uniform vec3 uv_from = vec3(0.0);
uniform bool by_vertex = false;
uniform bool vertex_srgb = false;
uniform float st_kind = 0.0;
instance uniform float in_front : instance_index(4) = 1.0;
void vertex() {
	Z_CLIP_SCALE = in_front;
	UV = UV * uv_scale.xy + uv_from.xy;
}
void fragment() {
	vec3 c = colour.rgb * texture(picture, UV).rgb;
	if (by_vertex) {
		vec3 v = COLOR.rgb;
		c *= vertex_srgb ? mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045))) : v;
	}
	ALBEDO = c;
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(st_kind, normalize(NORMAL));
}
