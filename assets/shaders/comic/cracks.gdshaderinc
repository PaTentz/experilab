// Cracks that open in something made of stone (drawn_body.gdshader, Stone): above 0 inside one, metres in from its edge. They run between lumps about `size` metres wide, the way stone breaks,
// more and more of them, and each one wider, as `much` goes from 0 to 1. `at`: where on it.
float comic_cracks(vec3 at, float size, float much) {
	vec3 p = at / size + (vec3(comic_noise(at.yz * 9.0), comic_noise(at.zx * 9.0 + 3.0), comic_noise(at.xy * 9.0 + 7.0)) - 0.5) * 0.16;
	vec3 from = floor(p) - step(fract(p), vec3(0.5)), mid[8], here = vec3(0.0);
	float least = 100.0;
	for (int i = 0; i < 8; i++) {
		vec3 c = from + vec3(ivec3(i & 1, (i >> 1) & 1, (i >> 2) & 1));
		mid[i] = c + 0.18 + 0.64 * comic_h3(c + 5.0) - p;
		float d = dot(mid[i], mid[i]);
		if (d < least) { least = d; here = mid[i]; }
	}
	float best = -1.0, thick = 0.45 + 1.1 * comic_noise(at.xy * 5.0 + at.z * 4.0);
	for (int i = 0; i < 8; i++) {
		vec3 way = mid[i] - here;
		if (dot(way, way) < 0.0001) { continue; }
		vec3 both = (mid[i] + here) * 0.5;
		float opens = comic_h3(floor((both + p) * 64.0 + 0.5)).x * 0.95 + 0.03;   // (the same from both its sides)
		if (opens < much) { best = max(best, (min(much - opens, 0.4) * 0.11 + 0.012) * thick - dot(both, normalize(way))); }
	}
	return best * size;
}
