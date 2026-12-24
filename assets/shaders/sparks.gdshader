shader_type particles;
#include "res://assets/shaders/pixels.gdshaderinc"
// A burst of sparks on the graphics card (Fx.spray draws it, SparkLook says how): thrown out of one
// spot in a pattern, slowed by the air, falling, bouncing off the ground, shrinking away.

uniform int pattern = 0;          // 0 all around, 1 a dome, 2 a jet along `way`, 3 a flat ring
uniform vec3 way = vec3(0.0, 1.0, 0.0);
uniform float spread = 0.5;       // radians round `way` (jet), off the flat (ring)
uniform float lift = 0.0;         // m/s added upward
uniform float speed = 20.0;
uniform float speed_vary = 0.5;
uniform float drag = 0.0;
uniform float fall = 9.8;
uniform float bounce = 0.0;
uniform float life = 1.0;
uniform float life_vary = 0.5;
uniform float spray_time = 0.0;
uniform float width = 0.08;       // metres
uniform float width_vary = 0.5;
uniform float streak = 0.0;       // seconds of its flight it's drawn over
uniform float shrink_from = 0.0;
uniform float spin = 0.0;
uniform float start_radius = 0.0;
uniform float farthest = 0.0;     // metres from the middle it can get to, shrinking away on the last quarter (0 = no limit)
uniform float bright = 1.0;
uniform vec4 colors[8];           // linear
uniform int color_count = 1;
uniform float cools = 0.0;         // how far they go from their colour through dark red to black
uniform bool rests = false;       // solid things: they stop turning as they come to rest

float rnd(uint n, uint seed) {
	uint x = (n * 1664525u + 1013904223u) ^ (seed * 747796405u);
	x = ((x >> 16u) ^ x) * 0x45d9f3bu;
	x = ((x >> 16u) ^ x) * 0x45d9f3bu;
	x = (x >> 16u) ^ x;
	return float(x & 0xFFFFFFu) / float(0x1000000u);
}

// How a spark sits: along its flight (a streak), or tumbling.
mat3 pose(vec3 v, float w, float age, uint n, uint seed) {
	float fast = length(v);
	if (streak > 0.0 && fast > 0.05 && !pixel_look) {   // (in the pixel look: square bits, not thin lines)
		vec3 y = v / fast;
		vec3 x = normalize(abs(y.y) < 0.95 ? cross(y, vec3(0.0, 1.0, 0.0)) : cross(y, vec3(1.0, 0.0, 0.0)));
		return mat3(x * w, y * (w + fast * streak * min(age * 12.0, 1.0)), cross(x, y) * w);
	}
	float a = rnd(n, seed + 11u) * 6.283 + spin * age * (0.5 + rnd(n, seed + 12u));
	float b = rnd(n, seed + 13u) * 6.283 + spin * age * 0.7;
	mat3 ra = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a)));
	mat3 rb = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(b), sin(b)), vec3(0.0, -sin(b), cos(b)));
	return ra * rb * w;
}

void start() {
	uint n = INDEX;
	uint s = RANDOM_SEED;
	float turn = rnd(n, s + 1u) * 6.283185;
	float h = rnd(n, s + 2u);
	vec3 d = way;
	float push = 1.0;
	if (pattern == 2) {
		h = pow(h, 1.3);                  // (thinner and slower toward its edge: a plume, not a cut cone)
		push = mix(1.0, 0.35, h);
		float c = mix(1.0, cos(spread), h);
		float r = sqrt(max(1.0 - c * c, 0.0));
		vec3 x = normalize(abs(way.y) < 0.95 ? cross(way, vec3(0.0, 1.0, 0.0)) : cross(way, vec3(1.0, 0.0, 0.0)));
		d = way * c + (x * cos(turn) + cross(x, way) * sin(turn)) * r;
	} else {
		float y = pattern == 0 ? h * 2.0 - 1.0 : pattern == 1 ? h : sin((h - 0.5) * 2.0 * spread);
		float r = sqrt(max(1.0 - y * y, 0.0));
		d = vec3(cos(turn) * r, y, sin(turn) * r);
	}
	VELOCITY = d * push * speed * mix(1.0, rnd(n, s + 3u), speed_vary) + vec3(0.0, lift, 0.0);
	CUSTOM.x = -spray_time * rnd(n, s + 4u);                                  // its age (below 0: not out yet)
	CUSTOM.y = max(life * mix(1.0, rnd(n, s + 5u), life_vary), 0.01);
	CUSTOM.z = width * mix(1.0, rnd(n, s + 6u), width_vary) * (pixel_look && streak > 0.0 ? 1.3 : 1.0);
	CUSTOM.w = 0.0;
	vec4 c = colors[min(int(rnd(n, s + 7u) * float(color_count)), color_count - 1)];
	COLOR = vec4(c.rgb * bright, c.a);
	USERDATA1 = COLOR;
	USERDATA2 = vec4(0.0);             // x: how long it has been turning (rests)
	TRANSFORM = EMISSION_TRANSFORM;
	TRANSFORM[3].xyz += d * start_radius * rnd(n, s + 8u);
	mat3 p = pose(VELOCITY, CUSTOM.x < 0.0 ? 0.00001 : CUSTOM.z, 0.0, n, s);
	TRANSFORM[0].xyz = p[0];
	TRANSFORM[1].xyz = p[1];
	TRANSFORM[2].xyz = p[2];
}

void process() {
	CUSTOM.x += DELTA;
	if (CUSTOM.x < 0.0) {                 // (waits where it is; the engine moves it by VELOCITY: taken back)
		TRANSFORM[3].xyz -= VELOCITY * DELTA;
	} else {
		float t = CUSTOM.x / CUSTOM.y;
		if (t >= 1.0) {
			ACTIVE = false;
		}
		VELOCITY *= exp(-drag * DELTA);
		VELOCITY.y -= fall * DELTA;
		if (COLLIDED && bounce > 0.0) {
			TRANSFORM[3].xyz += COLLISION_NORMAL * COLLISION_DEPTH;
			float into = dot(VELOCITY, COLLISION_NORMAL);
			if (into < 0.0) {
				VELOCITY -= COLLISION_NORMAL * into * (1.0 + bounce);
				VELOCITY *= mix(0.7, 1.0, bounce);
			}
		}
		if (cools > 0.0) {
			float cold = clamp(t * 1.15, 0.0, 1.0) * cools;
			vec3 ember = USERDATA1.rgb * vec3(0.50, 0.07, 0.03);
			COLOR.rgb = mix(mix(USERDATA1.rgb, ember, smoothstep(0.05, 0.50, cold)), ember * 0.04, smoothstep(0.50, 0.95, cold));
		}
		float w = CUSTOM.z * (1.0 - smoothstep(min(shrink_from, 0.99), 1.0, t));
		if (farthest > 0.0) {
			float out_at = distance(TRANSFORM[3].xyz, EMISSION_TRANSFORM[3].xyz) / farthest;
			if (out_at >= 1.0) {
				ACTIVE = false;
			}
			w *= 1.0 - smoothstep(0.75, 1.0, out_at);
		}
		USERDATA2.x += DELTA * smoothstep(0.5, 3.0, length(VELOCITY));
		mat3 p = pose(VELOCITY, max(w, 0.00001), rests ? USERDATA2.x : CUSTOM.x, INDEX, RANDOM_SEED);
		if (streak > 0.0 && !pixel_look) {
			p[1] *= clamp(w / max(CUSTOM.z, 0.00001), 0.001, 1.0);
		}
		TRANSFORM[0].xyz = p[0];
		TRANSFORM[1].xyz = p[1];
		TRANSFORM[2].xyz = p[2];
	}
}
