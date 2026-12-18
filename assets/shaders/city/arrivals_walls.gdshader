shader_type spatial;
// Arrivals: where everything lands that was ever flushed. North wall: the gates, somebody just coming out of most of
// them. South wall: who's waiting for them. Off it: passport control and the belt. One end: somebody very big who
// came to meet anyone at all. The other: a goldfish, some years later.
#include "res://assets/shaders/city/arrivals.gdshaderinc"

uniform vec4 low_tile : source_color = vec4(0.030, 0.095, 0.085, 1.0);
uniform vec4 high_tile : source_color = vec4(0.205, 0.195, 0.150, 1.0);
uniform vec4 iron : source_color = vec4(0.105, 0.085, 0.070, 1.0);

const float BAND = 1.25;      // dark tiles up to here: whoever fights in front of them shows
const vec2 MOUTH = vec2(2.75, 1.12);   // a gate's middle over the floor, and how wide (half)

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// a suitcase, 1 wide
void suitcase(inout vec3 c, vec2 p, vec3 tone, float soft) {
	float handle = abs(sd_box(p - vec2(0.0, 0.36), vec2(0.15, 0.10), 0.05)) - 0.025;
	c = mix(c, tone * 0.4, in_it(handle, soft));
	float d = sd_box(p, vec2(0.48, 0.32), 0.07);
	vec3 own = tone * (0.7 + 0.5 * smoothstep(-0.32, 0.32, p.y));
	own = mix(own, tone * 0.35, in_it(min(abs(abs(p.x) - 0.28) - 0.03, abs(d + 0.05) - 0.015), soft));
	own = mix(own, vec3(0.55, 0.50, 0.36), in_it(sd_box(p - vec2(0.05, 0.04), vec2(0.12, 0.08), 0.02), soft));   // stickers
	c = mix(c, own, in_it(d, soft));
}

// a goldfish going right, about 1 long, with a hat on
void goldfish(inout vec3 c, vec2 p, float t, float soft) {
	const vec3 GOLD = vec3(0.95, 0.36, 0.03);
	float wag = 0.10 * sin(t * 6.0);
	vec2 q = p - vec2(-0.42, wag * 0.4);
	float tail = max(abs(q.y - wag * q.x * -2.0) - 0.06 + q.x * 0.75, max(q.x, -q.x - 0.36 - 0.10 * cos(q.y * 14.0)));
	c = mix(c, GOLD * 0.75, in_it(tail, soft));
	c = mix(c, GOLD * 0.7, in_it(length((p - vec2(-0.05, 0.27)) * vec2(1.0, 1.7)) - 0.20, soft));   // the fin on top
	float body = length(p * vec2(0.82, 1.18)) - 0.36;
	vec3 own = GOLD * (0.65 + 0.6 * smoothstep(-0.30, 0.30, p.y));
	own *= 0.85 + 0.15 * step(0.0, sin(p.x * 34.0) * sin(p.y * 34.0 + 1.0)) ;
	c = mix(c, own, in_it(body, soft));
	c = mix(c, vec3(0.75, 0.72, 0.58), in_it(length(p - vec2(0.22, 0.09)) - 0.105, soft));
	c = mix(c, vec3(0.01), in_it(length(p - vec2(0.245, 0.09)) - 0.050, soft));
	c = mix(c, vec3(0.22, 0.04, 0.02), in_it(length((p - vec2(0.405, -0.07)) * vec2(1.3, 1.0)) - 0.035 - 0.02 * sin(t * 3.0), soft));
	vec2 h = p - vec2(0.10, 0.31);
	h = vec2(h.x * 0.98 + h.y * 0.17, h.y * 0.98 - h.x * 0.17);
	c = mix(c, vec3(0.035, 0.030, 0.035), in_it(min(sd_box(h, vec2(0.24, 0.025), 0.02), max(length(h * vec2(1.0, 0.95)) - 0.155, -h.y)), soft));
	float flap = 0.10 * sin(t * 2.0);
	c = mix(c, GOLD * 0.6, in_it(sd_line(p, vec2(0.02, -0.08), vec2(0.04, -0.32 + flap * 0.3)) - 0.05, soft));
}

// a crocodile going right, 1 long: it was small when it was flushed
void crocodile(inout vec3 c, vec2 p, float t, float soft) {
	const vec3 SKIN = vec3(0.12, 0.24, 0.05);
	float open = 0.06 + 0.05 * sin(t * 1.7);
	float d = sd_box(p - vec2(-0.18, 0.0), vec2(0.34, 0.15), 0.13);
	d = melt(d, sd_line(p, vec2(-0.40, 0.0), vec2(-0.85, 0.10 * sin(t * 2.0))) - 0.07, 0.10);
	float jaws = min(sd_line(p, vec2(0.05, 0.06), vec2(0.62, 0.10 + open)), sd_line(p, vec2(0.05, -0.05), vec2(0.58, -0.05 - open))) - 0.06;
	d = melt(d, jaws, 0.05);
	float bumps = length(vec2(mod(p.x, 0.12) - 0.06, p.y - 0.13)) - 0.045;
	d = min(d, max(bumps, abs(p.x + 0.22) - 0.30));
	c = mix(c, SKIN * (0.6 + 0.8 * smoothstep(-0.15, 0.18, p.y)), in_it(d, soft));
	float tooth = max(abs(fract(p.x / 0.09) - 0.5) * 0.09 - 0.022, abs(abs(p.y - 0.01) - 0.04 - open * 0.55) - 0.03);
	c = mix(c, vec3(0.60, 0.56, 0.42), in_it(max(tooth, abs(p.x - 0.38) - 0.20), soft));
	c = mix(c, vec3(0.02, 0.02, 0.025), in_it(sd_box(p - vec2(0.10, 0.17), vec2(0.13, 0.05), 0.03), soft));   // sunglasses
}

// which one's on the sign: 0 fish, 1 sock, 2 key, 3 tooth, 4 a ring
float wanted(vec2 p, int n) {
	if (n == 0) return min(length(p * vec2(0.75, 1.3)) - 0.22, max(abs(p.y) + p.x * 0.9 + 0.12, -p.x - 0.42));
	if (n == 1) return min(sd_box(p - vec2(-0.05, 0.10), vec2(0.10, 0.24), 0.04), sd_box(p - vec2(0.06, -0.16), vec2(0.21, 0.10), 0.09));
	if (n == 2) return min(abs(length(p - vec2(-0.18, 0.0)) - 0.12) - 0.04, min(sd_line(p, vec2(-0.06, 0.0), vec2(0.34, 0.0)), min(sd_line(p, vec2(0.32, 0.0), vec2(0.32, -0.12)), sd_line(p, vec2(0.20, 0.0), vec2(0.20, -0.10)))) - 0.035);
	if (n == 3) return max(melt(length(p - vec2(0.0, 0.10)) - 0.20, min(sd_line(p, vec2(-0.11, 0.05), vec2(-0.13, -0.24)), sd_line(p, vec2(0.11, 0.05), vec2(0.13, -0.24))) - 0.06, 0.06), -length(p - vec2(0.0, 0.34)) + 0.07);
	return min(abs(length(p - vec2(0.0, -0.06)) - 0.17) - 0.03, abs(p.x) + abs(p.y - 0.19) - 0.10);
}

void gates(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float i = floor(p.x / GATE + 0.5);
	vec2 m = vec2(p.x - i * GATE, p.y);
	float a = h1(vec2(i, 1.0));
	vec3 light = gate_light(i);
	vec2 q = m - vec2(0.0, MOUTH.x);
	float r = length(q);
	float d = r - MOUTH.y;
	// what runs out of it
	float run = abs(m.x + 0.05 * sin(p.y * 5.0 + TIME * 3.0)) - 0.20 - 0.05 * n2(vec2(p.y * 2.0 + TIME * 4.0, i));
	float wet = in_it(max(run, m.y - MOUTH.x), max(soft, 0.03));
	float streak = n2(vec2(m.x * 22.0, p.y * 1.6 + TIME * 5.0));
	c = mix(c, mix(vec3(0.02, 0.10, 0.10), vec3(0.16, 0.34, 0.30), streak * streak), wet * 0.8);
	// the rim, its bolts
	float grime = fbm(p * 2.0);
	float rim = abs(d - 0.13) - 0.17;
	c *= 1.0 - 0.45 * in_it(d - 0.42, 0.25);
	c = mix(c, iron.rgb * 1.7 * (0.5 + 0.8 * grime) * (0.5 + 1.2 * smoothstep(0.17, -0.05, abs(d - 0.10))), in_it(rim, soft));
	shine += light * 0.22 * in_it(abs(d - 0.02) - 0.025, soft);   // (its inner edge catches the light)
	float bolt = length(vec2(abs(fract(atan(q.y, q.x) / TAU * 12.0) - 0.5) * r * 0.5236, d - 0.17)) - 0.045;
	c = mix(c, iron.rgb * 4.0, in_it(bolt, soft) * clamp(1.3 - px * 14.0, 0.0, 1.0));
	// its number
	vec2 n = m - vec2(0.0, 4.50);
	float plate = sd_box(n, vec2(0.62, 0.27), 0.06);
	c = mix(c, vec3(0.012, 0.014, 0.016), in_it(plate, soft));
	int number = int(i) + 9;
	float lit = min(digit((n + vec2(0.22, 0.0)) / 0.20, number / 10), digit((n - vec2(0.22, 0.0)) / 0.20, number % 10)) * 0.20;
	shine += light * (0.9 * in_it(lit, soft) + 0.05 * in_it(plate, soft));
	shine += light * 0.07 * exp(-max(d, 0.0) * 1.6) * smoothstep(0.5 * GATE, 1.3, abs(m.x)) * step(0.30, d);
	if (d > 0.0) {
		return;
	}
	// into the pipe: where the look meets its side
	vec2 v = behind(into, 1.0);
	float aa = dot(v, v) + 1e-3;
	float bb = dot(q, v);
	float deep = (-bb + sqrt(max(bb * bb - aa * (dot(q, q) - MOUTH.y * MOUTH.y), 0.0))) / aa;
	vec3 seen = light * (0.11 + 0.10 * fract(deep / 0.7)) * exp(-deep * 0.16);
	seen += light * 0.75 * smoothstep(2.0, 9.0, deep);
	vec2 hit = q + v * deep;
	seen = mix(seen, vec3(0.03, 0.16, 0.15) + light * 0.14 * n2(vec2(hit.x * 6.0, deep * 2.0 + TIME * 4.0)), smoothstep(-0.60, -0.75, hit.y));
	// whoever's landing
	vec2 w = q + v * 0.45;
	float bob = 0.06 * sin(TIME * 1.4 + a * 40.0);
	float near = max(soft, 0.012);
	vec3 with = seen;
	if (a < 0.46) {
		float go = 0.16 * sin(TIME * 0.5 + a * 60.0);
		goldfish(with, (w - vec2(go, 0.10 + bob)) / 1.35, TIME + a * 9.0, near / 1.35);
		suitcase(with, (w - vec2(go + 0.08, -0.60 + bob)) / 0.62, PAINT[int(a * 10.9)] * 1.3, near / 0.62);
	} else if (a < 0.60) {
		crocodile(with, (w - vec2(-0.10, -0.05 + bob)) / 1.25, TIME + a * 9.0, near / 1.25);
		suitcase(with, (w - vec2(-0.30, -0.62 + bob * 0.5)) / 0.62, PAINT[1] * 1.2, near / 0.62);
	} else if (a < 0.76) {   // somebody who went after their ring
		vec2 s = w - vec2(0.0, -0.86);
		with *= 1.0 - 0.94 * in_it(somebody(s / 1.45, fract(a * 17.0), TIME * 0.35) * 1.45, near);
		suitcase(with, (w - vec2(0.55, -0.66)) / 0.50, PAINT[4] * 1.3, near / 0.50);
	} else {                 // only eyes, so far
		with = seen * 0.16;
		vec2 turn = clamp(-v * 0.10, vec2(-0.06), vec2(0.06));
		for (int k = 0; k < 4; k++) {
			float b = h1(vec2(i, float(k) + 5.0));
			vec2 e = w - vec2((float(k) - 1.5) * 0.46, 0.45 * (b - 0.5) + 0.08);
			float lid = mix(9.0, 1.0, step(0.05, abs(fract(TIME * 0.14 + b * 7.0) - 0.5)));
			float eye = length(vec2(abs(e.x) - 0.10, e.y * lid)) - 0.075;
			with = mix(with, vec3(0.75, 0.70, 0.22), in_it(eye, near));
			with = mix(with, vec3(0.01), in_it(length(vec2(abs(e.x) - 0.10, e.y) - turn * 0.6) - 0.030, near) * in_it(eye, near));
		}
	}
	float in_pipe = in_it(d, soft);
	shine = mix(shine, with * 0.95, in_pipe);
	c = mix(c, vec3(0.005), in_pipe);
}

void waiting(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float i = floor(p.x / GATE + 0.5);
	vec2 q = vec2(p.x - i * GATE, p.y - 2.55);
	float d = sd_box(q, vec2(2.08, 1.02), 0.16);
	c *= 1.0 - 0.4 * in_it(d - 0.20, 0.18);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	shine += vec3(0.75, 0.52, 0.22) * 0.05 * exp(-max(d, 0.0) * 2.0);
	if (d > 0.0) {
		return;
	}
	vec2 far = q + behind(into, 1.3);
	vec2 near = q + behind(into, 0.5);
	vec3 seen = vec3(0.62, 0.43, 0.17) * (0.30 + 0.45 * smoothstep(-1.0, 1.1, far.y));
	seen *= 0.86 + 0.14 * step(0.0, sin(far.x * 9.0));
	float clock = length(far - vec2(1.25 * (h1(vec2(i, 2.0)) - 0.5), 0.72)) - 0.17;
	seen = mix(seen, vec3(0.10, 0.07, 0.03), in_it(abs(clock) - 0.02, soft));
	float seats = min(abs(far.y + 0.62) - 0.05, max(abs(abs(mod(far.x, 0.8) - 0.4) - 0.28) - 0.03, far.y + 0.62));
	seen *= 1.0 - 0.6 * in_it(seats, soft);
	for (int k = 0; k < 3; k++) {
		float b = h1(vec2(i * 3.0 + float(k), 12.0 + step(p.x, 0.0)));
		if (b < 0.16) {
			continue;   // gone home
		}
		vec2 s = near - vec2((float(k) - 1.0) * 1.28 + 0.25 * (b - 0.5), -1.12);
		float tall = 1.10 + 0.28 * fract(b * 31.0);
		float who = somebody(s / tall, fract(b * 13.0), TIME * 0.22) * tall;
		seen = mix(seen, vec3(0.030, 0.020, 0.014), in_it(who, max(soft, 0.015)));
		if (b > 0.34) {   // their sign: who they came for
			vec2 g = s - vec2(0.04, tall * 0.60 + 0.03 * sin(TIME * 0.8 + b * 30.0));
			float tip = 0.10 * sin(b * 50.0);
			g += vec2(g.y, -g.x) * tip;
			float board = sd_box(g, vec2(0.36, 0.25), 0.02);
			seen = mix(seen, vec3(0.62, 0.57, 0.42), in_it(board, soft));
			seen = mix(seen, vec3(0.06, 0.04, 0.03), in_it(wanted(g / 0.62, int(fract(b * 57.0) * 4.99)) * 0.62, soft));
		}
	}
	// a reflection, so it's glass
	seen += vec3(0.05, 0.07, 0.06) * smoothstep(0.35, 0.0, abs(fract((q.x + q.y * 0.6 + behind(into, 0.3).x) * 0.23) - 0.5));
	float pane = in_it(d, soft);
	seen *= 1.0 - 0.8 * in_it(abs(abs(q.x) - 0.70) - 0.025, soft);
	shine = mix(shine, seen * vec3(0.62, 0.55, 0.46), pane);
	c = mix(c, vec3(0.005), pane);
}

// the belt, round and round. nobody has ever found theirs
void belt(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	vec2 q = vec2(p.x, p.y - 2.20);
	float d = sd_box(q, vec2(3.45, 0.95), 0.10);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	float stripes = step(0.5, fract((p.x + p.y) / 0.5));
	float edge = in_it(abs(p.y - 1.08) - 0.09, soft) * in_it(abs(p.x) - 3.5, soft);
	c = mix(c, mix(vec3(0.02), vec3(0.50, 0.30, 0.03), stripes), edge);
	if (d > 0.0) {
		return;
	}
	vec2 w = q + behind(into, 0.45);
	vec3 seen = vec3(0.10, 0.27, 0.27) * (0.25 + 0.5 * smoothstep(-0.9, 1.0, w.y));
	float roll = w.x - TIME * 0.7;
	float top = w.y + 0.62;
	seen = mix(seen, vec3(0.035, 0.037, 0.040) * (0.6 + 0.8 * step(0.08, fract(roll / 0.45))), in_it(top, soft));
	float i = floor(roll / 1.5);
	float a = h1(vec2(i, 31.0));
	vec2 b = vec2(roll - (i + 0.5) * 1.5, top);
	if (a < 0.58) {
		float big = 0.80 + 0.35 * fract(a * 9.0);
		suitcase(seen, (b - vec2(0.0, 0.32 * big)) / big, PAINT[int(fract(a * 17.0) * 4.99)] * 1.6 + 0.02, soft / big);
	} else if (a < 0.72) {    // somebody asleep. it's their third time round
		float body = melt(sd_box(b - vec2(-0.08, 0.14), vec2(0.42, 0.13), 0.12), length(b - vec2(0.45, 0.17)) - 0.14, 0.05);
		seen = mix(seen, vec3(0.28, 0.10, 0.20) * (0.8 + 0.4 * step(0.0, sin(b.x * 30.0))), in_it(body, soft));
		seen = mix(seen, vec3(0.24, 0.34, 0.16), in_it(length(b - vec2(0.45, 0.17)) - 0.13, soft));
	} else if (a < 0.86) {    // a coffin, on time
		float box = max(abs(b.y - 0.20) - 0.20, abs(b.x) - 0.62 + 0.35 * abs(b.x - 0.25) * step(0.25, b.x));
		seen = mix(seen, vec3(0.20, 0.105, 0.045) * (0.7 + 0.5 * n2(b * vec2(3.0, 30.0))), in_it(box, soft));
		seen = mix(seen, vec3(0.50, 0.34, 0.08), in_it(min(sd_line(b, vec2(0.16, 0.08), vec2(0.16, 0.32)), sd_line(b, vec2(0.06, 0.24), vec2(0.26, 0.24))) - 0.02, soft));
	} else {                  // a goldfish bowl, unattended
		float bowl = length(b - vec2(0.0, 0.34)) - 0.34;
		seen = mix(seen, vec3(0.06, 0.26, 0.34), in_it(bowl, soft) * 0.8);
		vec3 fish = seen;
		goldfish(fish, (b - vec2(0.0, 0.30)) / 0.42, TIME + a * 20.0, soft / 0.42);
		seen = mix(seen, fish, in_it(bowl, soft));
	}
	float flap = smoothstep(2.75, 2.80, abs(w.x));   // rubber strips at both ends
	seen = mix(seen, vec3(0.030, 0.034, 0.030) * (0.5 + step(0.12, fract((w.x + 0.03 * sin(TIME + w.y)) / 0.22))), flap * step(0.0, top));
	float pane = in_it(d, soft);
	shine = mix(shine, seen * 0.8, pane);
	c = mix(c, vec3(0.005), pane);
}

// passport control: a booth each side of the door
void booths(vec2 p, vec3 into, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.010);
	float side = sign(p.x);
	vec2 q = vec2(abs(p.x) - 3.25, p.y - 2.15);
	float d = sd_box(q, vec2(1.05, 0.95), 0.10);
	c = mix(c, iron.rgb * (0.6 + 0.8 * fbm(p * 2.0)), in_it(abs(d - 0.06) - 0.09, soft));
	c = mix(c, vec3(0.15, 0.085, 0.04), in_it(sd_box(q + vec2(0.0, 1.12), vec2(1.25, 0.10), 0.03), soft));
	if (d > 0.0) {
		return;
	}
	vec2 w = vec2((p.x - side * 3.25), q.y) + behind(into, 0.5);
	vec3 seen = vec3(0.16, 0.46, 0.50) * (0.35 + 0.5 * smoothstep(-0.8, 1.0, w.y));
	vec2 s = w - vec2(0.0, -0.95);
	float stamp = abs(fract(TIME * 0.45 + side * 0.2) * 2.0 - 1.0);
	float who = melt(sd_box(s - vec2(0.0, 0.40), vec2(0.42, 0.48), 0.25), length(s - vec2(0.0, 1.10)) - 0.27, 0.05);
	who = melt(who, sd_line(s, vec2(0.30, 0.65), vec2(0.62, 0.28 + 0.45 * stamp * stamp)) - 0.07, 0.06);
	vec3 skin = side > 0.0 ? vec3(0.23, 0.36, 0.14) : vec3(0.36, 0.17, 0.27);
	seen = mix(seen, skin * 0.8, in_it(who, soft));
	seen = mix(seen, vec3(0.03, 0.05, 0.11), in_it(max(who, s.y - 0.80), soft));
	seen = mix(seen, vec3(0.03, 0.05, 0.11), in_it(min(sd_box(s - vec2(0.0, 1.33), vec2(0.34, 0.11), 0.05), sd_box(s - vec2(0.0, 1.22), vec2(0.38, 0.03), 0.02)), soft));
	seen = mix(seen, vec3(0.60, 0.40, 0.08), in_it(length(s - vec2(0.0, 1.33)) - 0.05, soft));
	vec2 turn = clamp(-into.xy / into.z * 0.05, vec2(-0.05), vec2(0.05));
	for (int k = 0; k < 3; k++) {   // three eyes: one for the picture, one for you, one for the clock
		vec2 e = s - vec2((float(k) - 1.0) * 0.16, 1.09 + (k == 1 ? 0.04 : 0.0));
		seen = mix(seen, vec3(0.75, 0.70, 0.45), in_it(length(e) - 0.065, soft));
		seen = mix(seen, vec3(0.01), in_it(length(e - turn) - 0.03, soft));
	}
	seen = mix(seen, vec3(0.02), in_it(sd_line(s, vec2(-0.10, 0.94), vec2(0.10, 0.94)) - 0.012, soft));
	seen = mix(seen, vec3(0.12, 0.07, 0.035), in_it(s.y - 0.20, soft));
	seen *= 1.0 - 0.75 * in_it(abs(p.x - side * 3.25) - 0.02, soft) * step(0.45, q.y);
	float pane = in_it(d, soft);
	shine = mix(shine, seen * 0.85, pane);
	c = mix(c, vec3(0.005), pane);
}

// west: it came to meet anyone. it isn't picky
void big_one(vec2 q, vec2 turn, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.012);
	float breath = 0.03 * sin(TIME * 0.9);
	vec3 skin = vec3(0.075, 0.150, 0.085) * (0.5 + 0.8 * fbm(q * 2.3));
	skin *= 0.55 + 0.6 * smoothstep(-2.0, 1.8, q.y);
	vec3 own = skin;
	vec2 m = vec2(abs(q.x), q.y);
	for (int k = 0; k < 3; k++) {
		vec2 e = q - vec2((float(k) - 1.0) * 1.06, 1.12 + (k == 1 ? 0.30 : 0.0) + breath);
		float r = k == 1 ? 0.50 : 0.38;
		float lid = mix(0.12, 1.0, step(0.035, abs(fract(TIME * 0.09 + float(k) * 0.03) - 0.5)));
		own *= 1.0 - 0.45 * in_it(length(e) - r - 0.06, 0.12);
		float eye = length(vec2(e.x, e.y / lid)) - r;
		own = mix(own, vec3(0.78, 0.70, 0.30) * (0.65 + 0.45 * smoothstep(r, 0.0, length(e))), in_it(eye, soft));
		own = mix(own, vec3(0.01), in_it(max(length((e - turn * r * 0.45) * vec2(1.9, 1.0)) - r * 0.52, eye), soft));
	}
	float curve = q.y + 0.42 - 0.17 * q.x * q.x - breath;   // the smile
	float mouth = max(abs(curve) - 0.52 * sqrt(max(1.0 - q.x * q.x / 2.9, 0.0)), abs(q.x) - 1.68);
	own = mix(own, vec3(0.045, 0.006, 0.014), in_it(mouth, soft));
	float i = floor(q.x / 0.27);
	float x = (fract(q.x / 0.27) - 0.5) * 0.27;
	float long = 0.36 + 0.14 * h1(vec2(i, 2.0));
	float up = max(abs(x) * 2.6 - (curve - 0.52 + long) * 0.9, 0.5 * abs(x) - 0.07);
	float low = max(abs(x) * 2.6 - (long - 0.52 - curve) * 0.9, 0.5 * abs(x) - 0.07);
	float teeth = min(up, low) * 0.4;
	own = mix(own, vec3(0.62, 0.55, 0.36) * (0.55 + 0.5 * smoothstep(0.1, 0.5, abs(curve))), in_it(max(teeth, mouth), soft));
	// its fingers, round the sign
	for (int k = 0; k < 3; k++) {
		float f = sd_line(m, vec2(1.42, -1.42 - float(k) * 0.20), vec2(1.02, -1.40 - float(k) * 0.20)) - 0.095;
		own = mix(own, skin * 2.1, in_it(f, soft));
		own = mix(own, vec3(0.40, 0.36, 0.22), in_it(length((m - vec2(1.00, -1.38 - float(k) * 0.20)) * vec2(1.0, 1.5)) - 0.055, soft));
	}
	c = own;
	shine = own * 0.75;
}

// east: you were six. it wasn't dead
void grown(vec2 q, vec2 turn, float px, inout vec3 c, inout vec3 shine) {
	float soft = max(px, 0.012);
	vec3 water = vec3(0.02, 0.15, 0.17) * (0.6 + 0.7 * fbm(q * 1.2 + vec2(TIME * 0.1, TIME * 0.3)));
	vec3 own = water;
	vec2 m = vec2(abs(q.x), q.y);
	float fins = length((m - vec2(1.75, -0.55 + 0.10 * sin(TIME * 1.2))) * vec2(0.8, 1.5)) - 0.50;
	own = mix(own, vec3(0.55, 0.17, 0.02) * (0.7 + 0.3 * sin(atan(m.y + 0.5, 1.4 - m.x) * 22.0)), in_it(fins, soft));
	float body = length((q - vec2(0.0, -0.05)) * vec2(1.06, 0.98)) - 1.75;
	vec2 cell = vec2(q.x / 0.42 + 0.5 * mod(floor(q.y / 0.30), 2.0), q.y / 0.30);
	float scale = abs(length((fract(cell) - vec2(0.5, 0.95)) * vec2(0.42, 0.40)) - 0.24) - 0.012;
	vec3 gold = vec3(0.88, 0.31, 0.03) * (0.40 + 0.65 * smoothstep(-1.8, 1.4, q.y)) * (0.85 + 0.3 * fbm(q * 2.0));
	gold *= 1.0 - 0.35 * in_it(scale, soft) * smoothstep(0.4, 1.5, length(q));
	own = mix(own, gold, in_it(body, soft));
	vec2 e = m - vec2(0.98, 0.50);
	own *= 1.0 - 0.4 * in_it(length(e) - 0.66, 0.12);
	own = mix(own, vec3(0.80, 0.74, 0.52), in_it(length(e) - 0.60, soft));
	vec2 look = vec2(turn.x * sign(q.x), turn.y);
	own = mix(own, vec3(0.42, 0.18, 0.02), in_it(length(e - look * 0.24) - 0.36, soft));
	own = mix(own, vec3(0.008), in_it(length(e - look * 0.28) - 0.25, soft));
	float o = 0.13 + 0.13 * (0.5 + 0.5 * sin(TIME * 1.1));   // it's saying something
	vec2 k = q - vec2(0.0, -0.72);
	float lips = length(k * vec2(0.85, 1.0)) - o;
	own = mix(own, vec3(0.80, 0.30, 0.10), in_it(lips - 0.15, soft));
	own = mix(own, vec3(0.06, 0.012, 0.01), in_it(lips, soft));
	vec2 b = vec2(q.x - 1.25 * sin(floor(q.y * 0.4) * 3.0), mod(q.y - TIME * 0.7, 1.6) - 0.8);   // bubbles
	own += vec3(0.10, 0.28, 0.28) * in_it(abs(length(b) - 0.10) - 0.012, soft);
	c = own * 0.6;
	shine = own * 0.75;
}

void fragment() {
	vec3 c = vec3(0.02);
	vec3 shine = vec3(0.0);
	if (abs(out_of.y) < 0.5) {
		vec3 along = cross(vec3(0.0, 1.0, 0.0), out_of);
		vec2 p = vec2(dot(at, along), at.y - FLOOR);
		float px = max(length(dFdx(at)), length(dFdy(at))) * 0.75;
		float soft = max(px, 0.010);
		vec3 look = normalize(-VIEW);
		vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
		float grime = fbm(p * 0.8 + out_of.xz * 9.0);
		c = p.y < BAND ? tiles(p, vec2(0.5, 0.25), low_tile.rgb, px) : tiles(p, vec2(0.25, 0.25), high_tile.rgb, px);
		c *= 0.45 + 0.85 * grime;
		c *= 1.0 - 0.5 * smoothstep(0.55, 0.75, fbm(vec2(p.x * 2.2, p.y * 0.35) + 4.0));   // it ran down the wall for years
		c = mix(c, vec3(0.42, 0.21, 0.025) * (0.6 + 0.6 * grime), in_it(abs(p.y - BAND) - 0.05, soft));
		c *= 0.35 + 0.65 * smoothstep(0.0, 0.5, p.y);
		float mid = 0.5 * (LANE.x + LANE.y);
		if (abs(out_of.x) > 0.5) {
			if (abs(at.x) > END - 0.5) {
				vec2 q = vec2(p.x - mid * sign(along.z), p.y - 2.5);
				vec3 from = CAMERA_POSITION_WORLD - vec3(at.x, FLOOR + 3.4, mid);
				vec2 turn = vec2(dot(from, along), from.y) / (length(from) * 0.6 + 1.0);
				turn /= max(length(turn), 1.0);
				if (at.x < 0.0) {
					big_one(q, turn, px, c, shine);
				} else {
					grown(q, turn, px, c, shine);
				}
				float rim = sd_box(q, vec2(2.0, 2.5), 0.9);   // the pipe it's in
				float edge = in_it(-rim - 0.12, soft);
				c = mix(c, iron.rgb * (0.4 + 0.7 * grime), edge);
				shine *= 1.0 - edge;
			} else {
				belt(vec2(p.x - 69.0 * sign(along.z), p.y), into, px, c, shine);
			}
		} else if (out_of.z > 0.0) {
			gates(p, into, px, c, shine);
		} else if (at.z < LANE.y + 1.0) {
			waiting(p, into, px, c, shine);
		} else {
			booths(p, into, px, c, shine);
		}
		c *= 1.0 - 0.5 * smoothstep(4.6, 5.0, p.y);
	}
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.15;
	EMISSION = shine + c * 0.12;
}
