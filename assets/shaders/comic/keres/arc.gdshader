shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
// The arc a cut leaves in the air, drawn (ThirdPersonArc): a torn flat blade shape in the sword's own colour, a pale edge where the tip went, a black line round it.
// The same shape as third_person/sword_arc.gdshader (the glowing one), which says what UV and UV2 are.
uniform float line = 1.0;   // how thick the black round it is (1 = normal: the comic sets it, "Comic Line You")
uniform vec4 hot : source_color = vec4(1.0, 0.25, 0.08, 1.0);
uniform vec4 pale : source_color = vec4(1.0, 0.93, 0.83, 1.0);
uniform float head = 0.0;   // how far the blade has come (0..1)
uniform float tail = 0.0;   // how far it is already eaten away
uniform float gone = 0.0;   // 0..1: all of it fading
uniform float strength = 0.8;
uniform float seed = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float past(float d, float at) { float k = clamp(fwidth(d) * 0.8, 0.004, 0.3); return smoothstep(at - k, at + k, d); }

void fragment() {
	float u = UV.x, v = UV.y;
	if (u > head) { discard; }
	bool stands = UV2.x > 0.5;
	float lines = stands ? 12.0 : 30.0;
	float streaks = n2(vec2(v * lines + seed, u * 2.0)) * 0.65 + n2(vec2(v * lines * 2.6, u * 4.0 + seed)) * 0.35;
	float thin = smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.90, 1.0, u) * 0.7);   // a sickle: thin at its ends
	float left = clamp((u - tail) / 0.45 + 0.35, 0.0, 1.0) * (1.0 - gone);   // it goes from where the cut began, in strokes along the way of the blade
	left *= 1.0 - smoothstep(0.3, 1.1, VERTEX.z - NODE_POSITION_VIEW.z);   // (between you and her it tears away: she is never hidden behind her own cut)
	float shape, edge = 0.0;
	if (stands) {
		shape = smoothstep(0.0, 0.70, v) * (1.0 - smoothstep(0.86, 1.0, v));
		edge = smoothstep(0.62, 0.76, v) * (1.0 - smoothstep(0.80, 0.92, v)) * thin;
	} else {
		shape = smoothstep(1.0 - thin * 0.62, 1.0, v) * 0.80;
	}
	float a = shape * mix(0.55, 1.25, streaks) * left;
	float on = past(a, 0.34 * pow(0.20 / 0.34, line)), paint = past(a, 0.34), lip = past(edge * left, 0.42);
	on = max(on, lip) * clamp(strength / 0.8, 0.0, 1.0);
	vec3 its = vec3(hot.r, max(hot.g, hot.r * 0.25), hot.b);   // (never plain red: that says "only dodge")
	vec3 c = mix(mix(vec3(0.004, 0.003, 0.006), its * 0.34, paint), its * 0.80, past(a, 0.62));
	ALBEDO = mix(c, pale.rgb, lip) * on;
	ALPHA = on;
}
