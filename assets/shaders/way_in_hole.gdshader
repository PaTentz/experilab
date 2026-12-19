shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The hole a boss cuts in the wall to come in (WayIn): two cuts, one for each side, drawn from the top down, the light of what's behind in
// them; then it's open, the wall's thickness in it, and that light. In metres, from the middle of its foot.

uniform vec3 colour : source_color = vec3(0.70, 0.80, 0.95);
uniform float thick = 1.5;
instance uniform float tall = 8.8;
instance uniform float half_wide = 1.9;
instance uniform float slant = 1.4;
instance uniform float cut_1 = 0.0;
instance uniform float cut_2 = 0.0;
instance uniform float open = 0.0;
instance uniform float light = 0.0;

varying vec3 at;
varying vec3 eye;

float rand(float x) { return fract(sin(x * 127.1) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}

// How far inside the hole this is, metres (below 0: outside). x: from its left side, y: from its right one.
vec2 sides(vec2 p) {
	float t = clamp(p.y / tall, 0.0, 1.0);
	float h = half_wide * pow(max(sin(PI * t), 0.0), 0.75);
	float x = p.x - (t - 0.5) * slant;
	float rough = open * 0.16;
	return vec2(x + h + (noise1(p.y * 2.1) - 0.5) * rough + (noise1(p.y * 7.0) - 0.5) * rough * 0.5, h - x + (noise1(p.y * 1.8 + 9.0) - 0.5) * rough + (noise1(p.y * 8.0 + 4.0) - 0.5) * rough * 0.5);
}

void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec2 s = sides(at.xy);
	float inside = min(s.x, s.y);
	float there = step(0.0, at.y) * step(at.y, tall);
	float down = 1.0 - at.y / tall;
	float aa = fwidth(inside) + 0.004;
	// the two cuts
	float ends = smoothstep(0.0, 0.08, down) * smoothstep(1.0, 0.94, down);
	vec2 drawn = vec2(smoothstep(cut_1 + 0.01, cut_1 - 0.01, down), smoothstep(cut_2 + 0.01, cut_2 - 0.01, down));
	vec2 line = (1.0 - smoothstep(vec2(0.035), vec2(0.035 + aa), abs(s))) * drawn * ends;
	vec2 halo = exp(-abs(s) * 5.0) * drawn * ends;
	float lit = max(line.x, line.y) * there;
	float glow = max(halo.x, halo.y) * there * 0.45;
	vec3 col = colour * (lit * 2.2 + glow);
	float a = max(lit, glow);
	if (open > 0.5) {
		float hole = smoothstep(-aa, aa, inside) * there;
		vec3 way = at - eye;
		vec2 per = way.xy / max(-way.z, 0.15);
		float deep = 1.0;   // (how far into the wall you see before its side is in the way, 0..1)
		for (int i = 1; i <= 8; i++) {
			vec2 q = at.xy + per * thick * float(i) / 8.0;
			vec2 h = sides(q);
			if (min(h.x, h.y) < 0.0 || q.y < 0.0 || q.y > tall) {
				deep = float(i - 1) / 8.0;
				break;
			}
		}
		vec2 q = at.xy + per * thick * 4.0;
		float haze = 0.75 + 0.35 * noise1(q.x * 0.5 + 3.0) * noise1(q.y * 0.35) + 0.25 * smoothstep(tall, 0.0, q.y);
		vec3 behind = colour * haze * light * 1.5;
		vec3 stone = vec3(0.035) + colour * light * 0.55 * deep * deep;
		col = mix(vec3(0.0), deep >= 0.99 ? behind : stone * (0.7 + 0.5 * noise1(at.y * 6.0 + at.x * 3.0)), 1.0);
		float rim = exp(-abs(inside) * 4.0) * there * 0.3 * light;
		col = mix(colour * rim, col, hole);
		a = max(hole, rim);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
