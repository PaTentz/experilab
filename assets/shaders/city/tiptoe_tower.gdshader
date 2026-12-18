shader_type spatial;
// The second tallest building in town, and it's fine: in its pyjamas, on tiptoe, on a pile of books, shaking a
// little. Whoever lives in it stands on a chair.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 skin : source_color = vec4(0.16, 0.33, 0.50, 1.0);
uniform vec4 cloth_a : source_color = vec4(0.40, 0.33, 0.20, 1.0);
uniform vec4 cloth_b : source_color = vec4(0.36, 0.085, 0.19, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.52, 0.16, 1.0);

const float BOOKS = 2.6;

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 1.1 + side * 8.0);
	vec3 c;
	vec3 shine = vec3(0.0);
	float shake = 0.030 * sin(TIME * 23.0) * smoothstep(BOOKS, 15.0, p.y) * smoothstep(0.35, 0.6, n2(vec2(TIME * 0.7, 2.0)));
	vec2 w = p + vec2(shake, 0.0);
	if (side > 3.5) {
		c = mix(cloth_a.rgb, cloth_b.rgb, step(0.5, fract(p.x / 1.25))) * (0.5 + 0.5 * wear);
	} else if (p.y < BOOKS) {   // the books. nobody has read them
		float i = floor(p.y / 0.65);
		float y = fract(p.y / 0.65) * 0.65;
		float off = 0.5 * (h1(vec2(i, 9.0 + side)) - 0.5);
		vec3 cover = PAINT[int(h1(vec2(i, 6.0)) * 4.99)] * 0.75;
		float edge = min(y, 0.65 - y);
		if (mod(i + side, 2.0) < 0.5) {   // the pages' side
			c = vec3(0.34, 0.29, 0.19) * (0.65 + 0.35 * n2(vec2(p.x * 0.5, p.y * 60.0)));
			c = mix(cover, c, smoothstep(0.07, 0.09, edge));
		} else {
			c = cover * (0.7 + 0.5 * wear) * (0.6 + 0.4 * smoothstep(0.0, 0.22, edge));
			float gold = min(abs(abs(p.x - off) - 3.4) - 0.06, sd_box(vec2(p.x - off, y - 0.325), vec2(1.6, 0.11), 0.02));
			float word = abs(p.x - off) < 2.0 ? step(0.35, n2(vec2((p.x - off) * 7.0, i * 5.0))) : 1.0;
			c = mix(c, vec3(0.45, 0.30, 0.08), in_it(gold, soft) * word);
		}
		c *= 0.25 + 0.75 * smoothstep(0.0, 0.05, edge);
	} else if (p.y < 6.1) {   // two feet, and the dark between them
		vec2 q = vec2(abs(w.x) - 2.4, w.y - BOOKS);
		float foot = abs(q.x) - mix(1.75, 1.05, smoothstep(0.2, 2.6, q.y));
		vec3 flesh = skin.rgb * (0.5 + 0.7 * wear);
		for (int k = 0; k < 5; k++) {
			float r = k == 0 ? 0.52 : 0.40 - 0.035 * float(k);
			vec2 t = q - vec2(k == 0 ? -1.22 : -0.42 + (float(k) - 1.0) * 0.60, r * 0.9);
			foot = melt(foot, length(t) - r, 0.06);
			flesh = mix(flesh, flesh * 0.45, in_it(abs(length(t) - r) - 0.03, 0.04) * smoothstep(0.75, 0.55, q.y));
			flesh = mix(flesh, vec3(0.40, 0.32, 0.22), in_it(length((t - vec2(0.0, r * 0.30)) * vec2(1.0, 1.25)) - r * 0.50, soft));
		}
		flesh *= 0.55 + 0.6 * smoothstep(0.0, -0.45, foot);
		float vein = abs(q.x - 0.3 * sin(q.y * 2.2) - 0.2) - 0.05;   // it's an effort
		flesh = mix(flesh, skin.rgb * vec3(0.7, 1.3, 1.3), in_it(vein, 0.05) * smoothstep(0.9, 1.5, q.y) * 0.5);
		c = mix(vec3(0.012, 0.012, 0.018), flesh, in_it(foot, soft));
		shine = flesh * in_it(foot, soft) * 0.20;
	} else {   // the pyjamas, with people in
		float stripe = smoothstep(-px, px, (abs(fract(w.x / 1.25) - 0.5) - 0.25) * 1.25);
		float fold = 0.82 + 0.18 * sin(w.x * 1.7 + 0.8 * sin(w.y * 0.9));
		c = mix(cloth_a.rgb, cloth_b.rgb, stripe) * (0.55 + 0.6 * wear) * fold;
		c *= 0.35 + 0.65 * smoothstep(0.0, 0.10, abs(w.y - 6.45));
		float legs = max(abs(w.x) - 0.07, w.y - 8.0);
		c = mix(c, vec3(0.012, 0.012, 0.018), in_it(legs, soft));
		c *= 1.0 - 0.6 * in_it(abs(w.y - 8.2) - 0.06, soft);
		vec2 id = vec2(floor(w.x / 2.5 + 0.5), floor((w.y - 8.5) / 3.0));
		vec2 q = vec2(w.x - id.x * 2.5, w.y - 8.5 - id.y * 3.0 - 1.45);
		float a = h1(id + side * 5.0 + 2.0);
		if (abs(id.x) < 0.5 && id.y > -0.5 && id.y < 1.5) {   // the buttons
			float b = length(q) - 0.42;
			c *= 1.0 - 0.5 * in_it(b - 0.05, 0.10);
			c = mix(c, vec3(0.36, 0.34, 0.26) * (0.6 + 0.5 * smoothstep(0.0, 0.08, abs(b + 0.12))), in_it(b, soft));
			c = mix(c, vec3(0.02), in_it(length(abs(q) - 0.12) - 0.055, soft));
		} else if (abs(id.x) < 1.5 && id.y > -0.5 && id.y < 1.5) {
			float win = sd_box(q, vec2(0.80, 1.05), 0.06);
			c = mix(c, vec3(0.30, 0.31, 0.28) * (0.6 + 0.5 * wear), in_it(win - 0.10, soft));
			float is_in = in_it(win, soft);
			if (is_in > 0.0) {
				vec3 look = normalize(-VIEW);
				vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
				vec2 deep = q + behind(into, 0.4);
				vec3 seen = lamp.rgb * (0.22 + 0.55 * exp(-dot(deep - vec2(0.2, 0.7), deep - vec2(0.2, 0.7))));
				seen *= 0.8 + 0.2 * step(0.5, fract(deep.x / 0.4));
				vec2 m = deep - vec2(0.25 * (a - 0.5), -1.05);   // the chair, and them on it: the head doesn't fit
				float chair = max(abs(m.x) - 0.32, abs(m.y - 0.55) - 0.04);
				chair = min(chair, max(abs(abs(m.x) - 0.27) - 0.035, m.y - 0.55));
				chair = min(chair, max(abs(m.x - 0.28) - 0.035, m.y - 1.1));
				float who = somebody((m - vec2(0.0, 0.58)) / 1.75, fract(a * 13.0), TIME * 0.2) * 1.75;
				seen *= 1.0 - 0.94 * in_it(min(chair, who), max(soft, 0.02));
				shine = seen * is_in;
				c = mix(c, vec3(0.006), is_in);
			}
		}
	}
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.08;
	EMISSION = shine + c * 0.13 + EDGE * top_line(p, UV2, side, px);
}
