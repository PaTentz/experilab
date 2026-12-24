shader_type spatial;
// The Welcome Committee: the spire, a stack of faces with their tongues out. The tongues are the ledges (tongue.gdshader):
// each side has three, 10 m apart, and every face has its mouth at one. They look at you; stand on a tongue and
// its owner stares. Where a side has no room for a whole face, one looks out over the collar.
#include "res://assets/shaders/city/city.gdshaderinc"

global uniform vec3 camera_to_you;   // (third person: from the camera behind you to your own eyes; else nothing)
uniform float glow : hint_range(0.0, 1.0) = 0.24;   // how much they can be seen by themselves, at night

const float FIRST[4] = {4.6, 9.6, 2.1, 7.1};        // each side's lowest tongue, metres above the tower's foot (+x, -x, +z, -z)
const float FOOT = 7.2;                             // the tower's foot, metres above the street
const vec3 EDGE = vec3(0.04, 0.90, 0.50);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 skin_of(int i) {
	i = i % 6;
	return i == 0 ? vec3(0.38, 0.50, 0.11) : (i == 1 ? vec3(0.62, 0.27, 0.31) : (i == 2 ? vec3(0.13, 0.43, 0.43)
		: (i == 3 ? vec3(0.66, 0.36, 0.10) : (i == 4 ? vec3(0.19, 0.31, 0.56) : vec3(0.55, 0.47, 0.25)))));
}

vec3 hair_of(float b) {
	return b < 0.3 ? vec3(0.50, 0.17, 0.03) : (b < 0.6 ? vec3(0.045, 0.035, 0.045) : (b < 0.8 ? vec3(0.04, 0.34, 0.30) : vec3(0.42, 0.38, 0.30)));
}

void fragment() {
	vec2 p = UV;
	int side = int(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.02);
	vec3 c;
	vec3 shine = vec3(0.0);
	if (side > 3) {   // the top: somebody's head, with what's left of the hair combed over
		c = skin_of(3) * (0.6 + 0.5 * fbm(p * 1.3));
		float comb = abs(fract((p.y + 0.5 * sin(p.x * 0.7)) / 0.42) - 0.5) * 0.42 - 0.05;
		c = mix(c, hair_of(0.1), in_it(max(comb, abs(p.x + 0.4 * sin(p.y * 3.0)) - 2.5), px));
		c = mix(c, c * 0.5, in_it(length(p - vec2(1.4, -1.6)) - 0.22, 0.1));
		vec2 e = UV2 * 0.5 - abs(p);
		shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1 + c * glow;
	} else {
		float tall = UV2.y;
		float k = floor((p.y - FIRST[side] + 3.0) / 10.0);
		float mouth_at = FIRST[side] + k * 10.0;
		float y = p.y - mouth_at;                        // 0 = its tongue's underside; -3 its chin, 7 its forehead
		float room = clamp(tall - mouth_at, 2.5, 7.0);          // (the last one is squashed under the top)
		bool tongue = k > -0.5 && k < 2.5;
		int who = side * 3 + int(k) + 3;
		float a = h1(vec2(float(who), 3.0));
		float b = h1(vec2(float(who), 17.0));
		float e = h1(vec2(float(who), 41.0));
		vec3 n = side == 0 ? vec3(1, 0, 0) : (side == 1 ? vec3(-1, 0, 0) : (side == 2 ? vec3(0, 0, 1) : vec3(0, 0, -1)));
		vec3 u = cross(vec3(0, 1, 0), n);
		vec3 eye = CAMERA_POSITION_WORLD + camera_to_you;
		float above = eye.y - FOOT - mouth_at - 0.4;
		float stood = tongue && abs(dot(eye, u)) < 2.9 && dot(eye, n) > 2.8 && dot(eye, n) < 6.6 ? step(0.0, above) * step(above, 3.4) : 0.0;
		y += stood * 0.04 * sin(TIME * 31.0) * step(0.5, y);
		float x = p.x;

		// the skin: round, creased where the next one sits on top
		vec3 skin = skin_of(who * 5 + side);
		c = skin * (0.62 + 0.55 * fbm(vec2(x, y) * 1.1 + a * 40.0));
		float wart = length(fract(vec2(x, p.y) * 0.8 + a) - 0.5) - 0.10 * step(0.72, h1(floor(vec2(x, p.y) * 0.8 + a)));
		c *= 1.0 - 0.35 * in_it(wart, 0.08) * step(0.4, b);
		float round_by = pow(abs(x) / 3.0, 3.0);
		c *= (1.0 - 0.72 * round_by) * mix(0.30, 1.0, smoothstep(-3.0, -2.1, y)) * mix(0.40, 1.0, smoothstep(0.0, 0.9, max(room, tall - mouth_at) - y));
		c *= 0.82 + 0.38 * smoothstep(-2.0, room, y);
		c = mix(c, skin * vec3(1.25, 0.75, 0.70), 0.45 * (1.0 - smoothstep(0.2, 0.9, length(vec2(abs(x) - 2.3, y - 2.0)))));   // cheeks

		// eyes
		float small = clamp(room / 7.0, 0.0, 1.0);
		float many = room < 5.0 ? 1.0 : 1.0 + floor(e * 2.99);
		float big = (many < 1.5 ? 1.35 : (many < 2.5 ? 1.02 : 0.74)) * small;
		float eyes_y = room * 0.66 + (7.0 - room) * 0.10;
		float blink = step(0.975, sin(TIME * (0.7 + 0.5 * b) + a * 70.0)) * (1.0 - stood);
		float lid = mix(0.15 + 0.50 * fract(a * 7.0), 0.02, stood);
		lid = mix(lid, 1.0, blink);
		float brow = 10.0;
		float frames = 10.0;
		for (int i = 0; i < int(many); i++) {
			vec2 m = vec2((float(i) - (many - 1.0) * 0.5) * big * 2.22, eyes_y + (many > 2.5 && i == 1 ? 0.35 : 0.0));
			vec2 q = vec2(x, y) - m;
			float ball = length(q) - big;
			c *= 1.0 - 0.40 * in_it(abs(length(q + vec2(0.0, big * 0.25)) - big * 1.12) - 0.05, 0.12) * step(q.y, 0.0);   // bags under it
			c *= 1.0 - 0.45 * in_it(ball - 0.10, 0.22);
			vec3 to_you = normalize(eye - (at + u * (m.x - x) + vec3(0.0, m.y - y, 0.0)));
			vec2 turn = vec2(dot(to_you, u), to_you.y) * big * 0.48;
			vec3 white = vec3(0.72, 0.64, 0.43) * (1.0 - 0.45 * smoothstep(0.4, 1.0, length(q) / big));
			float vein = abs(sin(atan(q.y, q.x) * 7.0 + 2.0 * n2(q * 4.0))) * length(q) - 0.05;
			white = mix(white, vec3(0.55, 0.20, 0.12), in_it(vein, 0.05) * smoothstep(0.55, 1.0, length(q) / big) * 0.5);
			float iris = length(q - turn) - big * 0.44;
			vec3 hue = b < 0.4 ? vec3(0.85, 0.42, 0.04) : (b < 0.7 ? vec3(0.05, 0.50, 0.40) : vec3(0.50, 0.58, 0.06));
			white = mix(white, hue * (0.6 + 0.5 * n2(vec2(atan(q.y - turn.y, q.x - turn.x) * 9.0, 1.0))), in_it(iris, soft));
			white = mix(white, vec3(0.006), in_it(length((q - turn) * vec2(fract(a * 3.0) < 0.4 ? 2.4 : 1.0, 1.0)) - big * mix(0.22, 0.14, stood), soft));
			float closed = big * (1.0 - 2.0 * lid) - q.y + 0.10 * big * cos(q.x / big * 1.5);    // below 0 = under the lid
			vec3 lid_c = skin * (0.55 + 0.25 * q.y / big);
			lid_c = mix(lid_c, skin * 0.15, in_it(abs(closed) - 0.045, soft));
			float covered = in_it(closed, soft);
			float in_eye = in_it(ball, soft);
			c = mix(c, mix(white, lid_c, covered), in_eye);
			shine += white * 0.28 * in_eye * (1.0 - covered);
			float tip = (float(i) - (many - 1.0) * 0.5) * (a - 0.3) * 0.5 + 0.25 * stood;
			brow = min(brow, sd_line(q, vec2(-big * 0.8, big * 1.30 + tip * 0.5), vec2(big * 0.8, big * 1.30 - tip * 0.5)) - 0.15 * small);
			frames = min(frames, abs(length(q) - big * 1.12) - 0.08);
		}
		vec3 hair = hair_of(b);
		float strands = 0.55 + 0.6 * n2(vec2(x * 16.0 + 2.0 * sin(y * 2.0), y * 1.5));
		c = mix(c, hair * strands, in_it(brow - 0.05 * n2(vec2(x * 14.0, 1.0)), soft) * step(0.25, e));
		if (who == 7 || who == 10) {   // glasses, for looking down on you
			frames = min(frames, max(abs(y - eyes_y) - 0.06, max(big * 1.1 * many - abs(x), abs(x) - 3.0)));
			c = mix(c, vec3(0.03), in_it(frames, soft));
			shine *= 1.0 - in_it(frames, soft);
		}

		// the nose
		float nose_y = room * 0.40 + 0.15;
		vec2 q = vec2(x - 0.2 * (a - 0.5), y - nose_y);
		float nose = fract(b * 5.0) < 0.5 ? length(q * vec2(0.85, 1.0)) - 0.62 * small
			: melt(sd_line(q, vec2(0.0, 1.0 * small), vec2(0.15, -0.1)) - 0.24 * small, length(vec2(abs(q.x - 0.1) - 0.28, q.y + 0.15)) - 0.28 * small, 0.2);
		c *= 1.0 - 0.45 * in_it(nose - 0.06, 0.20);
		c = mix(c, skin * vec3(1.2, 0.95, 0.9) * (0.75 + 0.45 * clamp((q.y - q.x) / 0.9, -1.0, 1.0)), in_it(nose, soft));
		c = mix(c, skin * 0.10, in_it(length(vec2(abs(q.x - 0.05) - 0.24 * small, (q.y + 0.30 * small) * 1.4)) - 0.11 * small, soft));

		// the mouth
		if (tongue) {
			float hole = sd_box(vec2(x, y - 0.80), vec2(2.72, 0.95), 0.62);
			c = mix(c, skin * vec3(0.95, 0.42, 0.40) * (0.5 + 0.5 * smoothstep(-0.6, 1.9, y)), in_it(hole - 0.17, soft));
			vec3 in_c = vec3(0.045, 0.006, 0.014) + vec3(0.10, 0.015, 0.03) * smoothstep(1.4, 0.3, y);
			float cell = 0.62 + 0.16 * a;
			float t = floor(x / cell);
			vec2 tq = vec2((fract(x / cell) - 0.5) * cell, y - 1.80);
			float tooth = sd_box(tq, vec2(cell * 0.5 - 0.03, 0.42 + 0.28 * h1(vec2(t, float(who)))), 0.10);
			float there = step(0.16, h1(vec2(t + 9.0, float(who))));
			vec3 bone = vec3(0.60, 0.53, 0.32) * (0.5 + 0.5 * smoothstep(2.0, 1.0, y)) * (h1(vec2(t, 5.0)) > 0.9 ? vec3(1.1, 0.7, 0.15) : vec3(1.0));
			in_c = mix(in_c, vec3(0.62, 0.16, 0.24) * (0.5 + 0.5 * smoothstep(0.9, 0.3, y)) * (1.0 - 0.4 * in_it(abs(x) - 0.05, 0.1)), in_it(max(abs(x) - 2.5, y - 0.75 + 0.10 * x * x * 0.4), soft));
			in_c = mix(in_c, bone, in_it(tooth, soft) * there);
			c = mix(c, in_c, in_it(hole, soft));
		} else {
			float line = abs(y - 1.15 + 0.10 * x * x * 0.5 - 0.06 * sin(x * 4.0 + TIME * 2.0)) - 0.06;
			c = mix(c, skin * 0.12, in_it(max(line, abs(x) - 1.7), soft));
		}
		if ((who == 4 || who == 9 || who == 11) && tongue) {   // a moustache
			vec2 mq = vec2(abs(x), y - 2.02 + 0.12 * x * x * 0.35);
			float tache = max(sd_line(mq, vec2(0.15, 0.10), vec2(1.75, 0.05)) - 0.26 + 0.09 * mq.x, 0.0 - y + 1.6);
			c = mix(c, hair * strands, in_it(tache, soft));
		}

		// hair over the forehead; the top of the tower ends in it
		float fringe = (k > 2.5 ? 99.0 : (fract(a * 17.0) < 0.6 ? 0.75 + 0.55 * h1(vec2(floor(x / 0.45), a)) * (1.0 - abs(fract(x / 0.45) - 0.5)) : 0.0)) * max(small, 0.5);
		float into_hair = k > 2.5 ? -9.0 : (room - y) - fringe;
		if (fringe > 0.0) {
			vec3 locks = hair_of(k > 2.5 ? h1(vec2(float(side), 8.0)) : fract(b + 0.35));
			float lock_s = 0.45 + 0.7 * n2(vec2(x * 12.0 + 1.5 * sin(p.y * 1.3 + x), p.y * 0.9));
			c = mix(c, locks * lock_s * (1.0 - 0.6 * round_by), in_it(into_hair, soft));
			shine *= 1.0 - in_it(into_hair, soft);
		}
		shine += c * glow;
		float top = in_it(abs(tall - p.y - 0.10) - 0.045, px);
		shine = mix(shine, EDGE * 1.1, top);
	}
	ALBEDO = c;
	ROUGHNESS = 0.75;
	SPECULAR = 0.12;
	EMISSION = shine;
}
