// What the offices' walls, floors and roof share (Afterlife Insurance): which room a spot is in, and its light.
#include "res://assets/shaders/city/city.gdshaderinc"

const vec3 LAMP[8] = {
	vec3(0.50, 0.82, 0.08),    // 0 the archive
	vec3(1.00, 0.24, 0.46),    // 1 the break room
	vec3(0.06, 0.66, 0.95),    // 2 I.T.
	vec3(1.00, 0.42, 0.05),    // 3 accounting
	vec3(1.00, 0.62, 0.20),    // 4 the court
	vec3(0.42, 0.50, 0.30),    // 5 the meeting
	vec3(0.95, 0.66, 0.08),    // 6 human resources
	vec3(1.00, 0.50, 0.10)};   // 7 outside
const vec3 EDGE = vec3(0.04, 0.90, 0.50);   // where you can go: doors, vents, edges

int room_of(vec2 q) {
	if (abs(q.y) > 16.6 || q.x < -84.6 || q.x > -27.4) {
		return 7;
	}
	int south = q.y > 0.0 ? 1 : 0;
	return q.x < -70.0 ? south : (q.x < -56.0 ? 2 + south : (q.x < -42.0 ? 4 : 5 + south));
}

// a skull about half a metre wide; dark = its eyes, nose and teeth
float skull(vec2 q, out float dark) {
	float d = length(q * vec2(1.0, 1.08) - vec2(0.0, 0.05)) - 0.25;
	d = melt(d, sd_box(q + vec2(0.0, 0.17), vec2(0.13, 0.12), 0.04), 0.05);
	float eyes = length((vec2(abs(q.x), q.y) - vec2(0.105, 0.02)) * vec2(1.0, 1.1)) - 0.066;
	float nose = max(abs(q.x) - 0.035 + (q.y + 0.09) * 0.4, abs(q.y + 0.10) - 0.035);
	float teeth = max(abs(fract(q.x / 0.065) - 0.5) * 0.065 - 0.008, max(abs(q.x) - 0.11, abs(q.y + 0.23) - 0.05));
	dark = min(min(eyes, nose), teeth);
	return d;
}
