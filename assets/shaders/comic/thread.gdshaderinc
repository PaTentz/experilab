// Where a spot of a thread of blood is (ScapegoatThreads): a cylinder a metre high, bent from a to b. Lumps run along it to b.
uniform float thick = 0.065;          // half as thick as it is, metres
uniform float thick_afar = 0.0042;    // ...and at least this much for every metre you're off: it can be seen from far
instance uniform vec3 a = vec3(0.0);
instance uniform vec3 b = vec3(0.0, 0.0, -1.0);
instance uniform float tail = 0.0;    // it is there from here...
instance uniform float head = 1.0;    // ...to here (0 = at a, 1 = at b)
instance uniform float rise = 0.0;    // metres it goes up in the middle
instance uniform float age = 0.0;
instance uniform float seed = 0.0;

vec3 thread_mid(float t) {
	vec3 d = b - a;
	vec3 side = normalize(cross(d + vec3(0.001, 0.0, 0.0), vec3(0.0, 1.0, 0.0)));
	float loose = 4.0 * t * (1.0 - t), l = length(d);
	return a + d * t + vec3(0.0, rise * loose, 0.0) + (side * sin(t * l * 0.9 + seed + age * 9.0) + vec3(0.0, 1.0, 0.0) * sin(t * l * 1.3 + seed * 2.0 - age * 7.0)) * 0.10 * min(loose * 2.0, 1.0);
}

void thread_vertex(vec3 v, vec3 eye, float more, out vec3 thread_at, out vec3 thread_out) {
	float s = clamp(0.5 - v.y, 0.0, 1.0), t = mix(tail, head, s), l = distance(a, b);
	vec3 mid = thread_mid(t), goes = normalize(thread_mid(min(t + 0.01, 1.01)) - thread_mid(t - 0.01));
	vec3 side = normalize(cross(goes, abs(goes.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), up = cross(goes, side);
	float lumps = 0.62 + 0.38 * sin(t * l * 2.6 - age * 34.0 + seed) + 0.30 * pow(max(sin(t * l * 0.9 - age * 21.0 + seed * 3.0), 0.0), 6.0);
	float ends = sqrt(clamp(min(s, 1.0 - s) * 12.0, 0.0, 1.0));
	float wide = max(thick, thick_afar * distance(mid, eye)) * lumps * ends;
	thread_out = normalize(side * v.x + up * v.z + vec3(0.00001));
	thread_at = mid + thread_out * (wide + more * (0.35 + 0.65 * ends)) * step(0.0005, s) * step(s, 0.9995);
}
