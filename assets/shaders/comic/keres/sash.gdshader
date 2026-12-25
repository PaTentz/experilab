shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, depth_draw_always;
#include "res://assets/shaders/comic/keres/paint.gdshaderinc"
#include "res://assets/shaders/third_person/strands.gdshaderinc"
// Torn black cloth, drawn: a few flat folds with an ink line in each, dark wine inside, and an end torn into long points.
uniform vec3 outside : source_color = vec3(0.135, 0.124, 0.160);
uniform vec3 outside_up : source_color = vec3(0.205, 0.190, 0.240);    // the side of a fold that looks up
uniform vec3 outside_low : source_color = vec3(0.036, 0.032, 0.054);   // ...and the one that looks away
uniform vec3 worn : source_color = vec3(0.60, 0.575, 0.65);            // the thin worn line along its edges
uniform vec3 lining : source_color = vec3(0.170, 0.036, 0.050);
uniform vec3 lining_low : source_color = vec3(0.072, 0.016, 0.026);
uniform float points = 3.0;        // how many points its end is torn into
uniform float torn_up = 0.42;      // how far up the longest tear goes (share of its length)
varying vec3 cloth;                // [across it 0..1, along it (m), its own number]
varying vec2 sizes;                // [how far down it 0..1, how wide it is (m, about)]

float h(float n) { return fract(sin(n * 127.1) * 43758.5453); }

void vertex() {
	vec3 p, n, w;
	strand_vertex(UV, CUSTOM0, CUSTOM1, CUSTOM2, 0.0, p, n, w);
	VERTEX = p;
	NORMAL = n;
	cloth = vec3(CUSTOM2.x, UV.y * CUSTOM2.y, CUSTOM0.w);
	sizes = vec2(UV.y, CUSTOM2.z * 0.0023 * mix(1.0, 0.7, UV.y));
}

// How far in from its edge this place is (m): its sides have nicks, its end is torn into points. Below 0: nothing there.
float cloth_edge(float x, float y, float long) {
	float who = cloth.z * 7.0;
	// its sides: straight, with a long shallow nick here and there
	float s = step(0.5, x), k = y * 5.0 + s * 2.7 + who, i = floor(k), f = fract(k);
	float nick = (h(i + s * 31.0 + who) * 0.030 - 0.010) * (f < 0.75 ? f / 0.75 : (1.0 - f) / 0.25) * smoothstep(0.1, 0.5, y);
	float from_side = (0.5 - abs(x - 0.5)) * sizes.y - max(nick, 0.0);
	// its end: each point as long as chance has it, its tip off its middle
	float at = x * points, n = min(floor(at), points - 1.0), t = at - n, tip = 0.25 + 0.5 * h(n + who);
	float up = t < tip ? (tip - t) / tip : (t - tip) / (1.0 - tip);
	float ends = 1.0 - 0.20 * h(n * 3.0 + who + 5.0), tears = torn_up * (0.55 + 0.45 * h(n * 5.0 + who + 2.0));
	float from_end = (ends - tears * pow(up, 0.8) - y) * long * 0.30;   // (0.30: the tear's sides are steep)
	return min(from_side, from_end);
}

void fragment() {
	float x = cloth.x, y = sizes.x, long = cloth.y / max(y, 0.001);
	float edge = cloth_edge(x, y, max(long, 0.3));
	if (edge < 0.0) {
		discard;
	}
	// Folds: they run down it, closer together at the top, each a lit side and a dark one.
	float bends = x * 3.0 + 0.16 * sin(y * 5.0 + cloth.z * 3.0) + cloth.z, fold = fract(bends), side_lit = past(fold, 0.42), side_dark = 1.0 - past(fold, 0.16 + 0.10 * y);
	float line = min(fold, 1.0 - fold) / 3.0 * sizes.y;   // (metres from the fold's own line)
	float left = past(line, 0.0022 * (1.0 - smoothstep(0.35, 0.85, y)));
	vec3 c;
	if (FRONT_FACING) {
		c = mix(lining, lining_low, max(side_dark, 1.0 - past(y, 0.12)));
		left = mix(1.0, left, 0.8);
	} else {
		c = mix(mix(outside, outside_low, side_dark), outside_up, side_lit * past(fract(bends * 0.5), 0.5));
		// a thin worn line along its edge: thick here and thin there, never thinner than a dot of the screen
		float dot_wide = max(length(dFdx(VERTEX)), length(dFdy(VERTEX))), true_edge = edge * dot_wide / max(length(vec2(dFdx(edge), dFdy(edge))), 0.00001);
		float wide = 0.0036 * (0.35 + 0.65 * abs(sin(cloth.y * 9.0 + x * 5.0 + cloth.z)));
		float thin = (1.0 - smoothstep(max(wide, dot_wide) - dot_wide * 0.6, max(wide, dot_wide) + dot_wide * 0.6, true_edge)) * clamp(wide / dot_wide * 1.4, 0.25, 1.0);
		thin *= smoothstep(4.0, 10.0, sizes.y / dot_wide);   // (seen from its edge it would be nothing but that line)
		c = mix(c, worn, thin);
		left = max(left, thin);
	}
	st_strokes = 0.5 + 0.5 * sin(cloth.y * 90.0 + x * 7.0);
	paint(c, left, ALBEDO, ROUGHNESS);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = by_itself(c, left, vec3(0.14));   // (enough to tell its folds from black in the dark)
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
