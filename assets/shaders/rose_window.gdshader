shader_type spatial;
// The round window over the altar (the chapel of the VOW): old glass in petals, cold light behind it, most of it dirty, some of it red.
// UV = from its middle, 1 at its rim. The stone between the panes is real (mouldings); here only the lead.
render_mode specular_schlick_ggx;

uniform vec3 cold : source_color = vec3(0.42, 0.55, 0.85);
uniform vec3 pale : source_color = vec3(0.80, 0.80, 0.72);
uniform vec3 red : source_color = vec3(0.75, 0.03, 0.02);
uniform float light : hint_range(0.0, 8.0) = 1.7;

float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	float r = length(UV), a = atan(UV.y, UV.x) / TAU + 0.5;
	float ring = r < 0.25 ? 0.0 : r < 0.62 ? 1.0 : 2.0;
	float many = ring < 0.5 ? 6.0 : ring < 1.5 ? 24.0 : 48.0;
	float bands = ring < 0.5 ? 2.0 : 3.0;
	float r0 = ring < 0.5 ? 0.0 : ring < 1.5 ? 0.25 : 0.62, r1 = ring < 0.5 ? 0.25 : ring < 1.5 ? 0.62 : 1.0;
	float t = (r - r0) / (r1 - r0) * bands;
	vec2 id = vec2(floor(a * many), floor(t) + ring * 7.0);
	vec2 q = vec2(fract(a * many), fract(t));
	float across = r * TAU / many, up = (r1 - r0) / bands;
	float lead = smoothstep(0.004, 0.009, min(min(q.x, 1.0 - q.x) * across, min(q.y, 1.0 - q.y) * up));
	float pick = h(id + 3.0);
	vec3 c = pick < 0.30 ? red : pick < 0.62 ? pale * 0.8 : cold;
	c *= 0.45 + 0.75 * h(id + 11.0);
	c *= step(0.10, h(id + 23.0));                                    // (some are gone, boarded up)
	float dirt = n2(UV * 7.0) * 0.6 + n2(UV * 23.0) * 0.4;
	c *= smoothstep(0.75, 0.30, dirt) * (0.85 + 0.3 * n2(UV * vec2(60.0, 18.0)));
	c *= 0.55 + 0.45 * smoothstep(-1.0, 0.6, UV.y);                    // (the moon is high)
	ALBEDO = vec3(0.012);
	ROUGHNESS = 0.4;
	EMISSION = c * lead * light;
}
