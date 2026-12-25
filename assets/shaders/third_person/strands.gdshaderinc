// A mesh drawn along strands that move (FlowingStrands): each of its points knows which two strands it lies between and where beside them.
uniform sampler2D strands : filter_nearest, repeat_disable;   // a row for each strand: where its points are (and how round it bends there, m); then a row for each: the way its outer side faces there
uniform int strand_points = 10;
uniform int strand_count = 1;

void on_strand(int s, float u, out vec3 p, out vec3 along, out vec3 outer) {
	float f = clamp(u, 0.0, 1.0) * float(strand_points - 1);
	int i = min(int(f), strand_points - 2);
	float t = f - float(i);
	vec3 b = texelFetch(strands, ivec2(i, s), 0).xyz;
	vec3 c = texelFetch(strands, ivec2(i + 1, s), 0).xyz;
	vec3 a = i > 0 ? texelFetch(strands, ivec2(i - 1, s), 0).xyz : 2.0 * b - c;
	vec3 d = i + 2 < strand_points ? texelFetch(strands, ivec2(i + 2, s), 0).xyz : 2.0 * c - b;
	vec3 k1 = c - a, k2 = 2.0 * a - 5.0 * b + 4.0 * c - d, k3 = 3.0 * b - a - 3.0 * c + d;
	p = 0.5 * (2.0 * b + k1 * t + k2 * t * t + k3 * t * t * t);
	along = 0.5 * (k1 + 2.0 * k2 * t + 3.0 * k3 * t * t);
	outer = mix(texelFetch(strands, ivec2(i, s + strand_count), 0).xyz, texelFetch(strands, ivec2(i + 1, s + strand_count), 0).xyz, t);
}

// Between two strands whose outer sides face different ways a lock takes the nearer one's: halfway between them there would be none. `clear`: 0 where it changes over.
vec3 between(vec3 o1, vec3 o2, float t, out float clear) {
	float one = clamp(dot(o1, o2) * 1.4, 0.06, 1.0);
	vec3 o = mix(o1, o2, clamp((t - 0.5) / one + 0.5, 0.0, 1.0));
	clear = smoothstep(0.1, 0.6, length(o));
	return o;
}

// uv: across it and along it; which: [strand, strand (whole numbers: what is behind the point is the hair's own, see hair.gdshader), how far to the second, any number of its own]; where: [off them outward, aside, how wide, how long];
// more: [how light, -, how far it leaves the others toward its end]. `middle`: how far its middle stands up.
void strand_vertex(vec2 uv, vec4 which, vec4 where, vec4 more, float middle, out vec3 at, out vec3 normal, out vec3 way) {
	vec3 p1, a1, o1, p2, a2, o2;
	float u = uv.y * where.w, clear;
	on_strand(int(which.x + 0.5), u, p1, a1, o1);
	on_strand(int(which.y + 0.5), u, p2, a2, o2);
	way = normalize(mix(a1, a2, which.z) + vec3(0.0, -0.00001, 0.0));
	vec3 outer = between(o1, o2, which.z, clear);
	outer = normalize(outer - way * dot(outer, way) + vec3(0.00001, 0.0, 0.0));
	vec3 side = cross(way, outer);
	float x = uv.x * 2.0 - 1.0;
	float leaves = 1.0 + more.z * 1.6 * uv.y * uv.y;
	float wide = where.z * 0.5 * mix(0.55, 1.0, smoothstep(0.0, 0.22, uv.y)) * pow(max(1.0 - pow(uv.y, 2.6), 0.0), 0.8);
	at = mix(p1, p2, which.z) + outer * (where.x * leaves + (1.0 - abs(x)) * wide * middle) + side * (where.y * leaves + x * wide);
	normal = normalize(outer + side * x * 0.8);
}

// How wide a lock can be there, at most (m): where its strands bend sharply a wide one would fold over itself, and it's a thread where it turns over.
float strand_room(vec2 uv, vec4 which, vec4 where) {
	float f = clamp(uv.y * where.w, 0.0, 1.0) * float(strand_points - 1), clear;
	int i = min(int(f), strand_points - 2), s1 = int(which.x + 0.5), s2 = int(which.y + 0.5);
	vec4 room = vec4(texelFetch(strands, ivec2(i, s1), 0).w, texelFetch(strands, ivec2(i + 1, s1), 0).w, texelFetch(strands, ivec2(i, s2), 0).w, texelFetch(strands, ivec2(i + 1, s2), 0).w);
	between(texelFetch(strands, ivec2(i, s1 + strand_count), 0).xyz, texelFetch(strands, ivec2(i, s2 + strand_count), 0).xyz, which.z, clear);
	return mix(mix(room.x, room.y, f - float(i)), mix(room.z, room.w, f - float(i)), which.z) * 1.5 * clear;
}
