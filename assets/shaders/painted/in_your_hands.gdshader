shader_type spatial;
// Your arms and what they hold, in pictures painted for them: each part is seen from its six sides, and each side has its own part of the sheet
// (tools/painted/hands.js, materials.js). Baked into the mesh (colour): red = how worn, green = light that reaches it, blue = where the light of
// what burns inside falls.
render_mode specular_schlick_ggx;
#include "res://assets/shaders/painted/painted.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D blood_map : hint_default_black, filter_nearest, repeat_disable;   // when each dot gets bloody (red), how thick it is there (green)
uniform float bloody : hint_range(0.0, 1.0) = 0.0;   // how bloody it is now (BloodyHands)
uniform vec4 view_at[6];         // the six sides on the sheet: where this part's middle is...
uniform vec4 view_box[6];        // ...and where that side begins and ends
uniform float a_metre = 320.0;   // dots a metre
uniform float bright : hint_range(0.0, 2.0) = 0.6;
uniform float metal : hint_range(0.0, 1.0) = 0.3;
uniform float rough : hint_range(0.0, 1.0) = 0.5;
uniform float worn_edges : hint_range(0.0, 8.0) = 0.0;   // how much lighter its worn edges are, by its shape (the hand cannon's bevels: painted, they were a saw)
uniform vec4 inner : source_color = vec4(1.0, 0.10, 0.03, 1.0);   // the light of what burns in it
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);   // (one mesh's own colour for it now; alpha 0 = Inner)
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: drawn in front of the world (WeaponModel.draw_in_front)

varying vec3 at;
varying vec3 way;

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	way = NORMAL;
}

void fragment() {
	vec3 ax = dFdx(at), ay = dFdy(at), faces = abs(way) * vec3(1.0, 1.03, 1.015);   // (the same numbers are in hands.js)
	int side;
	vec2 p, px, py;
	if (faces.x >= faces.y && faces.x >= faces.z) { side = way.x >= 0.0 ? 0 : 1; p = at.zy; px = ax.zy; py = ay.zy; }
	else if (faces.y >= faces.z) { side = way.y >= 0.0 ? 2 : 3; p = at.xz; px = ax.xz; py = ay.xz; }
	else { side = way.z >= 0.0 ? 4 : 5; p = at.xy; px = ax.xy; py = ay.xy; }
	vec2 size = vec2(textureSize(picture, 0)), k = vec2(a_metre, -a_metre);
	vec2 spot = clamp(view_at[side].xy + p * k, view_box[side].xy + 0.5, view_box[side].zw - 0.5);
	vec2 uv = sharp(spot, (abs(px) + abs(py)) * a_metre) / size;
	vec3 c = textureGrad(picture, uv, px * k / size, py * k / size).rgb;
	vec3 plain = c;   // (the fire's light falls on this: on the bright edges it would come out pink)
	c *= 1.0 + worn_edges * smoothstep(0.55, 0.85, COLOR.r);
	float light = dot(c, vec3(0.3, 0.6, 0.1));
	vec2 mark = texelFetch(blood_map, ivec2(spot), 0).rg;
	float blood = mark.r > 0.0 && mark.r <= bloody ? mark.g : 0.0;
	if (blood > 0.0) {
		c = blood > 0.6 ? vec3(0.030, 0.0030, 0.0038) : c * 0.10 + vec3(0.052, 0.0030, 0.0040);
		plain = c;
		light = 0.0;
	}
	c *= mix(0.25, 1.0, pow(max(COLOR.g, 0.0), 0.6));   // (deep places are nearly black)
	ALBEDO = c * bright;
	METALLIC = blood > 0.0 ? 0.0 : metal;
	ROUGHNESS = mix(rough + 0.12, rough - 0.12, smoothstep(0.0, 0.5, light));
	SPECULAR = (blood > 0.0 ? 0.15 : 0.5) * smoothstep(0.0, 0.5, COLOR.g);
	AO = mix(0.35, 1.0, COLOR.g);
	EMISSION = mix(inner.rgb, inner_now.rgb, inner_now.a) * (plain * 2.0 + 0.03) * COLOR.b * inner_light;
}
