// How everything on Keres is painted (body, hair, cloth): flat paint, and flat light that ends in a brushed edge. Her shaders set st_strokes in fragment(), and end as
// kind.gdshaderinc says: with whose she is (you), for the black line round her.
#include "res://assets/shaders/comic/kind.gdshaderinc"
// Seen through (the camera is too near her, or your own arms at a Weapon Opacity under 1) she's drawn after the comic's last pass, which then makes nothing of her: bare, her paint is
// nearly black. So she does it here herself: the same flat steps of light.
instance uniform float fading : instance_index(5) = 0.0;   // how see-through she is, 0..1; below 0: the same with the comic look off, when no last pass ever comes: then her paint stays what it is
const vec3 IN_SHADE = vec3(0.21, 0.225, 0.34);   // what the last pass leaves of a paint no light falls on...
const vec3 STEPS = vec3(0.26, 0.60, 0.72);       // ...what little light, enough and a lot of it add to that...
const vec3 ITS_HUE = vec3(0.84, 0.97, 1.12);     // ...and the colour of the light that always falls on her (ThirdPersonLight), as strong as the last pass makes it
varying float st_strokes;   // how the edge of the light breaks up here, 0..1 (more: light has to fall on it more squarely)

// What everything drawn by hand says to the comic's last pass (assets/shaders/comic/comic.gdshaderinc has the same): roughness 0.54 = ink, up to 0.76 = the lightest paint.
void paint(vec3 c, float left, out vec3 albedo, out float rough) {
	albedo = c * max(left * left, 0.0001);
	rough = 0.54 + 0.22 * clamp(sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), 0.10, 1.0) * left;
}

// What its paint `c` shows by itself. shines: how much of it, where the last pass still comes.
vec3 by_itself(vec3 c, float left, vec3 shines) {
	return fading > 0.0 ? c * left * left * max(IN_SHADE, step(0.3, shines) * STEPS.y) : c * left * shines;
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
	if (fading > 0.0) {
		float much = max(more.r, max(more.g, more.b));
		DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, more / max(much, 0.001) * ITS_HUE * (STEPS.x * smoothstep(0.25, 0.35, much) + (STEPS.y - STEPS.x) * smoothstep(0.7, 0.8, much) + (STEPS.z - STEPS.y) * smoothstep(1.4, 1.6, much)));
	} else {
		DIFFUSE_LIGHT = LIGHT_IS_DIRECTIONAL ? DIFFUSE_LIGHT + more : max(DIFFUSE_LIGHT, min(DIFFUSE_LIGHT + more, vec3(1.15)));   // (a lamp or her own shot close by lights her fully, never more: her pale shell would burn out)
	}
}
