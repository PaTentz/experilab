shader_type sky;
// EXPERILAB's one sky. Every place's sky is this shader with a SkyLook's numbers in it
// (Skies, the autoload, puts them in and moves them). The drawing itself is shared with the
// windows into other worlds (sky_common.gdshaderinc). Layers whose strength is 0 cost next
// to nothing (the branches go by uniforms, so the whole screen takes the same path).
//
// Cost on purpose: no loops, no raymarching. The marbled veins, the aurora and the cloud sea
// (the texture reads) are drawn at half resolution; the full pass adds the cheap sharp bits
// (gradient, stars, moon, the far skyline). The lighting pass (AT_CUBEMAP_PASS) gets the plain
// gradient only - the world isn't lit by the sky anyway (Skies sets a fixed ambient colour).
render_mode use_half_res_pass, disable_fog;

#include "res://assets/shaders/sky_common.gdshaderinc"

void sky() {
	vec3 d = EYEDIR;
	vec3 td = turn != 0.0 ? turned(d) : d;   // (the moon keeps d: it's where the light is)
	if (AT_CUBEMAP_PASS) {   // the lighting's copy: plain and cheap
		COLOR = gradient(d);
	} else if (AT_HALF_RES_PASS) {
		COLOR = half_layers(td);
		ALPHA = 1.0;
	} else {
		COLOR = full_layers(gradient(d) + HALF_RES_COLOR.rgb, d, td, LIGHT0_DIRECTION, LIGHT0_ENABLED);
	}
}
