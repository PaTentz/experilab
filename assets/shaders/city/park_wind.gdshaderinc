// The wind over the park, the same for everything that grows there (ParkWind says how it blows).
uniform vec4 park_wind = vec4(0.8, 0.25, 0.6, 0.0);   // x, z: which way; y: how hard (0: still, 0.25: a breeze, 1: a storm); w: how many metres it has blown so far
float wind_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float wind_n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(wind_h(i), wind_h(i + vec2(1.0, 0.0)), f.x), mix(wind_h(i + vec2(0.0, 1.0)), wind_h(i + vec2(1.0, 1.0)), f.x), f.y); }
// How hard it blows at a spot now: gusts roll over the ground with the wind.
float blow(vec2 at) {
	vec2 q = at - park_wind.xz * park_wind.w;
	float g = wind_n(q * 0.075) * 0.65 + wind_n(q * 0.21 + 7.0) * 0.35;
	return park_wind.y * (0.25 + 1.6 * g * g);
}
