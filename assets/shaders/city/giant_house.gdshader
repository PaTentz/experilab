shader_type spatial;
// The building with one tenant: a door four floors high, a flap in it for the cat, and a window with the
// tenant's eye in it, which looks at you.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 tile_a : source_color = vec4(0.16, 0.32, 0.15, 1.0);
uniform vec4 tile_b : source_color = vec4(0.32, 0.40, 0.11, 1.0);
uniform vec4 door_paint : source_color = vec4(0.60, 0.27, 0.05, 1.0);
uniform int door_side = 0;     // which face has the door (0 east, 1 west, 2 south, 3 north)
uniform int eye_side = 2;      // which one has the eye
uniform float brightness : hint_range(0.0, 4.0) = 1.3;

varying vec3 mid_eye;   // where the eye is, seen from the camera

void vertex() {
	mid_eye = (MODELVIEW_MATRIX * vec4(VERTEX - TANGENT * UV.x - vec3(0.0, UV.y - 6.3, 0.0), 1.0)).xyz;
}

float tiles(vec2 p, out vec2 id) {   // big glazed bricks: how deep inside one
	vec2 s = p / vec2(2.4, 1.2);
	id.y = floor(s.y);
	s.x += 0.5 * mod(id.y, 2.0);
	id.x = floor(s.x);
	vec2 q = (fract(s) - 0.5) * vec2(2.4, 1.2);
	return -sd_box(q, vec2(1.17, 0.57), 0.14);
}

float door_high(vec2 p) {   // the door's panels, mouldings, knob, slot: how far they stand out
	vec2 q = vec2(abs(p.x) - 1.35, p.y);
	float h = 0.0;
	float big = min(sd_box(q - vec2(0.0, 8.5), vec2(0.95, 1.75), 0.1), sd_box(q - vec2(0.0, 5.05), vec2(0.95, 0.95), 0.1));
	h += 0.12 * smoothstep(0.02, -0.18, big) - 0.10 * smoothstep(0.12, 0.0, abs(big));
	float knob = length(p - vec2(2.25, 4.55));
	h += 0.35 * sqrt(max(0.0, 1.0 - knob * knob / 0.16));
	float slot = sd_box(p - vec2(0.0, 3.35), vec2(1.0, 0.24), 0.05);
	h += 0.07 * smoothstep(0.02, -0.04, slot) - 0.14 * smoothstep(0.02, -0.04, slot + 0.12);
	float flap = sd_arch(p - vec2(-0.2, 0.0), 1.15, 2.55);
	h += 0.08 * smoothstep(0.0, 0.05, 0.16 - abs(flap));
	return h;
}

void fragment() {
	int side = int(COLOR.g * 10.0 + 0.5);
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec2 id;
	float away = tiles(p, id);
	float own = h1(id + float(side) * 9.0);
	float grime = fbm(p * 0.9 + float(side) * 5.0);
	vec3 c = mix(tile_a.rgb, tile_b.rgb, smoothstep(0.2, 0.8, own)) * (0.55 + 0.75 * grime);
	c = mix(vec3(0.02, 0.025, 0.02), c, smoothstep(0.0, 0.05 + px, away));
	float e = max(px, 0.02);
	vec2 other;
	float tu = tiles(p + vec2(e, 0.0), other);
	float tv = tiles(p + vec2(0.0, e), other);
	vec3 n = tilted(NORMAL, TANGENT, BINORMAL, smoothstep(0.0, 0.22, away) * 0.10, smoothstep(0.0, 0.22, tu) * 0.10, smoothstep(0.0, 0.22, tv) * 0.10, e);
	float rough = 0.48 + 0.35 * grime;
	float metal = 0.0;
	vec3 shine = vec3(0.0);
	if (side < 4) {
		c *= 1.0 - 0.55 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.2, p.y * 0.13) + 4.0));   // what ran down it
	}

	if (side == door_side) {
		float hole = sd_box(p - vec2(0.0, 5.6), vec2(3.05, 5.6), 0.10);
		float trim = sd_box(p - vec2(0.0, 5.75), vec2(3.60, 5.95), 0.10);
		float t = in_it(trim, px);
		vec3 stone = vec3(0.30, 0.30, 0.22) * (0.6 + 0.6 * grime) * (0.65 + 0.35 * smoothstep(0.0, 0.15, hole) * smoothstep(0.0, 0.12, -trim));
		c = mix(c, stone, t);
		n = normalize(mix(n, NORMAL, t));
		if (hole < 0.0) {
			n = tilted(NORMAL, TANGENT, BINORMAL, door_high(p), door_high(p + vec2(e, 0.0)), door_high(p + vec2(0.0, e)), e);
			float grain = n2(vec2(p.x * 22.0 + 2.0 * n2(p * vec2(1.5, 0.5)), p.y * 0.8));
			c = door_paint.rgb * (0.55 + 0.35 * grain + 0.35 * grime);
			c = mix(c, vec3(0.10, 0.05, 0.02), smoothstep(0.60, 0.72, fbm(p * 1.3 + 8.0)) * 0.85);   // paint that came off
			c *= mix(0.35, 1.0, smoothstep(0.0, 0.25, -hole));
			rough = 0.45;
			float knob = length(p - vec2(2.25, 4.55)) - 0.40;
			float slot = sd_box(p - vec2(0.0, 3.35), vec2(1.0, 0.24), 0.05);
			float brass = max(in_it(knob, px), in_it(slot, px));
			c = mix(c, vec3(0.62, 0.40, 0.10) * (0.7 + 0.5 * grime), brass);
			metal = brass * 0.85;
			rough = mix(rough, 0.25, brass);
			c = mix(c, vec3(0.0), in_it(slot + 0.12, px));
			vec2 lq = p - vec2(0.25, 3.38);   // a letter that doesn't fit
			lq = vec2(lq.x * 0.98 + lq.y * 0.2, lq.y * 0.98 - lq.x * 0.2);
			float letter = sd_box(lq, vec2(0.42, 0.22), 0.01);
			c = mix(c, vec3(0.62, 0.58, 0.46) * (1.0 - 0.4 * in_it(abs(lq.y - 0.22 + abs(lq.x) * 0.5) - 0.012, px)), in_it(letter, px));
			float key = min(length(p - vec2(2.25, 3.75)) - 0.13, sd_box(p - vec2(2.25, 3.52), vec2(0.065, 0.20), 0.01));
			shine += vec3(0.75, 1.0, 0.30) * (in_it(key, px) * 2.2 + exp(-max(key, 0.0) * 9.0) * 0.12);
			// the flap, and who it's for
			float flap = sd_arch(p - vec2(-0.2, 0.0), 1.15, 2.55);
			float dark = in_it(flap, px);
			c = mix(c, vec3(0.008, 0.01, 0.008), dark);
			rough = mix(rough, 1.0, dark);
			metal *= 1.0 - dark;
			shine *= 1.0 - dark;
			vec2 cat = p - vec2(-0.2 + 0.25 * sin(TIME * 0.37), 1.35 + 0.08 * sin(TIME * 0.9));
			cat.x = abs(cat.x) - 0.34;
			float shut = smoothstep(0.975, 0.99, sin(TIME * 0.8 + 1.0));
			cat = vec2(cat.x * 0.94 - cat.y * 0.34, cat.y * 0.94 + cat.x * 0.34);
			float ball = length(cat * vec2(1.0, 1.35 + 12.0 * shut)) - 0.19;
			float slit = length(cat * vec2(5.5, 1.1)) - 0.17;
			shine += vec3(0.65, 1.0, 0.20) * in_it(ball, px) * (1.0 - in_it(slit, px)) * dark * 1.6;
		}
	} else if (side == eye_side) {
		vec2 q = p - vec2(0.0, 6.3);
		float w = sd_box(q, vec2(5.0, 3.1), 0.5);
		float frame = in_it(w - 0.42, px);
		c = mix(c, vec3(0.30, 0.30, 0.22) * (0.6 + 0.6 * grime) * (0.5 + 0.5 * smoothstep(0.0, 0.2, w)), frame);
		n = normalize(mix(n, NORMAL, frame));
		if (w < 0.0) {
			// the pupil goes to where you are
			vec3 to = normalize(-mid_eye);
			vec2 turn = vec2(dot(to, TANGENT), dot(to, BINORMAL));
			turn = turn * vec2(1.55, 1.15) + 0.06 * vec2(n2(vec2(TIME * 3.0, 1.0)) - 0.5, n2(vec2(TIME * 3.0, 9.0)) - 0.5);
			float trip = fract(TIME / 6.3);   // a blink
			float lid = max(1.0 - smoothstep(0.0, 0.018, trip), smoothstep(0.985, 1.0, trip));
			float up = mix(2.35, 0.02, lid) * (1.0 - 0.12 * sin(TIME * 0.4)) * (1.0 - pow(abs(q.x) / 4.3, 2.2));
			float eye = max(q.y - up, -q.y - up * 0.82);
			vec3 skin = vec3(0.25, 0.30, 0.13) * (0.45 + 0.6 * fbm(q * 1.6)) * (0.6 + 0.4 * sin(eye * 9.0) * exp(-max(eye, 0.0) * 1.6));
			skin *= mix(0.3, 1.0, smoothstep(0.0, 0.5, eye));
			vec3 ball = vec3(0.80, 0.76, 0.58) * (1.0 - 0.35 * smoothstep(1.6, 4.0, length(q)));
			float angle = atan(q.y, q.x);
			float from = length(q - turn);
			float red = smoothstep(0.10, 0.0, abs(n2(vec2(angle * 5.0 + 0.4 * n2(q * 2.0), length(q) * 0.8)) - 0.5)) * smoothstep(1.4, 3.6, length(q));
			ball = mix(ball, vec3(0.55, 0.10, 0.06), red * 0.7);
			float ray = n2(vec2(atan(q.y - turn.y, q.x - turn.x) * 12.0, from * 1.5));
			vec3 iris = mix(vec3(0.10, 0.35, 0.05), vec3(0.75, 0.80, 0.10), ray * smoothstep(1.55, 0.5, from));
			ball = mix(ball, iris, in_it(from - 1.50, max(px, 0.06)));
			ball = mix(ball, vec3(0.02, 0.05, 0.02), in_it(abs(from - 1.50) - 0.07, max(px, 0.05)) * 0.8);
			float pupil = length((q - turn) * vec2(1.0, 0.9)) - 0.62 - 0.07 * sin(TIME * 0.7);
			ball = mix(ball, vec3(0.0), in_it(pupil, max(px, 0.03)));
			ball += vec3(0.8, 0.95, 0.9) * in_it(length(q - turn - vec2(-0.55, 0.65)) - 0.22, max(px, 0.04));
			ball *= mix(0.30, 1.0, smoothstep(0.0, 0.7, -eye));
			vec3 inside = mix(skin, ball, in_it(eye, px));
			float curtains = in_it(3.75 + 0.18 * sin(q.y * 0.9) - abs(q.x), px);
			float folds = 0.5 + 0.5 * sin(q.x * 9.0 + 0.6 * sin(q.y));
			inside = mix(inside, vec3(0.60, 0.30, 0.04) * (0.30 + 0.7 * folds), curtains);
			float bar = in_it(min(abs(q.x - 2.2), abs(q.x + 2.2)) - 0.09, px);
			c = mix(inside * 0.30, vec3(0.20, 0.20, 0.15), bar);
			shine = inside * brightness * 0.50 * (1.0 - bar) * smoothstep(0.0, 0.25, -w);
			rough = 0.10;
			n = NORMAL;
		}
	} else if (side < 4) {   // the others: two windows with the light on
		vec2 q = vec2(abs(p.x) - 4.0, p.y - 2.2);
		float which = step(0.0, p.x);
		float w = sd_box(q - vec2(0.0, 3.6), vec2(2.5, 3.6), 0.3);
		c = mix(c, vec3(0.30, 0.30, 0.22) * (0.5 + 0.6 * grime), in_it(w - 0.32, px));
		if (w < 0.0) {
			vec3 room = curtain(vec2(p.x - sign(p.x) * 4.0, q.y), vec2(5.0, 7.2), vec3(0.62, 0.85, 0.12), 0.83 - 0.31 * which + 0.07 * float(side), TIME * 0.4, px);
			float bar = in_it(min(abs(q.x), abs(q.y - 4.6)) - 0.08, px);
			c = mix(vec3(0.02), vec3(0.2, 0.2, 0.15), bar);
			shine = room * brightness * 0.75 * (1.0 - bar);
			rough = 0.15;
			n = NORMAL;
		}
	} else {   // the roof: a doormat, for whoever comes that way
		float mat_at = sd_box(p, vec2(5.6, 3.4), 0.2);
		float m = in_it(mat_at, px);
		float hairs = n2(p * vec2(40.0, 14.0));
		vec3 coir = vec3(0.30, 0.19, 0.08) * (0.45 + 0.8 * mix(0.5, hairs, clamp(1.0 - px * 12.0, 0.0, 1.0)));
		coir = mix(coir, vec3(0.05, 0.09, 0.03), in_it(abs(mat_at + 0.45) - 0.10, px));
		c = mix(c, coir, m);
		rough = mix(rough, 1.0, m);
		n = normalize(mix(n, NORMAL, m));
	}
	float edge = side < 4 ? UV2.y - p.y : min(UV2.x * 0.5 - abs(p.x), UV2.y * 0.5 - abs(p.y));   // a lit line along its top
	shine += vec3(0.40, 0.90, 0.08) * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.25;
	EMISSION = shine;
}
