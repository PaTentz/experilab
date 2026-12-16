// Many legs in one mesh, each walking by itself (LegSkirt sets these). Baked into the mesh: colour r = which leg
// ((number + 0.5) / 32; 0 = the body), b = how far along it (1 = its foot).
instance uniform float gait = 0.0;              // where it is in its step (it goes on with the way it walks)
instance uniform vec3 stride = vec3(0.0);       // how far a foot reaches, and which way
instance uniform float lift = 0.3;              // how high a foot comes up
instance uniform float wriggle = 0.05;          // how much they wriggle by themselves, in metres
instance uniform float spread = 0.0;            // let go: they slide off, each its own way, this many metres

vec3 many_legs(vec3 v, vec4 c, float time) {
	if (c.r < 0.004) {
		return v;
	}
	float id = floor(c.r * 32.0);
	float far = pow(c.b, 1.5);
	float u = fract(gait + id * 0.618034);
	float go = u < 0.6 ? 1.0 - u / 0.3 : smoothstep(0.6, 1.0, u) * 2.0 - 1.0;   // (on the ground it stays where it is; then it swings ahead)
	float up = u < 0.6 ? 0.0 : sin((u - 0.6) / 0.4 * 3.14159);
	float moving = clamp(length(stride) * 4.0, 0.0, 1.0);
	v += (stride * go + vec3(0.0, up * lift * moving, 0.0)) * far;
	vec2 out_way = normalize(v.xz + vec2(0.0001));
	vec2 across = vec2(-out_way.y, out_way.x);
	float w = time * (2.1 + fract(id * 0.37) * 1.6) + id * 2.4 - c.b * 5.0;
	v.xz += across * sin(w + spread * 4.0) * wriggle * (1.0 + spread * 3.0) * c.b;
	v.y += abs(sin(w * 0.7)) * wriggle * 0.5 * c.b * (1.0 - min(spread * 2.0, 1.0));
	if (spread > 0.0) {
		float a = id * 2.4;
		vec2 off = normalize(out_way + vec2(cos(a), sin(a)) * 0.25);
		v.y *= max(1.0 - spread * 1.6, 0.14);   // (down on the floor)
		v.xz += off * spread * (0.8 + fract(id * 0.71) * 0.7) * (0.75 + 0.25 * c.b);
	}
	return v;
}
