// The discs a drawn pool is made of (Spread: one for each square of floor it got to).
varying vec3 pool_at;          // where this spot is
varying flat vec4 pool_disc;   // the middle of its disc, and how wide that is

float pool_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float pool_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(pool_h(i), pool_h(i + vec2(1.0, 0.0)), f.x), mix(pool_h(i + vec2(0.0, 1.0)), pool_h(i + vec2(1.0, 1.0)), f.x), f.y); }

// where its disc is and how wide: no two the same, and none quite in the middle of its square, or the edge of them all would be a row of scallops
vec4 pool_middle(mat4 model) {
	vec2 mid = model[3].xz;
	float wide = length(model[0].xyz) * 0.5;
	return vec4(mid.x + (pool_h(mid) - 0.5) * 0.34 * wide, model[3].y, mid.y + (pool_h(mid + 5.0) - 0.5) * 0.34 * wide, wide * (0.92 + 0.42 * pool_h(mid + 11.0)));
}

// a corner of a disc, far enough out to have room for its edge, and `more` metres round that
vec3 pool_corner(vec3 v, mat4 model, vec4 disc, float more) {
	float wide = length(model[0].xyz) * 0.5;
	v.xz *= 2.0 + more / max(wide, 0.05) * step(0.05, wide);
	return v;
}

// how far outside the disc this spot is, with its edge moved out by `more` metres (below 0: inside)
float pool_out(vec3 at, vec4 disc, float more) {
	float bends = (pool_noise(at.xz * 1.7) - 0.5) * 0.30 + (pool_noise(at.xz * 4.1 + 3.0) - 0.5) * 0.07;
	return distance(at.xz, disc.xz) - disc.w * (1.0 + bends) - more;
}
