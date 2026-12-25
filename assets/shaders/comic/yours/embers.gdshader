shader_type spatial;
// What burns in the guns: glass tubes with a thread of embers in them, a hot bar behind the coils. Orange, never the red that says dodge.
render_mode unshaded;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform bool cells = false;
instance uniform float life = 1.0;
instance uniform float heat = 0.0;
instance uniform float dark_from = 0.0;
instance uniform float dark_count = 0.0;
instance uniform float in_front : instance_index(4) = 1.0;
varying vec3 at;
varying vec3 out_way;
varying vec3 eye_way;
void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	out_way = NORMAL;
	eye_way = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
}
void fragment() {
	float own = cells ? floor(COLOR.b * 12.0) : 0.0;
	float on = cells ? (mod(own - dark_from + 12.0, 12.0) < dark_count - 0.001 ? 0.0 : 1.0) : clamp(life, 0.0, 1.0);
	float face = abs(normalize(out_way).z) > 0.7 ? 0.9 : max(dot(normalize(out_way.xy), normalize(eye_way.xy)), 0.0);   // (round the tube: you look along them from behind)
	float lick = 0.5 + 0.30 * sin(at.z * 95.0 - TIME * 9.0 + own * 2.1) + 0.20 * sin(at.z * 210.0 + TIME * 13.0 + own);   // (tongues that run along it)
	float f = cells ? face + (lick - 0.5) * 0.10 + heat * 0.10 : 0.80 + (lick - 0.5) * 0.30 + heat * 0.25;
	vec3 c = f < 0.55 ? vec3(0.0066, 0.0012, 0.0010) : f < 0.78 ? vec3(0.030, 0.0066, 0.0010) : f < 0.94 ? vec3(0.30, 0.105, 0.010) : vec3(1.0, 0.80, 0.42);   // (the screen's pass shows how bright they are in four steps: these are one each)
	vec3 out_ = face > 0.90 ? vec3(0.0075, 0.0070, 0.0088) : vec3(0.0);   // (burnt out: dark glass)
	ALBEDO = mix(out_, c, step(0.10, on));
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_YOU, normalize(NORMAL));
}
