shader_type spatial;
// Hide or raw meat, painted (body.gdshaderinc). Baked into the mesh (colour): green = light that reaches it, alpha over 0.9 = its black stitches.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/painted/body.gdshaderinc"

uniform float rim : hint_range(0.0, 2.0) = 0.0;      // a pale light round its edge, so it stands out in the dark
uniform vec3 rim_colour : source_color = vec3(0.585, 0.533, 0.65);

void fragment() {
	vec2 uv, ux, uy;
	on_sheet(dFdx(at), dFdy(at), uv, ux, uy);
	vec3 c = textureGrad(picture, uv, ux, uy).rgb;
	float dull = 1.0;   // (blood takes its shine and its pale edge away)
	if (COLOR.a > 0.9) {
		c = normalize(way).y > 0.45 ? vec3(0.012, 0.012, 0.017) : vec3(0.0025, 0.0025, 0.004);
	} else {
		float w = textureGrad(wounds, uv, ux, uy).r;
		c = wounded(c, w);
		dull = 1.0 - 0.75 * clamp(w * 4.0, 0.0, 1.0);
	}
	ALBEDO = c * bright * calm;
	ROUGHNESS = 0.72;
	SPECULAR = 0.35 * calm * dull;
	AO = clamp(COLOR.g * 1.1, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.4;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = rim_colour * edge * rim * calm * dull * smoothstep(0.2, 0.8, COLOR.g);
	if (red > 0.0) {
		burn_red(c, red, red_colour, ALBEDO, SPECULAR, METALLIC, EMISSION);
	}
}
