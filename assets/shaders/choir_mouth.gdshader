shader_type spatial;
// The Choir's gums, its human teeth and the black threads in it (tools/bodies/choir.js: colour r = 0 gum,
// 1 tooth, 0.5 thread; g = how deep in the gum; b = its own number).
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/shaders/choir_common.gdshaderinc"

uniform vec4 gum : source_color = vec4(0.36, 0.25, 0.29, 1.0);
uniform vec4 gum_dark : source_color = vec4(0.10, 0.05, 0.075, 1.0);
uniform vec4 tooth : source_color = vec4(0.80, 0.73, 0.56, 1.0);
uniform vec4 tooth_old : source_color = vec4(0.40, 0.27, 0.12, 1.0);
uniform vec4 thread : source_color = vec4(0.012, 0.012, 0.016, 1.0);
uniform vec4 note : source_color = vec4(0.55, 1.0, 0.80, 1.0);

varying vec3 at;

void vertex() {
	at = VERTEX;
	VERTEX = swim(VERTEX);
}

void fragment() {
	float fine = noise3(at * 34.0);
	float big = noise3(at * 7.0);
	if (COLOR.r > 0.75) {
		float root = smoothstep(0.50, 1.0, COLOR.g);
		float stain = clamp(root * 0.9 + smoothstep(0.55, 0.9, noise3(vec3(at.x * 22.0, at.y * 4.0, at.z * 22.0))) * 0.5 + (COLOR.b - 0.5) * 0.35, 0.0, 1.0);
		ALBEDO = mix(tooth.rgb, tooth_old.rgb, stain) * (0.85 + fine * 0.2);
		ROUGHNESS = 0.20 + fine * 0.12;
		SPECULAR = 0.6;
		EMISSION = note.rgb * tooth.rgb * lit * lit * 0.55 * (0.4 + 0.6 * COLOR.g);   // (the light comes down through them)
	} else if (COLOR.r > 0.25) {
		ALBEDO = thread.rgb;
		ROUGHNESS = 0.16;
		SPECULAR = 0.6;
	} else {
		float vein = smoothstep(0.06, 0.0, abs(noise3(at * 11.0 + 5.0) - 0.5));
		ALBEDO = mix(gum.rgb, gum_dark.rgb, clamp(big * 0.6 + vein * 0.5, 0.0, 1.0)) * (0.8 + fine * 0.35);
		ROUGHNESS = 0.14 + fine * 0.14;   // (wet)
		SPECULAR = 0.6;
		EMISSION = note.rgb * gum.rgb * lit * lit * 0.5;
	}
}
