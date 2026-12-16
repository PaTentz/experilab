// What every piece of the Choir's body shares (tools/bodies/choir.js): how the bell squeezes as it swims.
instance uniform float squeeze = 0.0;      // 1 = its rim drawn together, -1 = blown up wide
instance uniform float lit = 0.0;          // 0..1 the note growing in it

float hash1(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 swim(vec3 p) {
	float low = 1.0 - smoothstep(0.0, 2.3, p.y);
	p.xz *= 1.0 - squeeze * (0.17 * low * low + 0.05 * low);
	p.y *= 1.0 + squeeze * 0.07;
	return p;
}
