shader_type spatial;
// Skinned meat, painted (body.gdshaderinc, tools/painted/meat.js). Baked into the mesh (colour): red = bone, green = light that reaches it, alpha = torn hide.
// It does what flesh.gdshader does in the old look: comes out of a floor, glows from inside.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/painted/body.gdshaderinc"

uniform float wet : hint_range(0.0, 1.0) = 0.8;
uniform float rim : hint_range(0.0, 2.0) = 0.35;     // light round its edge, so it stands out in the dark
uniform vec3 rim_colour : source_color = vec3(0.55, 0.06, 0.04);   // ...its colour (where it's bone: pale)
instance uniform float floor_y = -100000.0;          // what's lower than this in the world isn't drawn (it comes out of the floor)
instance uniform float lit = 0.0;                    // light from inside it (a heart)

void fragment() {
	if ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y < floor_y) {
		discard;
	}
	vec2 uv, ux, uy;
	on_sheet(dFdx(at), dFdy(at), uv, ux, uy);
	vec3 c = textureGrad(picture, uv, ux, uy).rgb;
	if (!FRONT_FACING) {
		c = vec3(0.030, 0.0015, 0.002);
	}
	float w = textureGrad(wounds, uv, ux, uy).r;
	c = wounded(c, w);
	float dull = 1.0 - 0.75 * clamp(w * 4.0, 0.0, 1.0);
	float is_bone = smoothstep(0.35, 0.65, COLOR.r), open = COLOR.g;
	ALBEDO = c * bright * calm * smoothstep(-0.1, 0.45, open);
	AO = clamp(open * 1.1, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = mix(mix(0.75, 0.38, wet), mix(0.85, 0.6, wet), is_bone);
	SPECULAR = mix(0.5, 0.35, is_bone) * calm * dull;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = mix(rim_colour, vec3(0.45, 0.30, 0.2), is_bone) * edge * rim * calm * dull * smoothstep(0.2, 0.8, open);
	EMISSION += mix(c, vec3(1.0, 0.25, 0.08), 0.35) * lit * (0.25 + 4.0 * dot(c, vec3(0.3, 0.6, 0.1)));
	if (red > 0.0) {
		burn_red(c, red, red_colour, ALBEDO, SPECULAR, METALLIC, EMISSION);
	}
}
