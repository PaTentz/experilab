shader_type spatial;
// The greenhouse where they grow relatives: behind the panes two floors of pots, and in every pot a head
// that sways, smiles, and isn't ripe yet.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 iron : source_color = vec4(0.055, 0.075, 0.060, 1.0);
uniform vec4 lamp : source_color = vec4(0.28, 0.85, 0.16, 1.0);
uniform vec4 lamp_b : source_color = vec4(1.0, 0.30, 0.50, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 FACE[4] = {vec3(0.62, 0.36, 0.22), vec3(0.50, 0.56, 0.20), vec3(0.60, 0.30, 0.40), vec3(0.28, 0.46, 0.50)};

float leaf(vec2 p, vec2 from, float way, float len) {
	vec2 q = p - from;
	q = mat2(vec2(cos(way), -sin(way)), vec2(sin(way), cos(way))) * q;
	float x = clamp(q.x / len, 0.0, 1.0);
	return max(abs(q.y + 0.18 * len * x * x) - 0.16 * len * sin(x * PI) , max(-q.x, q.x - len));
}

// one row of pots, standing at y = 0: gives its color, a = how much of the pixel it covers
vec4 row(vec2 p, float seed, float px, vec3 light) {
	float n = floor(p.x / 1.9);
	float x = (fract(p.x / 1.9) - 0.5) * 1.9;
	float a = h1(vec2(n, seed) + 6.0);
	float b = h1(vec2(n, seed) + 41.0);
	float sway = sin(TIME * (0.6 + 0.4 * b) + a * 40.0) * 0.12;
	float tall = 1.35 + 0.75 * a;
	vec2 head = vec2(sway * 1.6, tall);
	vec2 q = vec2(x, p.y);
	float soft = max(px, 0.012);
	vec4 o = vec4(0.0);
	float pot = max(abs(q.x) - 0.30 - 0.12 * q.y, max(-q.y, q.y - 0.50));
	o = mix(o, vec4(vec3(0.30, 0.10, 0.04) * (0.5 + 0.5 * step(q.y, 0.40)), 1.0), in_it(pot, soft));
	float stem = max(abs(q.x - sway * 1.6 * pow(clamp(q.y / tall, 0.0, 1.0), 2.0)) - 0.045, max(0.45 - q.y, q.y - tall));
	float green = min(stem, min(leaf(q, vec2(0.0, 0.55), 0.55 + sway, 0.75), leaf(q, vec2(0.0, 0.62), PI - 0.5 + sway, 0.7)));
	vec2 h = q - head;
	float r = 0.27 + 0.10 * b;
	for (int i = 0; i < 3; i++) {   // the leaves round its neck
		green = min(green, leaf(h, vec2(0.0, -r * 0.8), -0.2 + (PI + 0.4) * float(i) * 0.5, 0.42));
	}
	o = mix(o, vec4(light * 0.16 + vec3(0.02, 0.10, 0.02), 1.0), in_it(green, soft));
	float face = length(h * vec2(1.0, 0.86)) - r;
	float ear = length(vec2(abs(h.x) - r, h.y)) - 0.075;
	vec3 skin = FACE[int(fract(a * 7.0) * 3.99)] * (0.45 + 0.75 * smoothstep(-r, r, h.y + h.x * 0.3));
	o = mix(o, vec4(skin, 1.0), in_it(min(face, ear), soft));
	float shut = step(0.975, sin(TIME * 0.7 + a * 80.0) * 0.5 + 0.5);
	vec2 e = vec2(abs(h.x) - 0.10, (h.y - 0.06) / mix(1.0, 0.15, shut));
	float smile = max(abs(length(h - vec2(0.0, 0.02)) - 0.155) - 0.018, h.y + 0.06);
	float brow = sd_line(vec2(abs(h.x), h.y), vec2(0.05, 0.16 + 0.04 * b), vec2(0.17, 0.17)) - 0.014;
	float dark = min(min(length(e) - 0.034, smile), brow);
	o = mix(o, vec4(vec3(0.01), 1.0), in_it(dark, soft) * in_it(face, soft));
	float hair = b > 0.5 ? leaf(h, vec2(0.0, r * 0.95), PI * 0.5 + 0.4 * sin(TIME + a * 9.0), 0.34) : max(abs(face) - 0.035, 0.12 - h.y);
	o = mix(o, vec4(b > 0.5 ? vec3(0.05, 0.26, 0.04) : vec3(0.06, 0.035, 0.02), 1.0), in_it(hair, soft));
	return o;
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.10));
	vec2 slip = into.xy / into.z;
	vec3 c = iron.rgb * (0.6 + 0.8 * fbm(p * 2.0));
	vec3 shine = vec3(0.0);
	float rough = 0.6;
	float bars;
	float mist = fbm(p * 0.9 + vec2(0.0, TIME * 0.015) + side * 4.0);
	if (side > 3.5) {   // through the roof: leaves, and the lamps under them
		vec2 m = abs(fract(p / 2.0) - 0.5) * 2.0;
		bars = min(1.0 - max(m.x, m.y) - 0.06, 10.0);
		vec2 deep = p + clamp(slip, vec2(-3.0), vec2(3.0)) * 1.4;
		float leaves = fbm(deep * 1.3) + 0.35 * sin(atan(fract(deep.y / 1.7) - 0.5, fract(deep.x / 1.7) - 0.5) * 5.0 + h1(floor(deep / 1.7)) * 9.0) * 0.4;
		vec3 room = lamp.rgb * mix(0.07, 0.45, smoothstep(0.35, 0.75, leaves));
		room = mix(room, vec3(0.16, 0.24, 0.17), smoothstep(0.5, 0.8, mist) * 0.5);
		float pane = 1.0 - in_it(bars, px);
		shine = room * pane * brightness * 0.8;
		c = mix(c, vec3(0.012, 0.018, 0.014), pane);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = mix(shine, lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1, in_it(edge - 0.28, px));
	} else {
		float storey = p.y > 4.5 ? 1.0 : 0.0;
		float y = p.y - storey * 4.1 - 0.55;
		vec2 m = abs(fract(vec2(p.x / 1.6 + 0.5, (p.y - 0.4) / 2.05)) - 0.5) * vec2(1.6, 2.05);
		bars = min(0.80 - m.x, 1.025 - m.y) - 0.045;
		bars = min(bars, abs(p.y - 4.5) - 0.17);
		bars = min(bars, min(7.75 - abs(p.x), min(p.y - 0.40, UV2.y - 0.45 - p.y)));
		float pane = 1.0 - in_it(bars, px);
		if (pane > 0.0) {
			vec2 far = vec2(p.x, y) + slip * vec2(2.4, 1.5);
			vec2 near = vec2(p.x, y) + slip * vec2(0.7, 0.4);
			vec3 light = mix(lamp.rgb, lamp_b.rgb, step(0.5, h1(vec2(storey, side))) * 0.75);
			float tube = abs(far.y - 3.2) - 0.07;
			vec3 room = light * (0.10 + 0.50 * exp(-abs(far.y - 3.2) * 0.9)) + light * in_it(tube, px * 2.0) * 0.9;
			room *= 0.65 + 0.5 * smoothstep(0.3, 0.7, fbm(far * 1.6));
			vec4 back = row(vec2(far.x + 0.9, far.y), storey + side * 3.0 + 20.0, px * 1.8, light);
			room = mix(room, back.rgb * light * 0.9, back.a * 0.85);
			vec4 front = row(near, storey + side * 3.0, px * 1.2, light);
			room = mix(room, front.rgb * (0.35 + light * 0.75), front.a);
			float wet = smoothstep(0.56, 0.78, mist) * 0.45;   // the panes sweat
			room = mix(room, light * 0.16 + vec3(0.02, 0.03, 0.02), wet);
			shine = room * pane * brightness;
			c = mix(c, vec3(0.008, 0.012, 0.010), pane);
			rough = mix(rough, 0.5, pane);
		}
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine;
}
