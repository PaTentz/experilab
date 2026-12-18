shader_type spatial;
// One of the nine tallest buildings in town, at four o'clock: brass and dark wood, wheels, pendulums, five clocks to
// a side that don't agree, and somebody whose job it is to be the cuckoo.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 wood_color : source_color = vec4(0.105, 0.048, 0.026, 1.0);
uniform vec4 brass : source_color = vec4(0.42, 0.24, 0.06, 1.0);
uniform vec4 face_light : source_color = vec4(0.95, 0.62, 0.22, 1.0);

// middle x, y, radius, how fast its time goes
const vec4 CLOCKS[5] = {vec4(0.0, 10.2, 3.3, 1.0), vec4(-5.6, 12.0, 1.6, -2.3), vec4(5.7, 11.7, 1.8, 0.4), vec4(-5.5, 7.4, 1.9, 3.1), vec4(5.6, 7.3, 1.5, -0.7)};
const vec4 WHEELS[4] = {vec4(-3.4, 13.4, 1.15, 14.0), vec4(3.3, 13.5, 1.05, 13.0), vec4(-3.1, 6.2, 1.2, 15.0), vec4(3.2, 6.3, 1.1, 14.0)};

float hand_of(vec2 q, float turn, float long, float w) {
	vec2 way = vec2(sin(turn), cos(turn));
	return min(sd_line(q, -way * long * 0.18, way * long) - w, length(q - way * long * 0.72) - w * 2.4);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 0.9 + side * 8.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	if (side > 3.5) {   // one more: the hours go round you
		float r = length(p);
		c = boards(p, 0.8, wood_color.rgb * 1.3, px);
		float around = atan(p.x, p.y) / TAU * 12.0;
		float marks = max(abs(r - 6.2) - 0.55, abs(fract(around + 0.5) - 0.5) * r * TAU / 12.0 - 0.16);
		float ring = min(abs(r - 7.2) - 0.10, abs(r - 5.2) - 0.06);
		float hands = min(hand_of(p, TIME * 0.05, 4.8, 0.14), hand_of(p, -TIME * 0.012, 3.2, 0.20));
		float all = min(min(marks, ring), hands);
		c = mix(c, brass.rgb * (0.6 + 0.6 * wear), in_it(all, px));
	} else {
		c = boards(p.yx, 0.9, wood_color.rgb, px);
		float posts = min(abs(abs(p.x) - 7.75) - 0.25, min(abs(p.y - 3.1) - 0.14, abs(p.y - 14.6) - 0.4));
		c = mix(c, brass.rgb * (0.45 + 0.6 * wear) * (0.6 + 0.4 * smoothstep(0.0, -0.08, posts)), in_it(posts, soft));
		for (int k = 0; k < 4; k++) {   // the wheels
			vec4 w = WHEELS[k];
			vec2 q = p - w.xy;
			float r = length(q);
			if (r < w.z + 0.3) {
				float turn = atan(q.y, q.x) + TIME * (k % 2 == 0 ? 0.35 : -0.38);
				float d = r - w.z - 0.10 * clamp(sin(turn * w.w) * 3.0, -1.0, 1.0);
				float holes = max(abs(r - w.z * 0.55) - w.z * 0.20, 0.10 - abs(sin(turn * 2.0)) * r * 0.5);
				d = max(d, -holes);
				c *= 1.0 - 0.6 * in_it(d - 0.10, 0.12);
				c = mix(c, brass.rgb * (0.5 + 0.7 * wear), in_it(d, soft));
			}
		}
		// two pendulums in their boxes
		vec2 b = vec2(abs(p.x) - 5.6, p.y - 4.5);
		float slot = sd_box(b, vec2(1.25, 1.15), 0.1);
		vec3 in_box = vec3(0.014, 0.008, 0.006);
		float swing = 0.75 * sin(TIME * 1.6 + (p.x > 0.0 ? 1.3 : 0.0) + side);
		vec2 bob = vec2(swing, -0.35 + 0.12 * swing * swing);
		float rod = min(sd_line(b, vec2(0.0, 1.3), bob) - 0.035, length(b - bob) - 0.36);
		float is_rod = in_it(rod, soft);
		in_box = mix(in_box, brass.rgb * 1.2, is_rod);
		c = mix(mix(c, brass.rgb * 0.6, in_it(slot - 0.10, soft)), in_box, in_it(slot, soft));
		shine += brass.rgb * 0.55 * is_rod * in_it(slot, soft);
		for (int k = 0; k < 5; k++) {   // the clocks
			vec4 w = CLOCKS[k];
			vec2 q = p - w.xy;
			float r = length(q);
			if (r > w.z + 0.5) {
				continue;
			}
			c *= 1.0 - 0.6 * in_it(r - w.z - 0.12, 0.25);
			c = mix(c, brass.rgb * (0.65 + 0.6 * wear), in_it(r - w.z, soft));
			float n = k == 0 ? 12.0 : (k == 1 ? 13.0 : (k == 2 ? 7.0 : (k == 3 ? 5.0 : 10.0)));   // (nobody counted)
			float around = atan(q.x, q.y) / TAU * n;
			float marks = max(abs(r - w.z * 0.74) - w.z * 0.09, abs(fract(around + 0.5) - 0.5) * r * TAU / n - w.z * 0.035);
			float speed = w.w * (1.0 + 0.3 * side);
			float hands = min(hand_of(q, TIME * 0.5 * speed + side, w.z * 0.70, w.z * 0.028), hand_of(q, TIME * 0.04 * speed + side * 2.0 + float(k), w.z * 0.46, w.z * 0.042));
			float dark = max(in_it(marks, soft), in_it(min(hands, r - w.z * 0.07), soft));
			vec3 dial = face_light.rgb * mix(0.62, 0.30, r / w.z) * (0.75 + 0.4 * wear);
			if (k == 1 || k == 4) {
				dial = dial.bgr * vec3(0.4, 1.0, 1.1);
			}
			float is_dial = in_it(r - w.z * 0.87, soft);
			shine = mix(shine, dial * (1.0 - dark), is_dial);
			c = mix(c, vec3(0.02, 0.012, 0.008), is_dial);
		}
		// the cuckoo's door, under the big clock
		float late = fract(TIME / 9.0 + side * 0.27);
		float out_now = smoothstep(0.0, 0.03, late) * smoothstep(0.34, 0.30, late);
		vec2 q = p - vec2(0.0, 4.85);
		float door = sd_arch(q + vec2(0.0, 1.0), 0.95, 2.0);
		float roof = abs(q.x) * 0.75 + q.y - 1.55;
		float house = max(max(abs(q.x) - 1.35, roof), -q.y - 1.25);
		c = mix(c, vec3(0.05, 0.19, 0.18) * (0.6 + 0.6 * wear), in_it(house, soft));
		c = mix(c, brass.rgb * 0.8, in_it(max(abs(roof + 0.02) - 0.11, abs(q.x) - 1.65), soft));
		float is_door = in_it(door, soft);
		shine *= 1.0 - in_it(house, soft);
		vec3 in_there = vec3(0.75, 0.36, 0.08) * 0.55;
		vec2 m = q - vec2(0.0, -0.95 + 1.0 * (out_now - 1.0));
		// tired, bald, in a bird suit
		float bird = length((m - vec2(0.0, 0.30)) * vec2(1.0, 0.8)) - 0.52;
		float face = length((m - vec2(0.0, 1.05)) * vec2(1.05, 0.9)) - 0.36;
		float beak = max(abs(m.x) * 1.4 + abs(m.y - 0.98) * 2.2 - 0.26, -0.5);
		vec2 e = vec2(abs(m.x) - 0.15, m.y - 1.14);
		float flap = sd_line(vec2(abs(m.x), m.y), vec2(0.45, 0.45), vec2(0.80, 0.55 + 0.25 * sin(TIME * 9.0) * out_now)) - 0.10;
		in_there = mix(in_there, vec3(0.10, 0.32, 0.38), in_it(min(bird, flap), soft));
		in_there = mix(in_there, vec3(0.50, 0.28, 0.20), in_it(face, soft));
		in_there = mix(in_there, vec3(0.80, 0.70, 0.45), in_it(length(e) - 0.09, soft));
		in_there = mix(in_there, vec3(0.02), in_it(max(length(e + vec2(0.0, 0.02)) - 0.045, -1.0), soft));
		in_there = mix(in_there, vec3(0.42, 0.24, 0.17), in_it(max(length(e) - 0.10, -e.y - 0.01), soft));   // (half asleep)
		in_there = mix(in_there, vec3(0.90, 0.45, 0.04), in_it(beak, soft));
		float leaf = step(abs(q.x), 0.95 * (1.0 - out_now));
		vec3 leaf_c = vec3(0.17, 0.085, 0.030) * (0.6 + 0.6 * wear) * (1.0 - 0.7 * in_it(abs(q.x) - 0.02, soft));
		c = mix(c, mix(vec3(0.01), leaf_c, leaf), is_door);
		shine = mix(shine, in_there * (1.0 - leaf) * 0.85, is_door);
	}
	shine += c * 0.10;
	shine += EDGE * top_line(p, UV2, side, px);
	ALBEDO = c;
	ROUGHNESS = 0.65;
	SPECULAR = 0.12;
	EMISSION = shine;
}
