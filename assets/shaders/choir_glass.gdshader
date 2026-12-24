shader_type spatial;
// Milky glass, blown by hand: thick and white at its edges, thin enough in places to see what's in it. It
// lights up from inside while the note grows (lit). See choir_common.gdshaderinc.
render_mode blend_mix, cull_disabled, depth_draw_opaque, specular_schlick_ggx;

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

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float face = clamp(dot(n, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - face, 2.2);
	vec3 q = at * vec3(2.2, 1.1, 2.2);
	float cloud = noise3(q + noise3(q * 1.7 + 4.0) * 1.6);
	float strands = noise3(vec3(at.x * 9.0, at.y * 1.3, at.z * 9.0) + cloud * 2.0);
	float white = smoothstep(0.30, 0.80, cloud * 0.65 + strands * 0.35);
	float lip = 1.0 - smoothstep(0.06, 0.40, at.y);
	white = clamp(white + lip * 0.55 + smoothstep(2.3, 2.9, at.y) * 0.5, 0.0, 1.0);
	float crack = smoothstep(0.018, 0.0, abs(noise3(at * 1.5 + 11.0) - 0.5)) * smoothstep(0.45, 0.7, noise3(at * 0.9 + 3.0));
	float bubble = smoothstep(0.83, 0.90, noise3(at * 17.0));
	ALBEDO = mix(deep.rgb, milk.rgb, white) * (1.0 - crack * 0.6);
	ROUGHNESS = mix(0.07, 0.24, white);
	SPECULAR = 0.7;
	RIM = 0.0;
	// (a room made up to mirror: a few bright bands, so it reads as glass anywhere)
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
	float bands = smoothstep(0.55, 0.75, noise3(vec3(r.x * 2.2, r.y * 4.0, r.z * 2.2) + 7.0)) * (0.35 + 0.65 * rim);
	vec3 glow = milk.rgb * bands * 0.16 * shine + milk.rgb * rim * 0.10;
	float near = exp(-pow(abs(at.y - 1.15) * 0.75, 2.0));
	float veil = 0.35 + 0.65 * white;
	glow += note.rgb * lit * lit * note_power * veil * (0.15 + 1.1 * near * near) * (1.0 - crack * 0.85);
	EMISSION = glow;
	float a = mix(thin, 0.93, clamp(white * 0.75 + rim * 0.8, 0.0, 1.0));
	a = max(a, max(crack * 0.95, bubble * 0.8));
	ALPHA *= FRONT_FACING ? a : a * 0.55;   // (it starts at 1, less when it's between you and the camera behind you: ThirdPersonSeeThrough)
}
