shader_type spatial;
// The stain round a body sunk in the wall: a blot with drips, nearly black, dark red at its rim. It never shines.
render_mode ambient_light_disabled, specular_disabled, shadows_disabled, depth_draw_never;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
varying flat float own;
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() { own = fract(dot(MODEL_MATRIX[3].xyz, vec3(0.37, 0.73, 0.19))) * 40.0; }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 way = normalize(p + vec2(0.0001, 0.0));
	float in_ = 0.12 + 0.26 * st_noise(way * 2.3 + own) + 0.26 * st_noise(way * 9.0 + own) - length(p * vec2(1.15, 1.0));   // (its edge: two sizes of tongues)
	for (int i = 0; i < 7; i++) {   // (what ran down out of it, long and short, a drop at the end of each)
		float r = st_h(vec2(float(i), floor(own * 7.0))), r2 = st_h(vec2(float(i) + 40.0, floor(own * 7.0)));
		float x = p.x - (float(i) - 3.0) * 0.125 - (r2 - 0.5) * 0.10 - 0.010 * sin(p.y * 11.0 + r * 20.0), ends = 0.30 + 0.62 * r, t = clamp(p.y / ends, 0.0, 1.0);
		float run = p.y < 0.0 || p.y > ends ? -1.0 : smoothstep(0.0, 0.16, p.y) * (0.008 + 0.030 * (1.0 - t) * (1.0 - t)) * (0.6 + 0.9 * r2) - abs(x);
		in_ = max(in_, max(run, 0.017 * (0.7 + 0.8 * r2) - length(vec2(x, (p.y - ends) * (p.y > ends ? 0.9 : 0.35)))));
	}
	float what = texture(normal_tex, SCREEN_UV).a;
	float k = clamp(fwidth(in_), 0.002, 0.1);
	float dry = st_noise(vec2(p.x * 34.0 + own, p.y * 3.0)) * 0.65 + st_noise(vec2(p.x * 80.0, p.y * 7.0 + own)) * 0.35;   // (brush strokes down it)
	float wet = smoothstep(0.012 - k, 0.012 + k, in_) * (1.0 - smoothstep(0.55, 0.60, dry) * step(in_, 0.30));
	ALBEDO = mix(vec3(0.085, 0.010, 0.020), vec3(0.0060, 0.0030, 0.0050), wet);
	ALPHA = smoothstep(-k, k, in_) * (what > 0.5 && what < 0.77 ? 0.0 : 1.0);   // (behind the body, never over it)
}
