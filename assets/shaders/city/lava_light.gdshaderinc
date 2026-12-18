// The light of the lava below on whatever stands over it: at = where in the world, down = how much the face
// looks down (1 = straight down, 0 = a wall).
vec3 lava_light(vec3 at, float down, float t) {
	vec2 q = at.xz * 0.85 + at.y * 0.5;
	float a = n2(q + vec2(t * 0.35, -t * 0.22));
	float b = n2(q * 1.7 - vec2(t * 0.28, t * 0.31) + 9.0);
	float waves = smoothstep(0.30, 0.0, abs(a - b));
	return vec3(1.0, 0.36, 0.05) * (0.25 + 0.75 * waves) * exp(-max(at.y, 0.0) * 0.16) * mix(0.16, 0.42, down);
}
