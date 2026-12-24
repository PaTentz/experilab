shader_type spatial;
render_mode specular_schlick_ggx;
#include "res://assets/shaders/pixels.gdshaderinc"
// The fire in the hand cannon: strands that writhe from the inside (`life`: how much of it is left, `heat`: a shot
// just left), and the twelve cells in its drum (`cells` on): each lit or dark by itself.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 hot : source_color = vec4(1.0, 0.62, 0.36, 1.0);
uniform vec4 deep : source_color = vec4(0.85, 0.035, 0.02, 1.0);
uniform vec4 dead : source_color = vec4(0.030, 0.022, 0.026, 1.0);
uniform float glow : hint_range(0.0, 20.0) = 4.0;
uniform float speed : hint_range(0.0, 5.0) = 0.7;
uniform bool cells = false;
instance uniform float life = 1.0;
instance uniform float heat = 0.0;
instance uniform float dark_from = 0.0;    // (cells) the first dark one
instance uniform float dark_count = 0.0;   // (cells) how many are dark from there on

varying vec3 at;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	if (!cells) {
		VERTEX += NORMAL * (sin(at.z * 70.0 + TIME * 5.0 * speed) * 0.0016 + heat * 0.005);
	}
}

void fragment() {
	float on = life;
	float own = 0.0;
	if (cells) {
		own = floor(COLOR.b * 12.0);
		on = mod(own - dark_from + 12.0, 12.0) < dark_count - 0.001 ? 0.0 : 1.0;
	}
	float many = pixels_here(dFdx(at), dFdy(at), 90.0);
	vec3 there = pixel_look ? pixel_middle(at, many) : at;
	vec2 at_flow = vec2(atan(there.x, there.y - (cells ? 0.0 : 0.114)) * 0.35 + own * 0.37, there.z * 3.2 + TIME * 0.22 * speed);
	vec2 at_fine = vec2(there.z * 7.0 - TIME * 0.31 * speed + own * 0.21, there.x * 5.0 + there.y * 4.0);
	float blur = 3.0 + log2(90.0 / many);
	float flow = pixel_look ? textureLod(stone, at_flow, blur).r : texture(stone, at_flow).r;
	float fine = pixel_look ? textureLod(stone, at_fine, blur).g : texture(stone, at_fine).g;
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float burn = smoothstep(0.25, 0.85, flow * 0.65 + fine * 0.45) * 0.75 + 0.25;
	float beat = 0.86 + 0.14 * sin(TIME * 3.1 + own * 1.7);
	vec3 c = mix(deep.rgb, hot.rgb, smoothstep(0.30, 0.95, burn * pow(face, 3.0) + heat * 0.5));
	ALBEDO = dead.rgb;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	if (cells) {   // (a thread in the middle of the glass, dark towards its edge)
		c = mix(deep.rgb * 0.5, hot.rgb * 1.5, smoothstep(0.62, 1.0, face) * (0.55 + 0.45 * burn));
	}
	if (pixel_look) {
		float shade = pixel_shade(at, many, 0.45);
		c = fewer_shades(c, 7.0) * shade;
		ALBEDO *= shade;
	}
	EMISSION = c * glow * (0.05 + burn * (0.25 * face + pow(face, 4.0) * 1.6)) * beat * on * (1.0 + heat * 1.6);
}
