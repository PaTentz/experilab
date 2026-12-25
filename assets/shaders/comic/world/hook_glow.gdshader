// Written by tools/comic/writer from res://assets/shaders/hook_glow.gdshader: don't change it here. (made from: 5bdfa1f97855606d2695e77670367bea)
shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// What's lit on the hook's launcher (hook_gear.gd). `power`: how bright now. Where vertex red is 1 (the rings on its rails) the light
// runs along them: vertex blue says how far along each ring sits (0 = at the reel, 1 = at the mouth), `run` where the light is.

uniform vec4 hot : source_color = vec4(1.0, 0.56, 0.2, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.3, 0.04, 1.0);
uniform vec4 off : source_color = vec4(0.09, 0.045, 0.03, 1.0);
uniform float glow : hint_range(0.0, 10.0) = 1.35;
instance uniform float power = 0.4;
instance uniform float run = 0.0;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
}

void fragment() {
	float d = abs(fract(COLOR.b - run + 0.5) - 0.5);
	float lit = power * mix(1.0, 0.25 + 1.5 * smoothstep(0.34, 0.0, d), step(0.5, COLOR.r));
	float face = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (pixel_look) {
		face = floor(face * 3.0 + 0.5) / 3.0;
		lit = floor(lit * 5.0 + 0.5) / 5.0;
	}
	ALBEDO = mix(off.rgb, mix(warm.rgb, hot.rgb, clamp(lit - 0.45, 0.0, 1.0) * (0.4 + 0.6 * face)) * glow * max(lit, 0.2), clamp(lit * 2.0, 0.0, 1.0));
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_YOU, normalize(NORMAL));
}
