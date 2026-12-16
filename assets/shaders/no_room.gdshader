shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// What's behind Knock's door: no room, only a black sky far below and above. The stars are as far away as real
// ones: they don't move when you do, whatever the door does.

uniform vec4 black : source_color = vec4(0.0012, 0.0010, 0.0035, 1.0);
uniform vec4 haze : source_color = vec4(0.055, 0.018, 0.12, 1.0);
uniform vec4 star : source_color = vec4(0.80, 0.86, 1.0, 1.0);
uniform float stars : hint_range(0.0, 8.0) = 3.2;                 // how bright
uniform float drift : hint_range(0.0, 0.2) = 0.012;               // how fast they wheel round
uniform float edge : hint_range(0.0, 1.0) = 0.35;                 // it thins out into black toward its frame

varying vec3 world;

float hash3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float field(vec3 d, float n, float few, float seed) {
	vec3 p = d * n;
	vec3 i = floor(p);
	float own = hash3(i + seed);
	vec3 at = vec3(hash3(i + seed + 1.1), hash3(i + seed + 2.2), hash3(i + seed + 3.3)) * 0.6 + 0.2;
	float r = length(fract(p) - at);
	float wide = max((fwidth(p.x) + fwidth(p.y) + fwidth(p.z)) * 0.6, 0.02);
	return step(few, own) * smoothstep(0.05 + wide, 0.0, r) * (0.35 + 0.65 * fract(own * 57.0)) * (0.75 + 0.25 * sin(TIME * (1.0 + own * 4.0) + own * 90.0));
}

void fragment() {
	vec3 d = normalize(world - CAMERA_POSITION_WORLD);
	float a = TIME * drift;
	d.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * d.xy;
	float s = field(d, 30.0, 0.72, 0.0) * 0.8 + field(d, 64.0, 0.45, 40.0) * 0.28 + field(d, 11.0, 0.90, 90.0) * 1.8;
	float cloud = noise3(d * 3.0 + 4.0) * 0.6 + noise3(d * 8.0) * 0.3 + noise3(d * 19.0) * 0.1;
	vec3 c = black.rgb + haze.rgb * pow(smoothstep(0.38, 0.78, cloud), 1.6);
	vec2 q = abs(UV * 2.0 - 1.0);
	float in_frame = 1.0 - edge * smoothstep(0.75, 1.0, max(q.x, q.y));
	ALBEDO = (c + star.rgb * s * stars) * in_frame;
}
