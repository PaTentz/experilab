shader_type spatial;
// The city's south wall as the park sees it: an old garden wall in the sun, ivy and roses up it, and the small round
// windows of whoever lives in there. Nothing of the city on this side: the park doesn't know, or doesn't want to.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 stone : source_color = vec4(0.98, 0.80, 0.54, 1.0);
uniform vec4 leaf : source_color = vec4(0.17, 0.52, 0.10, 1.0);
uniform vec2 gate = vec2(10.0, 9.0);   // the way through, at x = 0: half as wide, how high
uniform float tall = 12.0;

const float ROOM = 9.0;    // a window every so many metres
const vec3 ROSES[4] = {vec3(0.95, 0.35, 0.55), vec3(0.95, 0.90, 0.80), vec3(0.98, 0.70, 0.12), vec3(0.70, 0.36, 0.85)};

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// a window's middle, seen from p
vec2 to_window(vec2 p, out float which) {
	float x = abs(p.x) - 15.0;
	float i = clamp(floor(x / ROOM + 0.5), 0.0, 2.0);
	which = h1(vec2(i, p.x > 0.0 ? 4.0 : 9.0));
	return vec2((x - i * ROOM) * sign(p.x), p.y - 7.9 - 0.9 * which) / 1.4;   // (drawn 1.4 times as big as its numbers)
}

// how thick the ivy is there: all of it at the foot, fingers of it up to the top, none on windows or the gate's frame
float ivy(vec2 p) {
	float up = 5.2 + 7.0 * smoothstep(0.35, 0.75, n2(vec2(p.x * 0.28, 3.0))) + 1.6 * (n2(vec2(p.x * 1.3, 8.0)) - 0.5);
	float thick = smoothstep(up + 0.8, up - 1.6, p.y) * smoothstep(0.20, 0.50, fbm(p * 0.55) + 0.12 * (6.0 - p.y));
	float which;
	vec2 w = to_window(p, which);
	thick *= smoothstep(0.95, 1.35, length(w * vec2(1.0, w.y < 0.0 ? 0.75 : 1.0)));
	return thick * smoothstep(0.35, 0.95, sd_box(p, gate, 0.0));
}

void fragment() {
	vec3 c = stone.rgb * 0.8;
	vec3 shine = vec3(0.0);
	if (out_of.z > 0.5) {
		vec2 p = at.xy;
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float soft = max(px, 0.012);
		// uneven stones, some warmer, some mossy
		float row = floor(p.y / 0.5);
		float wide = 0.9 + 0.35 * h1(vec2(row, 2.0));
		vec2 cell = vec2(p.x / wide + 0.5 * mod(row, 2.0) + 0.2 * h1(vec2(row, 6.0)), p.y / 0.5);
		float a = h1(floor(cell));
		float block = sd_box((fract(cell) - 0.5) * vec2(wide, 0.5), vec2(0.5 * wide, 0.25) - 0.025, 0.08);
		vec3 own = stone.rgb * (0.80 + 0.34 * a) * mix(vec3(1.0), vec3(1.05, 0.86, 0.72), step(0.72, fract(a * 7.0)));
		own *= 0.86 + 0.28 * fbm(p * 2.2 + a * 20.0);
		own *= 1.0 + 0.16 * smoothstep(-0.10, 0.0, block) * sign(fract(cell.y) - 0.5);   // rounded: light from above
		c = mix(stone.rgb * 0.42, own, in_it(block, soft));
		c = mix(c, vec3(0.26, 0.38, 0.12), 0.35 * smoothstep(0.55, 0.75, fbm(p * 0.7 + 11.0)));
		// capstones along the top, big stones round the way through
		float cap = p.y - (tall - 0.45);
		float long = abs(fract(p.x / 1.6) - 0.5) * 1.6;
		if (cap > 0.0) {
			c = stone.rgb * (0.92 + 0.22 * h1(vec2(floor(p.x / 1.6), 5.0))) * (0.75 + 0.6 * cap) * mix(0.5, 1.0, in_it(long - 0.775, soft));
		}
		c *= 1.0 - 0.35 * smoothstep(-0.35, 0.0, cap) * step(cap, 0.0);
		float frame = sd_box(p, gate, 0.0);
		float along = p.y > gate.y ? p.x : p.y + 0.5;
		float joint = abs(fract(along / 1.25 + 0.5) - 0.5) * 1.25;
		vec3 big = stone.rgb * (1.0 + 0.16 * h1(vec2(floor(along / 1.25 + 0.5), p.x > 0.0 ? 1.0 : 2.0))) * mix(0.5, 1.0, in_it(0.025 - joint, soft));
		c = mix(c, big, in_it(abs(frame - 0.28) - 0.28, soft));
		c *= 1.0 - 0.4 * in_it(abs(frame - 0.59) - 0.03, max(soft, 0.04));
		// a window: a stone ring, a lamp behind it, a cross, curtains, sometimes a hat going by; flowers under it
		float which;
		vec2 w = to_window(p, which);
		float r = length(w);
		c = mix(c, stone.rgb * 1.12 * mix(0.6, 1.0, in_it(0.03 - abs(fract(atan(w.y, w.x) / TAU * 10.0) - 0.5) * r * 0.628, soft)), in_it(abs(r - 0.72) - 0.14, soft));
		vec3 room = vec3(1.0, 0.62, 0.22) * (0.55 + 0.35 * smoothstep(0.6, -0.2, r));
		float go = sin(TIME * 0.35 + which * 50.0) * 1.6;
		vec2 m = w - vec2(go, -0.30 + 0.025 * abs(sin(TIME * 2.2 + which * 9.0)));
		float who = min(length(m) - 0.16, sd_box(m + vec2(0.0, 0.42), vec2(0.24, 0.30), 0.12));
		who = min(who, min(sd_box(m - vec2(0.0, 0.13), vec2(0.21, 0.022), 0.02), sd_box(m - vec2(0.0, 0.26), vec2(0.12, 0.13), 0.02)));
		room = mix(room, vec3(0.10, 0.055, 0.02), in_it(who, soft));
		float cloth = abs(w.x) - 0.30 - 0.22 * smoothstep(0.35, -0.5, w.y);
		room = mix(room, vec3(0.62, 0.16, 0.30) * (0.75 + 0.3 * sin(w.x * 45.0)), in_it(-cloth, soft));
		float bars = min(abs(w.x), abs(w.y)) - 0.030;
		float pane = in_it(r - 0.58, soft);
		float glass = pane * (1.0 - in_it(bars, soft));
		c = mix(c, vec3(0.30, 0.16, 0.07), pane);
		c = mix(c, vec3(0.02), glass);
		shine = room * 0.75 * glass;
		float tray = sd_box(w + vec2(0.0, 0.98), vec2(0.72, 0.13), 0.03);
		c = mix(c, vec3(0.36, 0.17, 0.07) * (0.8 + 0.3 * step(0.0, w.y + 0.98)), in_it(tray, soft));
		// leaves, three deep, the ones on top lighter; roses on them
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float size = 0.40 - 0.05 * fk;
			vec2 q = p / size + vec2(fk * 0.37, fk * 0.61);
			vec2 id = floor(q);
			vec2 rnd = h2(id + fk * 31.0);
			vec2 f = (fract(q) - 0.5 - 0.50 * (rnd - 0.5)) * size;
			float tilt = (rnd.x - 0.5) * 2.4 + 0.10 * sin(TIME * 1.1 + rnd.y * 30.0 + p.x * 0.4);
			f = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * f;
			f.y += 0.03;
			float d = length(vec2(abs(f.x) * 1.05, f.y - 0.55 * abs(f.x) + 0.02)) - size * (0.36 + 0.16 * rnd.y);
			float there = step(rnd.y * 0.86 + 0.07 + 0.10 * fk, ivy((id + 0.5 - vec2(fk * 0.37, fk * 0.61)) * size));
			vec3 green = leaf.rgb * (0.55 + 0.42 * fk) * (0.75 + 0.5 * rnd.x) * (0.85 + 1.2 * clamp(f.y + 0.08, 0.0, 0.25));
			green *= 1.0 + 0.35 * in_it(abs(f.x) - 0.010, soft) * clamp(1.0 - px * 25.0, 0.0, 1.0);
			float on = in_it(d, soft) * there;
			c = mix(c, green, on);
			shine *= 1.0 - on;
		}
		vec2 q = p / 1.15;
		vec2 id = floor(q);
		vec2 rnd = h2(id + 70.0);
		vec2 f = (fract(q) - 0.5 - 0.55 * (rnd - 0.5)) * 1.15;
		bool box = abs(w.x) < 0.75 && abs(w.y + 0.76) < 0.17;
		float rose_there = step(0.45, ivy((id + 0.5 + 0.55 * (rnd - 0.5)) * 1.15)) * step(0.42, fract(rnd.x * 9.0));
		float big_by = 0.21 + 0.11 * rnd.y;
		vec3 tone = ROSES[int(fract(rnd.y * 13.0) * 3.99)];
		if (box) {   // the window's own
			float n = floor(w.x / 0.25 + 0.5);
			f = vec2(w.x - n * 0.25, w.y + 0.78 - 0.04 * h1(vec2(n, which))) * 1.4;
			rose_there = 1.0;
			big_by = 0.17;
			tone = ROSES[int(h1(vec2(n, which * 9.0)) * 3.99)];
		}
		float turn = atan(f.y, f.x) + rnd.x * 6.0;
		float bloom = length(f) - big_by * (0.84 + 0.16 * cos(turn * 5.0));
		vec3 petal = tone * (0.68 + 0.5 * smoothstep(0.0, big_by, length(f))) * (0.92 + 0.10 * smoothstep(-0.1, 0.1, f.y));
		petal = mix(petal, tone * 0.55, in_it(abs(length(f) - big_by * 0.45) - 0.012, soft) * clamp(1.0 - px * 25.0, 0.0, 1.0));
		petal = mix(petal, vec3(0.95, 0.72, 0.15), in_it(length(f) - big_by * 0.22, soft));
		float blooms = in_it(bloom, soft) * rose_there;
		c = mix(c, petal, blooms);
		shine *= 1.0 - blooms;
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	EMISSION = shine;
}
