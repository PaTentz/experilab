shader_type spatial;
// Skinned meat with no picture of its own: torn ends, guts, lumps, what's left of an opened body. Meat, tendon, bone and torn hide by the metre, one under the
// other in one small picture (tools/painted/meat.js). Baked into the mesh: UV = round the muscle and along it (metres); colour = bone, light, tendon, torn hide.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/painted/painted.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float a_metre = 64.0;
uniform float bright : hint_range(0.0, 2.0) = 1.0;
uniform float wet : hint_range(0.0, 1.0) = 0.8;
uniform float rim : hint_range(0.0, 2.0) = 0.35;
uniform vec3 rim_colour : source_color = vec3(0.55, 0.06, 0.04);
instance uniform float shift = 0.0;           // (so no two look the same)
instance uniform float floor_y = -100000.0;   // what's lower than this in the world isn't drawn
instance uniform float lit = 0.0;             // light from inside it

void fragment() {
	if ((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y < floor_y) {
		discard;
	}
	vec2 ux = dFdx(UV) * a_metre, uy = dFdy(UV) * a_metre;
	vec2 spot = (UV + vec2(floor(shift * 7.0) / 7.0, fract(shift * 3.7))) * a_metre;
	float which = COLOR.r > 0.5 ? 2.0 : COLOR.a > 0.55 ? 3.0 : COLOR.b > 0.6 ? 1.0 : 0.0;
	vec2 on_it = sharp(spot, abs(ux) + abs(uy));
	on_it.y = clamp(mod(on_it.y, 64.0), 0.5, 63.5) + which * 64.0;
	float far = clamp(log2(max(max(length(ux), length(uy)), 1.0)), 0.0, 4.0);   // (the four lie close: no smaller picture than these)
	vec3 c = textureLod(picture, on_it / vec2(64.0, 256.0), far).rgb;
	if (!FRONT_FACING) {
		c = vec3(0.030, 0.0015, 0.002);
	}
	float open = COLOR.g, is_bone = float(which == 2.0);
	ALBEDO = c * bright * smoothstep(-0.1, 0.45, open);
	AO = clamp(open * 1.1, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = mix(mix(0.75, 0.38, wet), mix(0.85, 0.6, wet), is_bone);
	SPECULAR = 0.45;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = mix(rim_colour, vec3(0.45, 0.30, 0.2), is_bone) * edge * rim * smoothstep(0.2, 0.8, open) + c * lit;
}
