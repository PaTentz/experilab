// How everything on Keres is painted (body, hair, cloth): flat paint, and flat light that ends in a brushed edge. Her shaders set st_strokes in fragment(), and end as
// kind.gdshaderinc says: with whose she is (you), for the black line round her.
#include "res://assets/shaders/comic/kind.gdshaderinc"
varying float st_strokes;   // how the edge of the light breaks up here, 0..1 (more: light has to fall on it more squarely)

// What everything drawn by hand says to the comic's last pass (assets/shaders/comic/comic.gdshaderinc has the same): roughness 0.54 = ink, up to 0.76 = the lightest paint.
void paint(vec3 c, float left, out vec3 albedo, out float rough) {
	albedo = c * max(left * left, 0.0001);
	rough = 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0) * left;
}

// 1 where `d` (metres, or any length) is more than `at`, 0 where it's less, with an edge as sharp as the screen can show.
float past(float d, float at) {
	float k = clamp(fwidth(d) * 0.7, 0.00001, 1000.0);
	return smoothstep(at - k, at + k, d);
}

void light() {
	float facing = dot(st_true, LIGHT), edge = 0.07 + 0.07 * st_strokes;
	float falls = LIGHT_IS_DIRECTIONAL ? smoothstep(0.42, 0.58, ATTENUATION) : ATTENUATION;   // (the shadows on her end as sharply as drawn ones)
	vec3 more = LIGHT_COLOR * falls * smoothstep(edge - 0.025, edge + 0.025, facing) * 1.1 / PI;   // (the same wherever it falls: fading over a flat plate, it left a grey smear at the comic's brightest step)
	DIFFUSE_LIGHT = LIGHT_IS_DIRECTIONAL ? DIFFUSE_LIGHT + more : max(DIFFUSE_LIGHT, min(DIFFUSE_LIGHT + more, vec3(1.15)));   // (a lamp or her own shot close by lights her fully, never more: her pale shell would burn out)
}
