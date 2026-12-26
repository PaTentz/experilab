// Written by tools/comic/writer from res://assets/shaders/choir_glass.gdshader: don't change it here. (made from: 9f34235cb81dc7c37dbf6a2b833c9233)
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque, ambient_light_disabled, fog_disabled;
// Milky glass, blown by hand: thick and white at its edges, thin enough in places to see what's in it. It
// lights up from inside while the note grows (lit). See choir_common.gdshaderinc.

#include "res://assets/shaders/choir_common.gdshaderinc"

uniform vec4 milk : source_color = vec4(0.70, 0.78, 0.76, 1.0);
uniform vec4 deep : source_color = vec4(0.16, 0.25, 0.27, 1.0);      // the glass itself, where it's thick
uniform vec4 note : source_color = vec4(0.55, 1.0, 0.80, 1.0);       // the light in it
uniform float note_power : hint_range(0.0, 20.0) = 2.6;
uniform float thin : hint_range(0.0, 1.0) = 0.42;                    // how solid it is where it's thinnest
uniform float shine : hint_range(0.0, 3.0) = 0.9;                    // what it mirrors (the game has no mirrors: made up here)

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX = swim(VERTEX);
}


uniform float line = 1.0;   // how thick the black line round it is
instance uniform float burn : instance_index(10) = 0.0;
instance uniform vec4 over : source_color, instance_index(11) = vec4(0.0);
float st_past(float x, float a) { float k = clamp(fwidth(x), 0.003, 0.4); return smoothstep(a - k, a + k, x); }
void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float face = clamp(dot(n, VIEW), 0.0, 1.0), cloud = noise3(at * vec3(2.2, 1.1, 2.2) + noise3(at * vec3(3.7, 1.9, 3.7) + 4.0) * 1.6), lip = 1.0 - st_past(at.y, 0.20);
	float crack = (1.0 - st_past(abs(noise3(at * 1.5 + 11.0) - 0.5), 0.012)) * step(0.45, noise3(at * 0.9 + 3.0));
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float shine_ = st_past(noise3(vec3(r.x * 2.2, r.y * 4.0, r.z * 2.2) + 7.0) + (1.0 - face) * 0.12, 0.70);
	float ink = max(FRONT_FACING ? (1.0 - st_past(face, 0.17 * sqrt(line))) * min(line * 4.0, 1.0) : 1.0 - st_past(face, 0.17), crack), pale = max(st_past(cloud, 0.60), 1.0 - st_past(face, 0.42));
	float up_ = floor(clamp(lit * lit * (0.35 + 1.1 * exp(-pow(abs(at.y - 1.15) * 0.75, 2.0))), 0.0, 1.0) * 4.0 + 0.5) * 0.25;   // (the note growing in it, in steps)
	vec3 c = mix(vec3(0.055, 0.13, 0.15), vec3(0.23, 0.36, 0.36), pale);
	c = mix(c, note.rgb * mix(0.55, 1.0, pale), up_);
	c = mix(c, vec3(0.86, 0.98, 0.93), max(shine_ * 0.9, lip * 0.5));
	c = mix(c, over.rgb * mix(1.0, mix(0.62, 1.0, max(pale, shine_)), burn), over.a);   // (red all over: only dodge)
	ALBEDO = vec3(0.0);
	EMISSION = mix(c, vec3(0.0016, 0.0012, 0.0022), ink);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float a = max(max(mix(0.42, 0.66, pale), shine_ * 0.92), max(ink, max(up_ * 0.8, max(burn * 0.94, over.a * 0.8))));
	ALPHA *= FRONT_FACING ? a : a * 0.45;   // (it starts at 1, less when it's between you and the camera behind you: ThirdPersonSeeThrough)
}
