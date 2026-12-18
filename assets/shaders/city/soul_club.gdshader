shader_type spatial;
// The club for souls: black tiles, a ring of bulbs, and behind one big window everybody who left their body
// at the door, dancing. The colors drift, they never blink. Its roof is a dance floor too.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 tile : source_color = vec4(0.020, 0.022, 0.032, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 GLOW[5] = {vec3(0.03, 0.90, 0.55), vec3(1.0, 0.10, 0.42), vec3(1.0, 0.45, 0.06), vec3(0.05, 0.50, 1.0), vec3(0.45, 0.85, 0.05)};

vec3 drift(float k) {   // from one color to the next
	int i = int(mod(floor(k), 5.0));
	return mix(GLOW[i], GLOW[(i + 1) % 5], smoothstep(0.6, 1.0, fract(k)));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 0.9 + side * 3.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.45 + 0.4 * grime;
	if (side > 3.5) {
		vec2 cell = floor(p / 2.0);
		float d = sd_box((fract(p / 2.0) - 0.5) * 2.0, vec2(0.94), 0.10);
		float a = h1(cell + 40.0);
		float wave = 0.5 + 0.5 * sin(TIME * 1.1 - length(cell + 0.5) * 1.1 + a);
		c = vec3(0.02);
		shine = drift(a * 5.0 + TIME * 0.10) * in_it(d, px) * (0.05 + 0.30 * wave * wave) * (0.6 + 0.4 * smoothstep(0.0, 0.9, -d)) * brightness * (0.6 + 0.6 * grime);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine += GLOW[1] * in_it(abs(edge - 0.10) - 0.045, px);
	} else {
		vec2 s = p / vec2(0.6, 0.3);
		s.x += 0.5 * mod(floor(s.y), 2.0);
		float gap = -sd_box((fract(s) - 0.5) * vec2(0.6, 0.3), vec2(0.29, 0.14), 0.03);
		c = tile.rgb * (0.6 + 1.2 * h1(floor(s) + side)) * smoothstep(-0.01, 0.02 + px, gap);
		vec2 mid = vec2(0.0, 7.45);
		float glass = sd_box(p - mid, vec2(7.0, 3.75), 1.6);
		if (glass < px) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.06));
			vec2 far = p + into.xy / into.z * 5.0;
			vec3 room = vec3(0.004, 0.006, 0.016);
			for (int i = 0; i < 4; i++) {   // beams, sweeping
				float k = float(i);
				vec2 q = far - vec2(-6.0 + 4.0 * k, 11.8);
				float lean = 0.75 * sin(TIME * (0.35 + 0.07 * k) + k * 2.1 + side);
				float off = abs(q.x - q.y * lean) / (0.25 + 0.16 * abs(q.y));
				room += drift(k * 1.3 + TIME * 0.12) * 0.30 * (1.0 - smoothstep(0.0, 1.0, off)) * exp(-abs(q.y) * 0.16);
			}
			for (int i = 0; i < 3; i++) {   // who's here, from the back to the front
				float z = 4.2 - 1.7 * float(i);
				vec2 w = p + into.xy / into.z * z;
				float soft = px * (1.0 + z / into.z / max(length(VERTEX), 1.0));
				float wide = 2.1 + 0.3 * float(i);
				float place = w.x / wide + float(i) * 0.4;
				float a = h1(vec2(floor(place) + side * 11.0, float(i) + 5.0));
				float tall = 3.1 + 0.9 * a;
				float up = 3.3 + 1.44 * step(0.6, fract(a * 7.0)) * (2.0 - float(i)) + 0.30 * sin(TIME * 1.4 + a * 30.0);
				vec2 q = vec2((fract(place) - 0.5) * wide, w.y - up);
				q.x += 0.30 * sin(q.y * 2.2 - TIME * 2.0 + a * 9.0) * (1.0 - smoothstep(0.0, 1.8, q.y));   // (no feet left, only a wisp)
				float d = somebody(q / tall, fract(a * 13.0) * 0.55, TIME * 0.8 + a * 5.0) * tall;
				vec3 g = drift(a * 5.0 + TIME * 0.08);
				float there = in_it(d, max(soft, 0.06)) * smoothstep(0.0, 1.3, q.y);
				room = mix(room, g * (0.22 + 0.75 * smoothstep(-0.22, 0.0, d)) * (0.5 + 0.22 * float(i)), there * 0.88);
				room += g * 0.10 * exp(-max(d, 0.0) * 3.0) * smoothstep(0.0, 1.0, q.y);
			}
			// the music, as bars along the bottom
			vec2 b = vec2((p.x + 7.0) / 0.5, (p.y - 3.7) / 0.28);
			float loud = 0.4 + 2.2 * n2(vec2(floor(b.x) * 0.7, TIME * 1.6 + side * 9.0)) * (0.6 + 0.4 * n2(vec2(TIME * 2.0, 4.0)));
			float lit = step(p.y - 3.7, loud) * step(3.7, p.y) * in_it(sd_box((fract(b) - 0.5) * vec2(0.5, 0.28), vec2(0.20, 0.10), 0.02), px);
			room = mix(room, mix(GLOW[0], GLOW[1], clamp((p.y - 3.7) / 2.4, 0.0, 1.0)) * 0.85, lit);
			float g = in_it(glass, px);
			shine = room * brightness * g;
			c = mix(c, vec3(0.005), g);
			rough = mix(rough, 0.45, g);
		}
		float ring = glass - 0.24;   // bulbs round it, one after the other
		c = mix(c, vec3(0.16, 0.07, 0.02), in_it(abs(ring) - 0.20, px));
		float round_it = (abs(p.x) > abs(p.y - mid.y) * 1.87 ? p.y : p.x) / 0.55;
		float run = 0.45 + 0.55 * (0.5 + 0.5 * sin(floor(round_it) * 1.4 - TIME * 2.5));
		shine += vec3(1.0, 0.50, 0.10) * in_it(length(vec2((fract(round_it) - 0.5) * 0.55, ring)) - 0.10, px) * 1.5 * run;
		shine += GLOW[0] * in_it(abs(p.y - 3.12) - 0.035, px) * 1.2 * step(0.2, glass);
		shine += GLOW[1] * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
