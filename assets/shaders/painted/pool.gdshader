shader_type spatial;
// A pool of blood on a floor, painted: a flat round shape (a cylinder's top) gets a ragged rim, half dried in darker steps. It still mirrors the light.
#include "res://assets/shaders/painted/hall.gdshaderinc"

uniform vec3 fresh : source_color = vec3(0.23, 0.012, 0.014);
uniform vec3 dried : source_color = vec3(0.085, 0.008, 0.010);

float dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float blot(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 p = at.xz, pixel = floor(p * a_metre + 0.013), here = (pixel + 0.5) / a_metre;
	mat2 on_it = mat2(dFdx(p), dFdy(p)), on_uv = mat2(dFdx(UV), dFdy(UV));
	float k = sqrt(abs(determinant(on_uv)) / max(abs(determinant(on_it)), 0.000000000001));   // (how much UV a metre is)
	float r = length(UV + (here - p) * k - vec2(0.25, 0.75)) * 4.0;     // (0 in its middle, 1 at its rim)
	r += (blot(here * 1.7) - 0.5) * 0.34 + (blot(here * 4.5 + 7.0) - 0.5) * 0.16 + 0.10;
	if (way.y < 0.5 || r > 1.0) {
		discard;
	}
	float old = smoothstep(0.62, 0.96, r + (dice(pixel) - 0.5) * 0.10) * 3.0 + (blot(here * 2.6 + 3.0) > 0.62 ? 1.0 : 0.0);
	float step_ = min(floor(old), 3.0) / 3.0;
	ALBEDO = mix(fresh, dried, step_) * bright * still_seen();
	ROUGHNESS = mix(0.10, 0.45, step_);
	SPECULAR = 0.6;
}
