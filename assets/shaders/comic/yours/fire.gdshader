shader_type spatial;
// What burns in the sword: flat tongues of it, from nearly black to nearly white.
render_mode unshaded;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform bool cells = false;
instance uniform float life = 1.0;
instance uniform float heat = 0.0;
instance uniform float dark_from = 0.0;
instance uniform float dark_count = 0.0;
instance uniform float in_front : instance_index(4) = 1.0;
varying vec3 at;
varying float across;
void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	across = NORMAL.x;
	if (!cells) { VERTEX += NORMAL * vec3(0.0008, 0.0018, 0.0); }   // (a ribbon as wide as the gap it burns in: thinner than a pixel it came out as dots)
}
void fragment() {
	float own = cells ? floor(COLOR.b * 12.0) : 0.0;
	float on = cells ? (mod(own - dark_from + 12.0, 12.0) < dark_count - 0.001 ? 0.0 : 1.0) : life;
	float z = at.z + across * 0.035;
	float f = textureLod(stone, vec2(0.37, z * 1.1 + TIME * 0.25), 4.0).r * 0.6 + textureLod(stone, vec2(0.3, z * 2.6 + TIME * 0.6), 4.0).g * 0.4;
	f = cells ? 0.72 + heat * 0.2 : (f - 0.5) * 2.4 + 0.56 - abs(across) * 0.26 + heat * 0.35;
	vec3 c = f < 0.36 ? vec3(0.045, 0.002, 0.002) : f < 0.62 ? vec3(0.30, 0.030, 0.006) : f < 0.84 ? vec3(0.62, 0.15, 0.02) : vec3(1.0, 0.72, 0.36);
	ALBEDO = on < 0.05 ? vec3(0.012, 0.009, 0.011) : c;
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_YOU, normalize(NORMAL));
}
