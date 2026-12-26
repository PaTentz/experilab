// Written by tools/comic/writer from res://assets/shaders/way_in_hole.gdshader: don't change it here. (made from: 6b10931562caf88dc875bf2fd11d60df)
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://assets/shaders/noise1.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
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

group_uniforms Pixel_Look;
uniform sampler2D stone_picture : source_color, filter_nearest, repeat_enable;   // the stone it's cut through (96 dots each way, 12 a metre)
uniform sampler2D hanging : filter_nearest, repeat_disable;                      // one of those that hang in the room behind it: white
group_uniforms;

varying vec3 at;
varying vec3 eye;

float stone_light(vec2 p) {
	return dot(texelFetch(stone_picture, ivec2(mod(floor(p * 12.0), 96.0)), 0).rgb, vec3(0.3, 0.6, 0.1));
}

// One of them on its rope: is it here? `from`: where, `big`: how big.
float hangs_here(vec2 p, vec2 from, float big) {
	vec2 q = (p - from) / big;
	float cord = step(abs(q.x), 0.05) * step(-0.1, q.y);
	vec2 size = vec2(textureSize(hanging, 0));
	vec2 uv = vec2(0.5 + q.x * 64.0 / size.x, (0.37 - q.y) * 64.0 / size.y);
	return max(cord, uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0 ? step(0.5, textureLod(hanging, uv, 0.0).r) : 0.0);
}

// The room behind it. p: where you look through, per: how far aside you see for each metre further in.
vec3 room_behind(vec2 p, vec2 per) {
	vec2 far = pixel_middle2(p + per * 5.5, vec2(12.0));
	vec2 near = pixel_middle2(p + per * 3.0, vec2(12.0));
	float lit = floor(mix(1.0, 0.25, smoothstep(0.5, tall * 0.95, far.y)) * 5.0 + 0.5) / 5.0;
	float wall = clamp(stone_light(far * 1.7) * 26.0, 0.10, 0.75);
	if (far.y < 2.3) {
		wall = far.y > 2.15 ? 0.05 : 0.55 - 0.15 * step(0.5, fract(far.x * 0.7 + far.y * 0.5));
	}
	float one = max(hangs_here(near, vec2(-1.7, 6.3), 1.25), max(hangs_here(near, vec2(0.9, 7.3), 1.25), hangs_here(pixel_middle2(p + per * 4.4, vec2(12.0)), vec2(3.4, 6.0), 1.25)));
	return colour * mix(vec3(0.42, 0.62, 1.05), vec3(1.0), light) * light * 1.5 * mix(mix(wall, 1.0, light * 0.8) * lit, 0.05, one);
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
	vec3 there = pixel_look ? vec3(pixel_middle2(at.xy, vec2(12.0)), at.z) : at;
	vec2 s = sides(there.xy);
	float inside = min(s.x, s.y);
	float on_it = step(0.0, there.y) * step(there.y, tall);
	float down = 1.0 - there.y / tall;
	float aa = (pixel_look ? 0.0 : fwidth(inside)) + 0.004;
	// the two cuts
	float ends = smoothstep(0.0, 0.08, down) * smoothstep(1.0, 0.94, down);
	vec2 drawn = vec2(smoothstep(cut_1 + 0.01, cut_1 - 0.01, down), smoothstep(cut_2 + 0.01, cut_2 - 0.01, down));
	vec2 line = (pixel_look ? 1.0 - step(vec2(0.07), abs(s)) : 1.0 - smoothstep(vec2(0.035), vec2(0.035 + aa), abs(s))) * drawn * ends;
	vec2 halo = step(0.42, exp(-abs(s) * 5.0) + (noise1(at.y * 9.0) - 0.5) * 0.3) * 0.7 * drawn * ends;
	float lit = max(line.x, line.y) * on_it;
	float glow = max(halo.x, halo.y) * on_it * 0.45;
	vec3 col = colour * (lit * 2.2 + glow);
	float a = max(lit, glow);
	if (open > 0.5) {
		float hole = smoothstep(-aa, aa, inside) * on_it;
		vec3 way = there - eye;
		vec2 per = way.xy / max(-way.z, 0.15);
		float deep = 1.0;   // (how far into the wall you see before its side is in the way, 0..1)
		for (int i = 1; i <= 8; i++) {
			vec2 q = there.xy + per * thick * float(i) / 8.0;
			vec2 h = sides(q);
			if (min(h.x, h.y) < 0.0 || q.y < 0.0 || q.y > tall) {
				deep = float(i - 1) / 8.0;
				break;
			}
		}
		vec2 q = there.xy + per * thick * 4.0;
		float haze = q.y + noise1(q.x * 3.0) * 1.2 < tall * 0.35 ? 1.15 : light > 0.5 ? 0.80 : 0.06;
		vec3 behind = colour * haze * light * 1.5;
		vec3 stone = vec3(0.035) + colour * light * 0.55 * deep * deep;
		float uneven = 0.7 + 0.5 * noise1(there.y * 6.0 + there.x * 3.0);
		if (pixel_look) {
			behind = room_behind(there.xy, per);
			stone = (vec3(0.02) + colour * light * 0.55 * deep * deep) * mix(vec3(0.5, 0.7, 1.05), vec3(1.0), light) * clamp(stone_light(vec2(there.x * 0.5 + deep * 1.5, there.y)) * 130.0, 0.8, 4.0);
			uneven = 1.0;
		}
		col = (deep >= 0.99 ? behind : deep > 0.45 ? vec3(0.004) + colour * light * 0.16 : vec3(0.0016, 0.0012, 0.0022));
		float rim = step(-0.10 - 0.10 * noise1(at.y * 3.0), inside) * on_it;
		col = mix(vec3(0.0016, 0.0012, 0.0022), col, step(0.02, inside));
		a = max(hole, rim);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
