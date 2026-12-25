// What a dash leaves behind, drawn (ThirdPersonGhosts): a flat shape in ink with a pale line round it. As it goes it is dragged out the way it came from and
// breaks up into the strokes of a dry brush, which lie along that way.
uniform vec4 ink : source_color = vec4(0.030, 0.026, 0.042, 1.0);    // the shape
uniform vec4 line : source_color = vec4(0.62, 0.59, 0.68, 1.0);      // the line round it
uniform float solid : hint_range(0.0, 1.0) = 0.78;                   // how little you see through it
uniform float drag = 1.1;                                            // metres its back is dragged out until it's gone
instance uniform float left : instance_index(0) = 1.0;               // 1 = just left behind, 0 = gone
instance uniform vec3 going : instance_index(1) = vec3(0.0, 0.0, -1.0);   // the way the dash went, in the world

float gh(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float gn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(gh(i), gh(i + vec2(1, 0)), f.x), mix(gh(i + vec2(0, 1)), gh(i + vec2(1, 1)), f.x), f.y); }

// Where a spot is across the way the dash went (x, y) and along it (z).
vec3 lanes(vec3 at, vec3 way) {
	vec3 a = normalize(cross(way, abs(way.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	return vec3(dot(at, a), dot(at, cross(a, way)), dot(at, way));
}
// How far a spot of it is dragged back by now. `back`: 0..1, how much it lies on the side it came from.
float dragged(vec3 lane, float back) {
	return (1.0 - left) * drag * back * (0.25 + 0.75 * gn(lane.xy * 11.0));
}
// 1 where a brush stroke is still there.
float stroke(vec3 lane, float early) {
	float s = gn(vec2(lane.y * 34.0 + lane.x * 9.0, lane.z * 1.3)) * 0.62 + gn(vec2(lane.y * 90.0 - lane.x * 21.0, lane.z * 2.6)) * 0.38;
	float d = left * 1.35 - early - s * 0.85, k = clamp(fwidth(d) * 0.7, 0.001, 0.3);
	return smoothstep(-k, k, d);
}
