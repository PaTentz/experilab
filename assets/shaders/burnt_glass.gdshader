shader_type spatial;
// A church window after the fire: shards in lead, some gone, some black with soot, light behind the rest.
// UV across the whole window. round = a rose: the shards go round its middle.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 glass_a : source_color = vec4(0.65, 0.10, 0.04, 1.0);
uniform vec4 glass_b : source_color = vec4(0.85, 0.52, 0.16, 1.0);
uniform vec4 glass_c : source_color = vec4(0.20, 0.34, 0.50, 1.0);
uniform float power : hint_range(0.0, 8.0) = 1.4;
uniform vec2 shards = vec2(4.0, 10.0);
uniform float broken : hint_range(0.0, 1.0) = 0.25;     // how much of it is gone (the light behind shows)
uniform float sooty : hint_range(0.0, 1.0) = 0.45;
uniform vec4 behind : source_color = vec4(0.75, 0.80, 0.90, 1.0);
uniform bool round_one = false;
uniform float dirt : hint_range(0.0, 1.0) = 0.8;
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;

vec2 h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	vec2 q = UV;
	float out_of = 0.0;
	if (round_one) {
		vec2 c = UV * 2.0 - 1.0;
		out_of = length(c);
		q = vec2(atan(c.y, c.x) / TAU + 0.5, out_of);
	}
	vec2 p = q * shards;
	vec2 cell = floor(p), f = fract(p);
	float near = 9.0, next = 9.0;
	vec2 who = cell;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec2 g = cell + vec2(float(x), float(y));
		vec2 id = round_one ? vec2(mod(g.x, shards.x), g.y) : g;
		vec2 at = vec2(float(x), float(y)) + 0.15 + 0.7 * h2(id) - f;
		float d = dot(at, at);
		if (d < near) { next = near; near = d; who = id; }
		else if (d < next) next = d;
	}
	float lead = smoothstep(0.03, 0.10, sqrt(next) - sqrt(near));
	vec2 r = h2(who + 7.3);
	vec3 c = r.x < 0.45 ? glass_a.rgb : (r.x < 0.8 ? glass_b.rgb : glass_c.rgb);
	c *= mix(0.35, 1.0, r.y);
	float soot = smoothstep(1.0 - sooty, 1.2 - sooty * 0.6, h2(who * 1.7 + 3.1).x);
	c *= mix(1.0, 0.04, soot);
	if (h2(who * 2.3 + 11.0).y < broken) c = behind.rgb;
	float grime = texture(stone, UV * vec2(0.5, 1.1)).r * 0.6 + texture(stone, UV * vec2(1.9, 4.3) + 0.3).g * 0.4;   // (smoke that went up it)
	c *= mix(1.0, smoothstep(0.35, 0.75, grime), dirt) * mix(1.0, mix(1.0, 0.15, UV.y), dirt * (round_one ? 0.0 : 1.0));
	c *= 1.0 - 0.55 * smoothstep(0.5, 0.0, sqrt(next) - sqrt(near));
	ALBEDO = c * power * lead;
}
