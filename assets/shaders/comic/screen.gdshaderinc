// The comic's last pass, over the whole picture, before anything see-through: flat light, solid black shadows, a thick ink line round things. What a surface is, it reads out
// of its roughness: under 0.5 = dressed by tools/comic/writer (how light its own colour is, times 0.48), 0.5 to 0.77 = drawn by hand (0.54 = ink), 0.77 to 0.99 = the Blade's hall, 1 = no light falls on it.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform sampler2D picture : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec3 ink : source_color = vec3(0.018, 0.015, 0.024);
uniform vec4 hall_tones = vec4(0.13, 0.30, 0.55, 0.95);   // his hall, from no light to a lot
uniform vec3 hall_tint = vec3(1.0);   // laid over all its stone
uniform vec3 floor_hue : source_color = vec3(0.38, 0.36, 0.44);
uniform vec3 wall_hue : source_color = vec3(0.26, 0.31, 0.40);
#ifdef OWN_PAINT
uniform sampler2D paint_floor : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D paint_wall : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wall_there = false;   // (not in the hole he takes you down: its wall is plain blocks)
#endif
uniform vec4 lines = vec4(1.0);   // how thick the black line is (1 = normal, 2 = double, 0 = none; a thick one grows outwards) round: you, enemies and people, what flies, places (kind.gdshaderinc; ComicLook sets them)
uniform vec4 rings = vec4(1.0, 0.0, 0.0, 0.0);   // ...and how far from something a line can be, from near to far, then 0: at each of those, at 1 for the thicker ones, and between two that are far apart (or something thin has a second line beside it)
uniform vec2 more_rings = vec2(0.0);
uniform float dark = 0.30;    // below this much light it is solid black
uniform bool burning = false;    // somebody burns red now, "only dodge" (comic_look.gd): what is that red keeps it, whatever light falls on it, and no line eats it
uniform float town = 0.0;        // VERTIGO: a line round everything that is painted on a wall too, and its paint keeps its colour in the shadows
uniform float town_low = 1.0;    // ...and how light its dark stone is (the streets, the walls between the lights): less = blacker, what shines stands out more
uniform vec3 shade_hue = vec3(0.62, 0.72, 1.18);   // ...and which colour
uniform float shade_own = 0.25;    // ...and how much of the thing's own colour, under the light there, stays in it (0 to 1)
uniform vec3 lit_tones = vec3(0.24, 0.55, 1.25);   // everywhere but the Blade's hall: little light, enough, a lot
uniform float see_into = 0.0;    // ...or a flat dark colour, this strong: in every place but the Blade's, which is black there on purpose

#ifndef ALONE   // (see_through/alone.gdshader: the enemies you see through, by themselves)
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
#endif

float near_at(vec2 uv, mat4 inv) {
	return inv[2][3] * texture(depth_tex, uv).r + inv[3][3];   // (1 / how far it is: of the whole sum only this is left)
}

bool past_the_screen(vec2 uv) { return uv != clamp(uv, vec2(0.0), vec2(1.0)); }

// Which of the four lines goes round it: 0 you, 1 enemies and people, 2 what flies, 3 the place.
const vec2 WAYS[8] = { vec2(1.0, 0.0), vec2(0.0, 1.0), vec2(0.7, 0.7), vec2(0.7, -0.7), vec2(0.92, 0.38), vec2(0.38, 0.92), vec2(0.92, -0.38), vec2(0.38, -0.92) };   // (where the line looks to both sides)

// kind_heard, only for the park's own marks.
float kind_in_park(inout vec4 there, mat3 ax) {
	if (there.a > 0.996 || (there.a > 0.77 && there.a < 0.99)) { return 0.0; }
	vec3 m = (there.xyz * 2.0 - 1.0) * ax;
	if (m.z <= 0.6 || dot(m.xy, m.xy) >= 0.024) { return 0.0; }
	there.xyz = vec3(0.5, 0.5, 0.0);
	return m.x < -0.03 ? KIND_GRASS : m.y > 0.0 ? KIND_SOMEBODY : KIND_GROWS;
}

// VERTIGO: is there a line between two spots of something painted? Where one is much darker, or another colour.
float paint_line(vec2 at_a, vec2 at_b, float ra, float rb, float d) {
	float line = smoothstep(0.40, 0.56, log2(max(ra, rb) / max(min(ra, rb), 0.02))) * smoothstep(0.007, 0.018, d);
	if (d <= 0.010 || line >= 1.0) { return line; }
	vec3 ca = texture(picture, at_a).rgb, cb = texture(picture, at_b).rgb;
	float la = dot(ca, vec3(0.333)), lb = dot(cb, vec3(0.333));
	float seen = smoothstep(0.03, 0.08, min(la / max(ra * ra * 4.34, 0.002), lb / max(rb * rb * 4.34, 0.002)));   // (the pen's own black is no other colour: no line round a stroke)
	return max(line, smoothstep(0.75, 1.10, length(ca / max(la, 0.002) - cb / max(lb, 0.002))) * seen * smoothstep(0.010, 0.022, d));
}

int whose(float kind, float rough, float d) {
	if (kind > 0.5) { return kind < 4.5 ? int(kind + 0.5) - 1 : kind < 5.5 ? 1 : 3; }
	return rough > 0.99 && d > 2.5 ? 0 : 3;   // (a light on what's in your hands: yours)
}

void fragment() {
#ifdef ALONE
	if (seen_outside(SCREEN_UV)) { discard; }
#endif
	vec2 one = 1.0 / VIEWPORT_SIZE;
	vec3 c = texture(picture, SCREEN_UV).rgb;
	vec4 nr = texture(normal_tex, SCREEN_UV);
	float raw = texture(depth_tex, SCREEN_UV).r;
	float d = near_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	mat3 ax = town > 0.5 ? kind_axes(SCREEN_UV, INV_PROJECTION_MATRIX) : mat3(1.0);
	float drawn_in;
	float kind = kind_heard(nr.xyz, nr.a, ax, town > 0.5, drawn_in);
	vec3 to = c;
	vec3 inside = vec3(0.0);
	float glows = 0.0, beside = 0.0;   // (VERTIGO: this shines by itself; how bright what's next to it is)
	if (raw > 0.0) {
		bool hall = nr.a > 0.77 && nr.a < 0.99, drawn = nr.a > 0.5 && nr.a < 0.77;   // (what is drawn: he, and his hall; all the way rough = something plain, never drawn)
		bool chain = nr.a > 0.495 && nr.a < 0.535;   // (the hook's: links too small for a line round each)
		float own = hall ? (nr.a - 0.78) / 0.20 : chain ? (nr.a > 0.519 ? 0.62 : 0.42) : drawn ? (nr.a - 0.54) / 0.22 : nr.a / 0.48;
		own = max(own * own, hall ? 0.0001 : 0.002);
		float l = dot(c, vec3(0.3, 0.6, 0.1));
		float l0 = l;
		vec3 c0 = c;
		if (hall && nr.a > 0.79) {   // (a shadow's edge is grain, pixel by pixel: evened out first, or the edge of the black shape is a cloud of specks)
			vec3 sum = c;
			float n = 1.0;
			for (int i = 0; i < 12; i++) {
				float an = float(i) * 2.39996, r = (1.5 + float(i) * 0.55) * VIEWPORT_SIZE.y / 1080.0;
				vec2 at = SCREEN_UV + vec2(cos(an), sin(an)) * r * one;
				if (abs(texture(normal_tex, at).a - nr.a) < 0.004) { sum += texture(picture, at).rgb; n += 1.0; }
			}
			c0 = sum / n;
			l0 = dot(c0, vec3(0.3, 0.6, 0.1));
		}
		float e = l0 / own;
		// flat shapes, no pattern in them: black, a deep tone, the colour (user, 2026-12-24: no dots on anything)
		float k = clamp(fwidth(e) * 0.5, 0.003, hall ? 0.05 : 0.25);
		float lit = smoothstep(dark - k, dark + k, e);
		float deep = drawn ? 1.0 : smoothstep(dark * 1.75 - k, dark * 1.75 + k, e);
		float bright = smoothstep(0.80 - k, 0.80 + k, e);
		float hot = smoothstep(1.5 - k, 1.5 + k, e);
		vec3 hue = c / max(l, 1e-4);
		hue = mix(vec3(1.0), hue, 1.15);
		vec3 full = max(hue, 0.0) * own;
		float some = 0.45 + 0.55 * smoothstep(dark * 0.22 - k * 0.4, dark * 0.22 + k * 0.4, e);   // (two depths of shadow: where a little light comes, and where none does)
		vec3 cold = mix(shade_hue, hue, shade_own * some) * own * see_into * some;
		to = mix(ink + cold, full * mix(mix(lit_tones.x, lit_tones.y, deep), lit_tones.z, bright) * mix(1.0, 1.7, hot), lit);
		if (town > 0.5 && !hall && !drawn && !chain) {
			vec3 paint = max(mix(vec3(1.0), c / max(l, 1e-4), 1.08), 0.0) * own;
			vec3 shade = paint / vec3(0.76, 1.10, 1.06);   // (in the shade only the sky's green light falls on it: a yellow would come out green, a red black)
			shade = shade * own / max(dot(shade, vec3(0.3, 0.6, 0.1)), 1e-4) * mix(vec3(0.31, 0.37, 0.50), vec3(0.32, 0.29, 0.38), smoothstep(0.30, 0.70, own));
			to = mix(shade, paint * mix(0.70, 1.06, deep), lit);
			to = mix(ink, to, smoothstep(0.015, 0.045, e));   // (what the pen drew)
			glows = smoothstep(0.72, 0.86, e);
			to *= mix(mix(town_low, 1.0, smoothstep(0.03, 0.16, own)), 1.0, glows);
		}
		if (drawn) {   // black is only what is drawn black: its shadow is a flat colour of its own
			bool line = nr.a < 0.551 && !chain;
			vec3 shade = d > 2.5 ? mix(vec3(0.62, 0.50, 0.74), hue, 0.6) * own * 0.24 : see_into > 0.0 ? mix(vec3(0.62, 0.50, 0.74), hue, 0.75) * own * 0.26 : vec3(0.62, 0.50, 0.74) * own * 0.105;   // (nearer than 40 cm = your hands: a little lighter, and they keep their colour)
			to = line ? ink : mix(mix(shade, full * mix(0.46, 0.92, bright) * mix(1.0, 1.12, hot), lit), c, burning && d < 2.5 && c.r > 4.0 * max(c.g, c.b) ? smoothstep(0.25, 0.35, c.r) : 0.0);   // (who burns red is that red everywhere, in the dark too)
		}
		if (hall) {   // (its paint keeps its colour whatever light falls on it; only red light dyes it, in flat steps: no soft clouds of colour on it)
#ifdef OWN_PAINT
			// (his drawn arena has gold, steel and blood in it: each spot has its own colour, looked up. How red the light is, not how red the paint is: gold is no warning)
			vec3 paint = mix(wall_hue, floor_hue, step(0.6, (INV_VIEW_MATRIX * vec4(nr.xyz * 2.0 - 1.0, 0.0)).y));
			vec4 st_p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
			st_p.xyz /= st_p.w;
			vec3 st_w = (INV_VIEW_MATRIX * vec4(st_p.xyz, 1.0)).xyz, st_n = nr.xyz * 2.0 - 1.0;
			float st_lod = log2(max(30.7 * length(st_p.xyz) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y) / max(sqrt(abs(dot(normalize(st_n), normalize(st_p.xyz)))), 0.25), 1.0));
			bool st_floor = (INV_VIEW_MATRIX * vec4(st_n, 0.0)).y > 0.6;
			if (st_floor && abs(st_w.y) < 0.3 && dot(st_w.xz, st_w.xz) < 1024.0) { paint = textureLod(paint_floor, st_w.xz / 64.0 + 0.5, st_lod).rgb; }
			else if (!st_floor && wall_there && st_w.y > 0.0 && st_w.y < 22.4) { paint = textureLod(paint_wall, vec2(-atan(st_w.x, st_w.z) / TAU, 1.0 - st_w.y / 23.0), st_lod).rgb; }
			vec3 st_light = c0 / max(paint, vec3(0.004));
			float p = 0.8 * st_light.r / max(max(st_light.g, st_light.b), 0.0002 / 0.1), kp = clamp(fwidth(p) * 0.7, 0.01, 0.08);
			float red = 0.32 * smoothstep(1.0 - kp, 1.0 + kp, p) + 0.38 * smoothstep(2.0 - kp, 2.0 + kp, p) + 0.30 * smoothstep(6.0 - kp, 6.0 + kp, p);
#else
			float p = c0.r / max(max(c0.g, c0.b), 0.0002), kp = clamp(fwidth(p) * 0.7, 0.01, 0.08);
			float red = 0.32 * smoothstep(1.0 - kp, 1.0 + kp, p) + 0.38 * smoothstep(2.0 - kp, 2.0 + kp, p) + 0.30 * smoothstep(6.0 - kp, 6.0 + kp, p);
			vec3 paint = mix(wall_hue, floor_hue, step(0.6, (INV_VIEW_MATRIX * vec4(nr.xyz * 2.0 - 1.0, 0.0)).y));
#endif
			paint = mix(paint * hall_tint / dot(paint, vec3(0.3, 0.6, 0.1)), vec3(2.1, 0.05, 0.10), red);
			float k0 = clamp(fwidth(e) * 0.7, 0.0008, 0.01);
			full = paint * own * (0.10 + 0.40 * smoothstep(0.012 - k0, 0.012 + k0, e) + 0.50 * smoothstep(0.045 - k0, 0.045 + k0, e));   // (no light at all, as when he has drunk it: black)
			to = ink + full * mix(mix(hall_tones.x, hall_tones.y, lit), mix(hall_tones.z, hall_tones.w, bright), deep * lit);
		}
		inside = drawn ? vec3(0.42, 0.38, 0.40) * (nr.a < 0.551 && !chain ? 1.0 : 0.5 * (1.0 - lit)) : hall ? vec3(0.0) : full * 1.1 * (1.0 - lit) * (see_into > 0.0 ? 0.45 : 1.0) * (1.0 - town);   // (drawn black on black: a thin pale line keeps its shape)
		if (nr.a > 0.99) {   // (what no light falls on: his red cut that flies at you, the black over the hole. Its own colour, in flat steps)
			float m = max(c.r, max(c.g, c.b)), km = clamp(fwidth(m) * 0.6, 0.002, 0.08);
			to = mix(ink, c / max(m, 0.001) * (0.42 + 0.43 * smoothstep(0.055 - km, 0.055 + km, m) + 0.40 * smoothstep(0.7 - km, 0.7 + km, m)), smoothstep(0.004, 0.010, m));
			inside = vec3(0.0);
			glows = town > 0.5 ? glows : smoothstep(0.1, 0.3, m) * (1.0 - step(4.0 * max(c.g, c.b), c.r));   // (a ring to hook, a lamp)
		}
	}
	float px = VIEWPORT_SIZE.y / 1080.0;
	float w = px * mix(1.3, 3.4, smoothstep(0.03, 0.35, d));
	float edge = 0.0, rim = 0.0, red_itself = burning && c.r > 4.0 * max(c.g, c.b) ? smoothstep(0.25, 0.35, c.r) : 0.0;   // (what is that bright red itself: "only dodge")
	bool blade = raw > 0.0 && kind == KIND_GRASS, mine = raw > 0.0 && (kind == KIND_SOMEBODY || kind == KIND_GROWS);   // (the park's)
	float round_it = 0.0;
	int own_line = whose(kind, nr.a, d);
#ifdef ALONE
	const bool ones = false;
#else
	bool ones = lines == vec4(1.0);
#endif
	for (int i = 0; i < 4 && ones; i++) {   // (all four lines as they were drawn, as nearly always: the same as below, without asking whose each spot is)
		vec2 at_a = SCREEN_UV - WAYS[i] * one * w, at_b = SCREEN_UV + WAYS[i] * one * w;
		if (past_the_screen(at_a) || past_the_screen(at_b)) { continue; }
		float a = near_at(at_a, INV_PROJECTION_MATRIX), b = near_at(at_b, INV_PROJECTION_MATRIX), ka = 0.0, kb = 0.0;
		vec4 sa = texture(normal_tex, at_a), sb = texture(normal_tex, at_b);
		if (town > 0.5) {
			ka = kind_in_park(sa, ax);
			kb = kind_in_park(sb, ax);
			if (!blade && ((ka == KIND_GRASS && a > d) || (kb == KIND_GRASS && b > d))) { continue; }
			if (!mine && ((ka > 4.5 && ka < 6.5 && a > d * 1.01) || (kb > 4.5 && kb < 6.5 && b > d * 1.01))) { round_it = 1.0; }
		}
		edge = max(edge, smoothstep(0.06, 0.12, abs(a + b - 2.0 * d) / max(d, 1e-4)));
		if (!mine && max(ka, kb) > 4.5) { continue; }
		edge = max(edge, smoothstep(0.5, 0.8, length(sa.xyz - sb.xyz)) * smoothstep(0.012, 0.03, d));
		if (town > 0.5 && raw > 0.0 && max(max(sa.a, sb.a), nr.a) < 0.495) {
			beside = max(beside, max(sa.a, sb.a));
			if (edge < 1.0 && !blade) { edge = max(edge, paint_line(at_a, at_b, sa.a, sb.a, d)); }
		}
	}
#ifdef ALONE
	float nearest = d;   // (the line outside of it is as near as it is)
#endif
	for (int r = 0; r < 6 && !ones; r++) {   // (so far from it its line is looked for, all four groups at once: ComicLook says how far there's anything to find)
		float out_ = r < 4 ? rings[r] : more_rings[r - 4];
		if (out_ <= 0.0) { break; }
		bool out_there = out_ > 1.0;   // (a thick line grows outwards: what it's round isn't eaten, least of all its thin parts)
		float wide = max(w * out_, min(w, 0.6));
		float closer = 1.0 + clamp(wide / (max(d, 1e-4) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.375), 0.04, 0.3);   // (how much nearer the floor can be from one side of the line to the other, seen from 1.5 m up)
		for (int i = 0; i < (out_there ? 8 : 4); i++) {   // (out there twice as many ways: round a spark it would be a flower)
			vec2 o = WAYS[i] * one * wide;
			if (past_the_screen(SCREEN_UV - o) || past_the_screen(SCREEN_UV + o)) { continue; }
			float a = near_at(SCREEN_UV - o, INV_PROJECTION_MATRIX), b = near_at(SCREEN_UV + o, INV_PROJECTION_MATRIX);
#ifdef ALONE
			if (max(a, max(b, d)) <= INV_PROJECTION_MATRIX[3][3] * 1.0001) { continue; }   // (nobody here, nobody there: no line)
			nearest = max(nearest, max(a, b));
#endif
			vec4 sa = texture(normal_tex, SCREEN_UV - o), sb = texture(normal_tex, SCREEN_UV + o);
			float in_a, in_b;
			float ka = kind_heard(sa.xyz, sa.a, ax, town > 0.5, in_a), kb = kind_heard(sb.xyz, sb.a, ax, town > 0.5, in_b);
			// the line is its who is in front; side by side, the thing's and not the floor's under it
			int wa = whose(ka, sa.a, a), wb = whose(kb, sb.a, b), it = own_line;
			float front = d, most = d * (own_line < 3 ? closer : 1.0), fa = a * (wa < 3 ? closer : 1.0), fb = b * (wb < 3 ? closer : 1.0);
			if (fa > most) { most = fa; it = wa; front = a; }
			if (fb > most) { it = wb; front = b; }
			float thick = lines[it];
			if (thick < 1.0 ? out_ != thick : out_ < 1.0 || out_ > thick) { continue; }
			float black = min(w * thick / min(w, 1.2), 1.0);   // (thinner than a pixel: as wide as one, and paler)
			if (!blade && ((ka == KIND_GRASS && a > d) || (kb == KIND_GRASS && b > d))) { continue; }   // (a blade in front of it: no line round that)
			float step_ = (a + b - 2.0 * d) / max(d, 1e-4);
			if (out_there && (step_ < -0.06 ? it == 3 || it == own_line || front <= d : step_ > 0.06 && it < 3 && it == own_line && front <= d)) { continue; }   // (nor what stands before it or behind it)
			edge = max(edge, smoothstep(0.06, 0.12, abs(step_)) * black);
			if (!mine && ((ka > 4.5 && ka < 6.5 && a > d * 1.01) || (kb > 4.5 && kb < 6.5 && b > d * 1.01))) { round_it = max(round_it, black); }
			if (thick > 1.0 && (blade || mine) && it < 3 && it != own_line && front > d * 1.01) { round_it = max(round_it, min((thick - 1.0) * 3.0, 1.0)); }   // (what's thicker than drawn goes over the park's grass and leaves too)
			if (!mine && max(ka, kb) > 4.5) { continue; }
			if (out_there && it < 3 && it == own_line) { continue; }   // (the folds in it stay as thin as they are; a house's corners don't)
			float line = smoothstep(0.5, 0.8, length(sa.xyz - sb.xyz)) * smoothstep(0.012, 0.03, d);
			if (town > 0.5 && raw > 0.0 && max(max(sa.a, sb.a), nr.a) < 0.495) {
				line = max(line, paint_line(SCREEN_UV - o, SCREEN_UV + o, sa.a, sb.a, d));
				beside = max(beside, max(sa.a, sb.a));
			}
			edge = max(edge, line * black);
		}
	}
	if (d > 2.5 || d < 0.01) { inside = vec3(0.0); }   // (what's in your hands: its pale line would come and go in dashes)
	for (int i = 0; i < 4 && max(inside.r, max(inside.g, inside.b)) > 0.0; i++) {   // (a line of its own colour just inside the black one, always as wide: it still has a shape in the dark)
		vec2 o = (i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(0.0, 1.0) : i == 2 ? vec2(0.7, 0.7) : vec2(0.7, -0.7)) * one * w * (min(lines[own_line], 1.0) + 1.1);
		if (past_the_screen(SCREEN_UV - o) || past_the_screen(SCREEN_UV + o)) { continue; }
		float a = near_at(SCREEN_UV - o, INV_PROJECTION_MATRIX), b = near_at(SCREEN_UV + o, INV_PROJECTION_MATRIX);
		rim = max(rim, smoothstep(0.12, 0.25, (2.0 * d - a - b) / max(d, 1e-4)));
	}
	if (nr.a > 0.495 && nr.a < 0.535 && raw > 0.0) { edge = 0.0; }   // (its links are flat; the black is between them and round it)
	if (nr.a > 0.5 && nr.a < 0.77 && raw > 0.0 && d < 2.5) {   // (his red is never eaten by the lines round him, least of all from afar; not your hands: nearer than 40 cm)
		edge *= 1.0 - red_itself * mix(0.45, 1.0, smoothstep(0.25, 0.11, d));
	}
	if (mine) { edge *= drawn_in; }
	edge = max(blade ? 0.0 : edge, round_it);
	edge *= 1.0 - glows * (town > 0.5 ? smoothstep(beside * 0.84, beside * 0.95, nr.a) : 1.0);   // (never on what shines, only beside it: the mint edge of a ledge is a hair wide from far)
	to += inside * rim * (1.0 - red_itself) * (1.0 - edge) * smoothstep(0.01, 0.04, d);
	to = mix(to, ink, edge);
#ifdef ALONE
	ALBEDO = raw > 0.0 ? seen_colour(to, d) : edge > 0.01 ? seen_line(edge, nearest) : vec3(0.0);
#else
	ALBEDO = to;
#endif
}
