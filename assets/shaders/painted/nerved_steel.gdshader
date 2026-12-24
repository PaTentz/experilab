shader_type spatial;
// A blade with nerves in it that light up, painted (body.gdshaderinc). Baked into the mesh (colour): green = light that reaches it.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/painted/body.gdshaderinc"

uniform sampler2D nerves : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;   // where the light in it shows
uniform vec4 inner : source_color = vec4(1.0, 0.035, 0.02, 1.0);
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);   // (one mesh's own colour for it now; alpha 0 = Inner)

void fragment() {
	vec2 uv, ux, uy;
	on_sheet(dFdx(at), dFdy(at), uv, ux, uy);
	vec3 c = wounded(textureGrad(picture, uv, ux, uy).rgb, textureGrad(wounds, uv, ux, uy).r);
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	ALBEDO = c * bright * calm;
	METALLIC = 0.2;
	ROUGHNESS = mix(0.6, 0.38, light) + 0.3 * (1.0 - calm);
	SPECULAR = 0.5 * calm;
	AO = mix(0.35, 1.0, COLOR.g);
	EMISSION = c * 0.035 * calm + mix(inner.rgb, inner_now.rgb, inner_now.a) * textureGrad(nerves, uv, ux, uy).r * inner_light * 1.2;
	if (red > 0.0) {
		burn_red(c, red, red_colour, ALBEDO, SPECULAR, METALLIC, EMISSION);
	}
}
