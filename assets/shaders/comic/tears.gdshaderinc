// Where a spot of a black tear is: along the way it was thrown (a rope: a cylinder a metre high, its top is the tear), or round its head (a ball that runs out to a point behind it).
uniform bool drop = false;
uniform float thick = 0.17;      // half as thick as the rope is, metres
instance uniform vec3 way = vec3(0.0, 0.0, -1.0);   // how fast it was thrown (a rope), which way it flies (a drop); metres a second
instance uniform float falls = 20.0;     // how fast it falls, metres a second every second
instance uniform float from = 0.0;       // the rope is there from where it was after this many seconds...
instance uniform float to = 0.0;         // ...to where it was after this many

void tear_vertex(vec3 v, vec3 n, out vec3 tear_at, out vec3 tear_out) {
	if (drop) {
		vec3 back = -normalize(way + vec3(0.0, 0.0001, 0.0));
		float along = dot(v, back), size = length(v);
		float t = clamp(along / max(size, 0.0001), 0.0, 1.0);
		vec3 off = v - back * along;
		tear_at = off * (1.0 - 0.80 * t * t) + back * along * (1.0 + 1.9 * t * t);
		tear_out = normalize(n + back * t * 0.4);
		return;
	}
	float s = clamp(v.y + 0.5, 0.0, 1.0), t = mix(from, to, s);
	vec3 mid = way * t - vec3(0.0, 0.5 * falls * t * (t + 0.0167), 0.0), goes = normalize(way - vec3(0.0, falls * t, 0.0) + vec3(0.0, 0.0001, 0.0));
	vec3 side = normalize(cross(goes, abs(goes.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0))), up = cross(side, goes);
	float ends = sqrt(clamp(min(s, 1.0 - s) * 9.0, 0.0, 1.0));
	float round_ = thick * (0.80 + 0.26 * sin(t * 41.0) + 0.14 * sin(t * 97.0 + 2.0)) * mix(0.42, 1.0, ends);
	float shut = step(0.001, s) * step(s, 0.999);
	vec3 out_way = normalize(side * v.x + up * v.z + vec3(0.00001));
	tear_at = mid + out_way * round_ * shut;
	tear_out = normalize(mix(goes * sign(s - 0.5), out_way, shut));
}
