// Written by tools/comic/writer from res://assets/shaders/water.gdshader: don't change it here. (made from: 3fcae1c31358d0458fc97ebda9937469)
shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
varying vec3 at;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), f.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = at.xz * vec2(0.55, 0.80);
	float w = n2(p + TIME * vec2(0.10, 0.06)) * 0.7 + n2(p * 2.1 - TIME * 0.12) * 0.3, k = clamp(fwidth(w), 0.002, 0.2);
	float deep = smoothstep(0.52 - k, 0.52 + k, w), far = smoothstep(0.03, 0.12, k);
	float line = (1.0 - smoothstep(0.012, 0.012 + k, abs(w - 0.62))) * step(0.42, n2(p * 1.3 + 40.0)) * (1.0 - far);
	vec3 c = mix(vec3(0.010, 0.075, 0.130), vec3(0.018, 0.125, 0.190), deep);
	c = mix(c, vec3(0.045, 0.200, 0.265), line);
	ALBEDO = c;
	SPECULAR = 0.0;
	ROUGHNESS = sqrt(dot(c, vec3(0.3, 0.6, 0.1))) * 0.48;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_PLACE, st_true);
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
