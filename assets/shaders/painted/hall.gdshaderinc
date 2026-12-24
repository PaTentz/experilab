// A hall with a picture painted for all of its wall and one for all of its floor (round_wall, flat_floor: where on it a place is). The light on
// it is the game's own, over the bumps in `relief`. Baked into the mesh (colour): red = how open it is.
#include "res://assets/shaders/painted/painted.gdshaderinc"

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // plain stone, where the picture ends
uniform float a_metre = 12.0;      // the stone's dots a metre
uniform float bright : hint_range(0.0, 2.0) = 1.0;
uniform float bumps : hint_range(0.0, 2.0) = 1.0;
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.85;
instance uniform float rides = 0.0;            // 1: it's on something that moves, so the picture is laid on it and not on the world
instance uniform vec2 dark_up = vec2(0.0);     // it goes black from this height to this one, metres over its own middle (0, 0: it doesn't)

varying vec3 at;
varying vec3 way;
varying float high;

void vertex() {
	high = VERTEX.y;
	at = rides > 0.5 ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = rides > 0.5 ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float still_seen() {
	return dark_up.y > dark_up.x ? 1.0 - smoothstep(dark_up.x, dark_up.y, high) : 1.0;
}
