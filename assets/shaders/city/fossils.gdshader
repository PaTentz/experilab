shader_type spatial;
// The Museum of People Who Stood Still: the dig's two long walls, earth with somebody big in each side. World-aligned.
// North wall: outside a fish that caught the bus, inside somebody still on hold. South wall: inside a queue, outside
// a worm with 22 shoes.
#include "res://assets/shaders/city/dig.gdshaderinc"

const float MIDDLE = 56.0;   // the walls' middle (x), their foot (y) and how high they are
const float FOOT = -6.0;
const float TALL = 13.0;

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 cloth(float a) {
	return a < 0.3 ? vec3(0.62, 0.24, 0.03) : (a < 0.55 ? vec3(0.03, 0.34, 0.33) : (a < 0.8 ? vec3(0.50, 0.07, 0.26) : vec3(0.36, 0.42, 0.04)));
}

// a spine from x = a to b along the curve y: its discs
float spine(vec2 p, float y, float a, float b, float step_by, float r) {
	float along = (fract(p.x / step_by) - 0.5) * step_by;
	float d = min(sd_box(vec2(along, p.y - y), vec2(step_by * 0.36, r), r * 0.35), sd_box(vec2(along, p.y - y - r), vec2(step_by * 0.12, r * 0.75), 0.05));
	return max(min(d, abs(p.y - y) - r * 0.35), max(a - p.x, p.x - b));
}

void on_hold(vec2 p, vec2 turn, inout float d, inout float holes, inout float eyes, out float light, out float thing, out vec3 hue) {
	vec2 q = (p - vec2(15.2, 7.4)) / 3.6;
	q = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * q;
	float e;
	float h;
	d = skull_at(q, e, h) * 3.6;
	eyes = e * 3.6;
	holes = h * 3.6;
	light = spark(q, turn);
	d = min(d, spine(p, 5.0 + 0.10 * (p.x - 4.0), -4.5, 11.5, 0.95, 0.42));
	float bent = p.x + 0.045 * (p.y - 5.4) * (p.y - 5.4);
	float rib = abs(fract(bent / 1.45) - 0.5) * 1.45 - 0.20;
	d = min(d, max(rib, max(length((p - vec2(5.2, 5.5)) * vec2(0.80, 1.0)) - 4.3, 0.0)));
	d = min(d, abs(length((p - vec2(-5.6, 4.6)) * vec2(1.0, 0.75)) - 1.45) - 0.42);
	d = min(d, min(bone(p, vec2(-6.3, 5.4), vec2(-12.6, 9.6), 0.62), bone(p, vec2(-13.2, 9.4), vec2(-18.8, 3.6), 0.52)));
	d = min(d, min(bone(p, vec2(-6.3, 3.6), vec2(-12.6, 3.3), 0.62), bone(p, vec2(-13.5, 3.2), vec2(-19.6, 1.5), 0.52)));
	for (int i = 0; i < 4; i++) {   // toes, fingers
		float f = float(i);
		d = min(d, min(bone(p, vec2(-19.4, 3.6 + f * 0.32), vec2(-20.6 + f * 0.12, 4.4 + f * 0.42), 0.17), bone(p, vec2(-20.2, 1.2 + f * 0.30), vec2(-21.3 + f * 0.1, 1.5 + f * 0.48), 0.17)));
		d = min(d, min(bone(p, vec2(9.9, 10.1 - f * 0.45), vec2(11.4, 9.7 - f * 0.62), 0.17), bone(p, vec2(-1.9, 1.5 - f * 0.1), vec2(-3.4, 2.2 - f * 0.48), 0.16)));
	}
	d = min(d, min(bone(p, vec2(9.0, 8.4), vec2(4.6, 11.4), 0.52), bone(p, vec2(5.0, 11.7), vec2(9.6, 10.2), 0.42)));
	d = min(d, min(bone(p, vec2(8.6, 2.6), vec2(3.8, 1.2), 0.52), bone(p, vec2(3.2, 1.2), vec2(-1.6, 1.4), 0.42)));
	// the phone: the only thing here that still works
	thing = sd_line(p, vec2(10.9, 9.9), vec2(10.9, 5.8)) - 0.34;
	thing = min(thing, min(sd_box(p - vec2(11.3, 9.9), vec2(0.72, 0.62), 0.30), sd_box(p - vec2(11.3, 5.8), vec2(0.72, 0.62), 0.30)));
	float t = clamp((p.x - 10.9) / 7.0, 0.0, 1.0);
	thing = min(thing, max(abs(p.y - mix(5.2, 1.6, t) + 2.2 * t * (1.0 - t) - 0.30 * sin(t * 62.0)) * 0.36 - 0.07, max(10.9 - p.x, p.x - 17.9)));
	thing = min(thing, max(sd_box(p - vec2(19.2, 1.3), vec2(1.6, 1.0), 0.35), 0.0 - length(p - vec2(19.2, 1.3)) + 0.55));
	hue = vec3(0.66, 0.26, 0.02);
}

void queue(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue) {
	float i = floor(p.x / 3.66);
	float a = h1(vec2(i, 3.0));
	float b = h1(vec2(i, 19.0));
	float s = 0.62 + 0.62 * a;
	vec2 q = vec2((fract(p.x / 3.66) - 0.5) * 3.66 + 0.15 * (b - 0.5), p.y - 0.35) / s;
	float e;
	float h;
	vec2 sk = (q - vec2(0.25 * (b - 0.5), 8.1)) / 1.02;
	d = skull_at(sk, e, h) * 1.02;
	eyes = e;
	holes = h;
	light = spark(sk, turn);
	float up = (fract(q.y / 0.42) - 0.5) * 0.42;
	d = min(d, max(min(sd_box(vec2(q.x, up), vec2(0.20, 0.15), 0.05), abs(q.x) - 0.08), max(3.7 - q.y, q.y - 7.2)));
	float rib = abs(fract((q.y + 0.22 * q.x * q.x) / 0.46) - 0.5) * 0.46 - 0.085;
	d = min(d, max(rib, length((q - vec2(0.0, 5.75)) * vec2(1.0, 0.82)) - 1.12));
	vec2 m = vec2(abs(q.x), q.y);
	d = min(d, abs(length((m - vec2(0.36, 3.65)) * vec2(1.0, 1.15)) - 0.34) - 0.13);
	d = min(d, bone(m, vec2(0.45, 3.4), vec2(0.52, 1.95), 0.21));
	d = min(d, min(bone(m, vec2(0.52, 1.75), vec2(0.45, 0.35), 0.17), bone(m, vec2(0.42, 0.12), vec2(0.88, 0.08), 0.13)));
	d = min(d, min(bone(m, vec2(1.02, 6.7), vec2(1.35, 5.2), 0.17), bone(m, vec2(1.35, 5.05), vec2(1.18, 3.7), 0.14)));
	// what's left of their things
	thing = 99.0;
	float k = floor(b * 5.0);
	if (k < 1.0) {          // a bowler
		thing = min(sd_box(q - vec2(0.0, 9.0), vec2(1.15, 0.09), 0.08), max(length(q - vec2(0.0, 9.05)) - 0.78, 9.0 - q.y));
	} else if (k < 2.0) {   // a top hat
		thing = min(sd_box(q - vec2(0.0, 9.0), vec2(1.1, 0.09), 0.08), sd_box(q - vec2(0.0, 9.7), vec2(0.62, 0.75), 0.05));
	} else if (k < 3.0) {   // a tie
		thing = max(abs(q.x) - 0.10 - 0.07 * (7.0 - q.y), max(q.y - 7.0, 4.4 - q.y + abs(q.x)));
	} else if (k < 4.0) {   // a suitcase
		thing = min(sd_box(q - vec2(1.2, 2.75), vec2(0.42, 0.62), 0.10), abs(length(q - vec2(1.2, 3.45)) - 0.17) - 0.045);
	} else {                // an umbrella, up, to be safe
		vec2 u = q - vec2(1.25, 9.3);
		thing = max(length(u * vec2(1.0, 1.3)) - 1.35, -u.y - 0.10 * abs(sin(u.x * 5.5)));
		thing = min(thing, sd_line(q, vec2(1.25, 3.6), vec2(1.25, 9.4)) - 0.045);
	}
	hue = cloth(fract(a * 7.7));
	d *= s;
	holes *= s;
	eyes *= s;
	thing *= s;
}

void caught_the_bus(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue, inout vec3 c, float px) {
	// the bus, inside
	vec2 q = p - vec2(2.5, 6.6);
	thing = sd_box(q, vec2(6.2, 2.1), 0.5);
	hue = vec3(0.62, 0.34, 0.03);
	vec2 w = vec2((fract((q.x + 6.0) / 2.0) - 0.5) * 2.0, q.y - 0.55);
	float i = floor((q.x + 6.0) / 2.0);
	float pane = max(sd_box(w, vec2(0.80, 0.78), 0.15), abs(q.x) - 5.9);
	float e;
	float h;
	vec2 sk = (w - vec2(0.12 * sin(i * 4.0), -0.10)) / 0.52;
	float head = skull_at(sk, e, h) * 0.52;
	vec3 inside = vec3(0.10, 0.065, 0.02) + vec3(0.30, 0.16, 0.03) * smoothstep(0.8, -0.8, w.y);
	vec3 one = bone_look(head, p, 0.2);
	one *= 1.0 - 0.9 * in_it(min(e, h) * 0.52, max(px, 0.02));
	inside = mix(inside, one, in_it(head, max(px, 0.02)) * step(0.18, h1(vec2(i, 8.0))));
	float wheel = length(vec2(abs(q.x) - 3.8, q.y + 2.1)) - 0.85;
	vec3 bus = hue * (0.6 + 0.6 * fbm(p * 1.3)) * (1.0 - 0.45 * in_it(abs(q.y + 0.75) - 0.10, max(px, 0.02)));
	bus = mix(bus, inside, in_it(pane, max(px, 0.02)));
	c = mix(c, bus, in_it(thing, max(px, 0.03)));
	c = mix(c, vec3(0.02) + vec3(0.10) * in_it(wheel + 0.55, 0.05), in_it(wheel, max(px, 0.03)));
	thing = 99.0;
	// the fish, round it
	float y = 10.6 - 0.016 * (p.x - 1.0) * (p.x - 1.0);
	d = spine(p, y, -9.0, 19.0, 1.15, 0.50);
	float bent = p.x - 0.030 * (p.y - 10.0) * (p.y - 10.0);
	float belly = 1.2 + 0.030 * (p.x - 1.0) * (p.x - 1.0);
	d = min(d, max(abs(fract(bent / 2.0) - 0.5) * 2.0 - 0.20, max(max(p.y - y, belly - p.y), max(-8.5 - p.x, p.x - 15.5))));
	vec2 f = p - vec2(19.0, 5.6);   // the tail
	d = min(d, max(abs(fract(atan(f.y, f.x + 0.6) / 0.31) - 0.5) * 0.31 * length(f) - 0.12, max(length(f) - 4.6, abs(abs(f.y) - 0.9 * f.x - 0.4) - 1.5)));
	// the head: a jaw on either side of nothing, and one eye
	float top = max(length((p - vec2(-10.5, 7.2)) * vec2(0.42, 1.0)) - 4.2, 6.3 + 0.10 * (p.x + 14.0) - p.y);
	float low = max(abs(p.y - 3.4 + 0.10 * (p.x + 20.0) - 0.02 * (p.x + 14.0) * (p.x + 14.0)) - 0.65, max(-20.5 - p.x, p.x + 8.5));
	top = max(top, -20.6 - p.x);
	d = min(d, min(top, low));
	float tooth = abs(fract(p.x / 0.9) - 0.5) * 0.9;
	float gum = 6.4 + 0.10 * (p.x + 14.0);
	d = min(d, max(tooth + 0.05 - 0.43 * clamp((p.y - gum + 1.5) / 1.5, 0.0, 1.0), max(p.y - gum, max(-20.2 - p.x, p.x + 10.0))));
	eyes = length(p - vec2(-11.4, 8.8)) - 1.15;
	light = smoothstep(0.48, 0.36, length(p - vec2(-11.4, 8.8) - turn * 0.6));
	holes = 99.0;
}

void in_shoes(vec2 p, vec2 turn, out float d, out float holes, out float eyes, out float light, out float thing, out vec3 hue) {
	float y = 9.4 + 1.2 * sin(p.x * 0.34 + 0.6);
	d = spine(p, y, -20.0, 17.2, 0.82, 0.46 + 0.012 * p.x);
	float i = floor(p.x / 1.64);
	float mid = (i + 0.5) * 1.64;
	float from = 9.4 + 1.2 * sin(mid * 0.34 + 0.6);
	float legs = step(-11.0, i) * step(i, 10.0);   // 22 of them
	float lift = 4.3 + 0.55 * abs(sin(i * 1.9));
	vec2 q = vec2(p.x - mid, p.y);
	float knee = mix(from, lift + 0.6, 0.45);
	float leg = min(bone(q, vec2(-0.1, from - 0.4), vec2(0.30, knee), 0.17), bone(q, vec2(0.30, knee - 0.15), vec2(-0.20, 0.9 + lift), 0.14));
	float side = min(bone(q, vec2(0.0, from + 0.4), vec2(0.25, from + 1.5), 0.10), 99.0);
	d = mix(99.0, min(d, 99.0), 1.0);
	if (legs > 0.5) {
		d = min(d, min(leg, side));
	}
	vec2 s = q - vec2(-0.05, 0.62 + lift);   // its shoe
	float kind = h1(vec2(i, 31.0));
	float shoe = min(sd_box(s - vec2(-0.22, 0.12), vec2(0.24, 0.30), 0.10), max(length((s - vec2(0.05, -0.12)) * vec2(0.85, 1.6)) - 0.55, -0.16 - s.y));
	if (kind > 0.7) {
		shoe = min(sd_line(s, vec2(-0.40, 0.10), vec2(0.45, -0.22)) - 0.10, sd_line(s, vec2(-0.42, 0.12), vec2(-0.46, -0.30)) - 0.05);   // a heel
	} else if (kind < 0.2) {
		shoe = min(shoe, sd_box(s - vec2(-0.22, 0.55), vec2(0.26, 0.55), 0.05));   // a boot
	}
	thing = legs > 0.5 ? shoe : 99.0;
	hue = cloth(fract(kind * 9.1));
	vec2 lost = (p - vec2(-15.0, 1.7)) / 1.8;   // the 23rd
	float other = min(sd_line(lost, vec2(-0.40, 0.10), vec2(0.45, -0.22)) - 0.12, sd_line(lost, vec2(-0.42, 0.12), vec2(-0.46, -0.30)) - 0.05) * 1.8;
	if (other < thing) {
		thing = other;
		hue = vec3(0.50, 0.07, 0.26);
	}
	vec2 sk = (p - vec2(18.8, 8.9)) / 1.9;
	float e;
	float h;
	d = min(d, skull_at(sk, e, h) * 1.9);
	eyes = e * 1.9;
	holes = h * 1.9;
	light = spark(sk, turn);
	float hat = min(sd_box(sk - vec2(0.0, 0.95), vec2(1.2, 0.09), 0.08), max(length(sk - vec2(0.0, 1.0)) - 0.80, 0.95 - sk.y)) * 1.9;
	if (hat < thing) {
		thing = hat;
		hue = vec3(0.03, 0.30, 0.30);
	}
}

void fragment() {
	vec3 c;
	vec3 shine = vec3(0.0);
	float upw = UV2.y - UV.y;
	if (abs(out_of.y) > 0.5) {   // the top: boards to run on
		vec2 p = at.xz;
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float board = fract(p.x / 2.4);
		c = vec3(0.12, 0.065, 0.028) * (0.5 + 0.8 * n2(vec2(p.x * 1.2, p.y * 16.0))) * (0.75 + 0.4 * h1(vec2(floor(p.x / 2.4), 2.0)));
		c *= 0.4 + 0.6 * smoothstep(0.0, 0.02 + px, min(board, 1.0 - board) * 2.4);
		vec2 e = UV2 * 0.5 - abs(UV);
		shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
	} else if (abs(out_of.x) > 0.5) {   // the ends
		vec2 p = vec2(at.z * 1.0 + at.x, at.y);
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		c = earth(p, px);
		shine = fungi(p, px) + EDGE * in_it(abs(FOOT + TALL - at.y - 0.10) - 0.045, px) * 1.1;
	} else {
		vec2 p = vec2((at.x - MIDDLE) * sign(out_of.z), at.y - FOOT);
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		float soft = max(px, 0.03);
		c = earth(p + vec2(0.0, sign(out_of.z) * 30.0 + at.z), px);
		shine = fungi(p + vec2(at.z * 7.0, 0.0), px);
		vec3 to_you = normalize(CAMERA_POSITION_WORLD - at);
		vec2 turn = vec2(to_you.x * sign(out_of.z), to_you.y);
		float d = 99.0;
		float holes = 99.0;
		float eyes = 99.0;
		float light = 0.0;
		float thing = 99.0;
		vec3 hue = vec3(0.0);
		vec3 ground = c;
		if (at.z < 0.0) {
			if (out_of.z < 0.0) {
				caught_the_bus(p, turn, d, holes, eyes, light, thing, hue, c, px);
				shine *= 1.0 - in_it(sd_box(p - vec2(2.5, 6.6), vec2(6.2, 2.1), 0.5) - 0.2, soft);   // (nothing grows on the bus)
			} else {
				on_hold(p, turn, d, holes, eyes, light, thing, hue);
			}
		} else if (out_of.z < 0.0) {
			queue(p, turn, d, holes, eyes, light, thing, hue);
		} else {
			in_shoes(p, turn, d, holes, eyes, light, thing, hue);
		}
		float all = min(d, thing);
		c *= 1.0 - 0.60 * smoothstep(0.55, 0.0, all);          // brushed out of the ground: a groove round them
		shine *= smoothstep(0.0, 0.3, all);
		vec3 b = bone_look(d, p, 0.28);
		float dark = in_it(min(holes, eyes), soft);
		b = mix(b, vec3(0.018, 0.012, 0.012), dark);
		float is_bone = in_it(d, soft);
		c = mix(c, b, is_bone);
		shine = mix(shine, b * 0.20, is_bone);
		shine += vec3(1.0, 0.46, 0.05) * light * in_it(eyes, soft) * 1.3;
		float is_thing = in_it(thing, soft);
		vec3 t = hue * (0.55 + 0.5 * smoothstep(0.0, 0.25, -thing)) * (0.75 + 0.4 * n2(p * 3.0));
		c = mix(c, t, is_thing);
		shine = mix(shine, t * 0.22, is_thing);
		// work lamps under the top edge
		float lamp_x = (fract(p.x / 11.0) - 0.5) * 11.0;
		float pool = exp(-length(vec2(lamp_x, (TALL - 0.8 - p.y) * 0.75)) * 0.42);
		c *= vec3(0.80) + vec3(1.5, 1.05, 0.6) * pool;
		shine += c * vec3(1.0, 0.75, 0.45) * pool * 0.30;
		float cage = sd_box(vec2(lamp_x, p.y - TALL + 0.62), vec2(0.34, 0.16), 0.06);
		c = mix(c, vec3(0.02), in_it(cage - 0.06, px));
		shine = mix(shine, vec3(1.0, 0.62, 0.22) * 1.3, in_it(cage, px));
		shine = mix(shine, EDGE * 1.1, in_it(abs(TALL - p.y - 0.10) - 0.045, px));
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.06;
	EMISSION = shine;
}
