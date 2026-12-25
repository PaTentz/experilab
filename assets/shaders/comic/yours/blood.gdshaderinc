// The blood of who you hurt on you, your hands and your sword (scripts/comic/comic_wounds.gd says how much). Splashes that grow the more there is, each in its own shape,
// long ones along the blade and down your coat; under the ink, as if it had been painted before the lines were drawn.
#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform float st_bloody = 0.0;            // how much, 0..1
uniform vec3 st_whose = vec3(0.0245, 0.0014, 0.0023);   // the colour of it: of whoever it came out of, mixed
uniform vec3 st_spread = vec3(10.0);      // splashes in a metre, each way
varying vec3 st_on;                       // where on the piece

vec3 st_bh(vec3 p) { return fract(sin(vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)))) * 43758.5453); }
vec3 st_bn(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(st_bh(i), st_bh(i + vec3(1, 0, 0)), f.x), mix(st_bh(i + vec3(0, 1, 0)), st_bh(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(st_bh(i + vec3(0, 0, 1)), st_bh(i + vec3(1, 0, 1)), f.x), mix(st_bh(i + vec3(0, 1, 1)), st_bh(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void st_bloodied(inout vec3 c) {
	if (st_bloody < 0.004) { return; }
	vec3 q = st_on * st_spread;
	q += (st_bn(q * 1.7) - 0.5) * 1.1 + (st_bn(q * 5.0 + 9.0) - 0.5) * 0.30;   // (never round)
	vec3 first = floor(q - 0.5);
	float in_ = -1.0;
	for (int i = 0; i < 8; i++) {
		vec3 cell = first + vec3(ivec3(i & 1, (i >> 1) & 1, (i >> 2) & 1)), own = st_bh(cell + 0.5);
		float grown = clamp((st_bloody * 1.25 - own.x) * 3.0, 0.0, 1.0);
		if (grown <= 0.0) { continue; }
		vec3 d = q - cell - 0.5 - (st_bh(cell + 17.0) - 0.5) * 0.5;
		in_ = max(in_, (0.34 + 0.26 * own.y) * sqrt(grown) - length(d));
	}
	float k = clamp(fwidth(in_), 0.002, 0.3);
	vec3 blood = st_paint(st_whose);
	c = mix(c, mix(blood * 0.3, blood, smoothstep(0.07 - k, 0.07 + k, in_)), smoothstep(-k, k, in_));
}
