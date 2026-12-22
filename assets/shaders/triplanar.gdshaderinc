// A picture laid on from three sides, so it needs no unwrapping: `p` where on it (its own place, not the screen's),
// `w` how much each side counts (x, y, z: add up to 1).
vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}
