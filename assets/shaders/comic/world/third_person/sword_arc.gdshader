// Written by tools/comic/writer from res://assets/shaders/third_person/sword_arc.gdshader: don't change it here. (made from: f48799cd90a1ad41315cea0a59df9e0a)
shader_type spatial;
uniform float line = 1.0;   // how thick the black round it is
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
// The arc a cut leaves in the air (ThirdPersonArc): a hot thin edge where the tip went, a dark torn smear behind it, eaten away from its beginning.
// UV.x: 0..1 along the cut, UV.y: across it (1 = the far edge). UV2.x: 0 = the flat smear, 1 = its edge standing up (what you see from behind him).
uniform vec4 hot : source_color = vec4(1.0, 0.25, 0.08, 1.0);
uniform float head = 0.0;   // how far the blade has come (0..1)
uniform float tail = 0.0;   // how far it is already eaten away
uniform float gone = 0.0;   // 0..1: all of it fading
uniform float strength = 0.8;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	float u = UV.x, v = UV.y;
	if (u > head) { discard; }
	bool stands = UV2.x > 0.5;
	float lines = stands ? 14.0 : 38.0;
	float streaks = n2(vec2(v * lines + seed, u * 2.5)) * 0.6 + n2(vec2(v * lines * 2.4, u * 5.0 + seed)) * 0.4;
	float left = smoothstep(tail - 0.15, tail + 0.35, u + (streaks - 0.5) * 0.6);   // torn along the way the blade went
	float thin = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.90, 1.0, u) * 0.7);   // a sickle: thin at its ends
	float keep = left * (1.0 - gone) * strength;
	float smear, edge;
	if (stands) {
		edge = smoothstep(0.66, 0.74, v) * (1.0 - smoothstep(0.80, 0.92, v));
		smear = smoothstep(0.0, 0.72, v) * (1.0 - smoothstep(0.80, 1.0, v));
		smear *= smear * mix(0.15, 1.0, smoothstep(0.25, 0.75, streaks));
	} else {
		float inside = 1.0 - thin * 0.62;
		smear = smoothstep(inside, 1.0, v);
		smear *= smear * mix(0.35, 1.0, streaks) * 0.55;
		edge = 0.0;
	}
	vec3 glow = hot.rgb * smear * 0.95 + mix(hot.rgb, vec3(1.0), 0.45) * edge * 1.5 * thin;
	float st_a = smear * (stands ? 1.7 : 1.3) * left * (1.0 - gone), st_k = clamp(fwidth(st_a), 0.01, 0.3), st_e = edge * thin * left * (1.0 - gone), st_ke = clamp(fwidth(st_e), 0.01, 0.4);
	float st_core = smoothstep(0.45 - st_ke, 0.45 + st_ke, st_e), st_ink = 0.36 * pow(0.16 / 0.36, line), st_ki = line > 1.0 ? min(st_k, st_ink * 0.9) : st_k, st_on = max(smoothstep(st_ink - st_ki, st_ink + st_ki, st_a), st_core);
	vec3 st_c = mix(mix(vec3(0.0), vec3(0.72, 0.17, 0.025), smoothstep(0.36 - st_k, 0.36 + st_k, st_a)), vec3(1.0, 0.86, 0.62), st_core);
	ALBEDO = st_c * st_on;
	ALPHA = st_on;
}
