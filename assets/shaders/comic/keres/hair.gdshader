shader_type spatial;
// Keres's hair, drawn as a comic: every lock is a stroke of the brush that lies flat to you however it flies, with a thin ink line where it ends, a few big flat
// shadows, and one black line round all of it. Nothing casts a shadow on it (that would be noise on hair); her own light falls on it as one big form.
render_mode cull_disabled, ambient_light_disabled, shadows_disabled, depth_draw_always;
#include "res://assets/shaders/third_person/strands.gdshaderinc"
#include "res://assets/shaders/comic/keres/paint.gdshaderinc"
uniform vec3 deep : source_color = vec3(0.17, 0.145, 0.195);   // between the tails, under everything
uniform vec3 shade : source_color = vec3(0.36, 0.325, 0.40);   // the shadows on it, and the inside of it
uniform vec3 pale : source_color = vec3(0.74, 0.715, 0.765);     // its own colour
uniform vec3 bright : source_color = vec3(0.88, 0.86, 0.895);   // the few locks on top
uniform vec3 in_dark : source_color = vec3(0.38, 0.36, 0.39);  // what light its paint has by itself, so it never goes black in the dark
uniform float ink_wide = 0.0016;    // metres: the ink along a lock's edges
uniform float line = 1.0;   // how thick the black line round it is (1 = normal: the comic sets it, "Comic Line You")
uniform float line_wide = 0.0030;   // metres: the black line round it...
uniform float line_back = 0.026;    // ...and how far behind a lock it's drawn: it shows only where nothing nearer than this lies behind it
varying vec4 lock;    // [how light, how far along it, its number (whole: which layer it lies in; behind the point: its own), how strong its ink is (under 0: it is the line)]
varying float wide;   // how wide it is here (m)
varying vec3 outer;   // the way its outer side faces, as you see it
varying float away;   // how much its outer side looks away from you: over 0 you see the inside of it
varying float low;    // which of its edges is the lower one: 1 = the one at x 0, 0 = the other

float h1(float n) { return fract(sin(n * 91.7) * 43758.5453); }

void vertex() {
	vec3 p, n, w;
	strand_vertex(UV, CUSTOM0, CUSTOM1, CUSTOM2, 0.0, p, n, w);
	float x = UV.x * 2.0 - 1.0;
	bool is_line = CUSTOM2.w < 0.0;
	vec3 out_way = normalize(n - 0.8 * x * cross(w, n)), side = cross(w, out_way);
	lock = vec4(CUSTOM2.x, CUSTOM2.y, CUSTOM0.w, CUSTOM2.w);
	float meant = CUSTOM1.z * mix(0.55, 1.0, smoothstep(0.0, 0.22, UV.y)) * pow(max(1.0 - pow(UV.y, 2.6), 0.0), 0.8);   // (as strand_vertex has it)
	vec3 middle = is_line ? p : p - side * x * meant * 0.5, look = middle - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float far = max(length(look), 0.001);
	look /= far;
	// Which way the lock itself goes: along its strands, or turned toward their side (hair.js puts that behind the point of its first strand's number: an eighth of the angle)
	float turned = (CUSTOM0.x - floor(CUSTOM0.x + 0.5)) * 8.0;
	w = w * cos(turned) + side * sin(turned);
	vec3 across = cross(w, look);
	float seen = length(across);   // (0: it points straight at you)
	across /= max(seen, 0.0001);
	vec3 up = normalize(cross(across, w));
	up *= dot(up, look) > 0.0 ? -1.0 : 1.0;   // (toward you)
	float edgewise = abs(dot(out_way, look) / max(length(look - w * dot(w, look)), 0.05));   // (0: you look at its edge)
	wide = min(is_line ? -CUSTOM2.w : meant, strand_room(UV, CUSTOM0, CUSTOM1)) * mix(0.06, 1.0, smoothstep(0.03, 0.70, seen)) * mix(0.72, 1.0, smoothstep(0.0, 0.5, edgewise));
	middle -= out_way * wide * 0.22 * (1.0 - smoothstep(0.0, 0.5, edgewise));   // (on the outline of her head: it goes round close to it, and doesn't stand up from it by half a lock)
	if (is_line) {
		float a_dot = far * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), last = smoothstep(0.97, 1.0, CUSTOM2.y);
		float more = line * max(line_wide, a_dot * 0.9 * smoothstep(25.0, 10.0, far)) * clamp(wide / 0.035, 0.35, 1.0) * smoothstep(0.02, 0.16, CUSTOM2.y);
		p = middle + across * x * (wide * 0.5 + more) * (1.0 - last) + w * more * 3.0 * last * seen + look * line_back;
	} else {
		p = middle + across * x * wide * 0.5 + up * (x * 0.07 + (1.0 - abs(x)) * 0.03) * wide - look * floor(CUSTOM0.w) * 0.005;   // (one edge lies over the lock beside it, the other under it, all along; and each lies as many layers toward you as hair.js says: `lies`. So they never cut into each other)
	}
	p += look * step(CUSTOM2.x, 0.1) * step(0.0, CUSTOM2.w) * mix(0.012, 0.028, smoothstep(0.10, 0.35, CUSTOM2.y));   // (the dark under everything stays under everything)
	VERTEX = p;
	vec3 round = normalize(out_way + across * x * 0.25);
	NORMAL = round;
	outer = (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * round, 0.0)).xyz;
	away = dot(out_way, look);
	low = clamp(0.5 + across.y * 1.6 + across.x * 0.35, 0.0, 1.0);
}

void fragment() {
	METALLIC = 0.0;
	SPECULAR = 0.0;
	st_strokes = h1(lock.z);
	NORMAL = normalize(outer);
	if (lock.w < 0.0) {
		paint(deep, 0.0, ALBEDO, ROUGHNESS);
	} else {
		float x = UV.x, v = lock.y, turn = lock.z * 6.283, out_of_middle = abs(x * 2.0 - 1.0);
		float tone = lock.x;
		vec3 c = mix(mix(mix(deep, shade, step(0.16, tone)), pale, step(0.5, tone)), bright, step(0.83, tone));
		// its shadow: one flat shape along its lower edge, wide in the middle and pointed at both ends; and a point of it down from its root
		float size = (0.22 + 0.22 * h1(lock.z + 3.0)) * pow(max(sin(3.1416 * clamp(v * 1.08, 0.0, 1.0)), 0.0), 0.7) + 0.05 * sin(v * 7.0 + turn);
		float dark = max(1.0 - past(x, size * low), past(x, 1.0 - size * (1.0 - low)));
		dark = max(dark, 1.0 - past(v + out_of_middle * 0.10, 0.17 + 0.06 * sin(turn)));
		dark = max(dark, past(away + (out_of_middle - 0.5) * 0.5, 0.12));   // (the inside of it)
		c = mix(c, shade, dark * step(0.5, tone));
		NORMAL = normalize(NORMAL - 2.0 * VIEW * min(dot(NORMAL, VIEW), 0.0));   // (the inside of it is lit as if it looked at you)
		float e = min(x, 1.0 - x) * wide, one = max(fwidth(x) * wide, 0.00001);
		float t = min(ink_wide * lock.w * (0.6 + 0.8 * sin(3.1416 * v)), wide * 0.2) * smoothstep(0.03, 0.14, v);
		float ink = (1.0 - smoothstep(max(t, one) - one * 0.7, max(t, one) + one * 0.7, e)) * clamp(t / one, 0.0, 1.0);
		paint(c, 1.0 - ink, ALBEDO, ROUGHNESS);
		NORMAL = normalize(NORMAL + VIEW * 0.45);   // (big calm lights on it: what looks at you is lit with you)
		EMISSION = by_itself(c, 1.0 - ink, in_dark);
	}
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
