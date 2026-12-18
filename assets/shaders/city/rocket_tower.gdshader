shader_type spatial;
// One of the nine tallest buildings in town, and leaving soon: it's a rocket, the tenants are strapped in, and the
// count has been stuck on two for years.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 hull : source_color = vec4(0.215, 0.235, 0.255, 1.0);
uniform vec4 stripe : source_color = vec4(0.52, 0.20, 0.025, 1.0);
uniform vec4 lamp : source_color = vec4(0.10, 0.48, 1.0, 1.0);

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float wear = fbm(p * 0.9 + side * 8.0);
	vec3 c = hull.rgb * (0.6 + 0.6 * wear);
	vec3 shine = vec3(0.0);
	vec2 f = (0.5 - abs(fract(p / 2.5 + vec2(0.0, side > 3.5 ? 0.0 : 0.2)) - 0.5)) * 2.5;
	float seam = min(f.x, f.y);
	c *= 0.35 + 0.65 * smoothstep(0.0, 0.03 + px, seam);
	vec2 r = (fract(p / 0.3125) - 0.5) * 0.3125;
	c *= 1.0 - 0.5 * in_it(length(r) - 0.035, soft) * step(abs(seam - 0.16), 0.08) * clamp(1.0 - px * 14.0, 0.0, 1.0);
	if (side > 3.5) {   // the hatch, for whoever's last
		float d = length(p);
		c = mix(c, stripe.rgb * (0.6 + 0.6 * wear), in_it(abs(d - 3.0) - 0.30, px));
		c = mix(c, hull.rgb * 0.5, in_it(abs(d - 2.2) - 0.08, px));
		float wheel = min(abs(d - 0.9) - 0.09, max(d - 0.9, abs(sin(atan(p.y, p.x) * 2.0 + 0.6)) * d - 0.09));
		c = mix(c, stripe.rgb * 1.2, in_it(wheel, px));
	} else {
		c = mix(c, stripe.rgb * (0.55 + 0.7 * wear), in_it(abs(p.y - 13.9) - 0.35, soft));
		// the portholes: one big, four small
		vec2 m = vec2(0.0, 10.2);
		float big = 1.75;
		if (length(p - m) > 2.1) {
			m = vec2(p.x > 0.0 ? 3.25 : -3.25, p.y > 10.2 ? 11.9 : 8.5);
			big = 0.85;
		}
		vec2 q = p - m;
		float a = h1(m + side * 7.0);
		float d = length(q) - big;
		c = mix(c, hull.rgb * 1.5 * (0.6 + 0.5 * wear), in_it(d - 0.24, soft));
		float bolts = length(vec2(abs(fract(atan(q.y, q.x) / TAU * 10.0) - 0.5) * length(q) * 0.628, d - 0.12)) - 0.05;
		c *= 1.0 - 0.6 * in_it(bolts, soft);
		float is_in = in_it(d, soft);
		if (is_in > 0.0) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
			vec2 deep = q + behind(into, 0.5);
			vec3 seen = mix(lamp.rgb * 0.45, lamp.rgb * 0.12, smoothstep(0.0, big, length(deep - vec2(0.2, 0.5) * big)));
			vec2 w = deep / big - vec2(0.06 * sin(TIME * 0.9 + a * 20.0), -0.15);
			float suit = min(sd_box(w - vec2(0.0, -0.62), vec2(0.46, 0.42), 0.22), length(w - vec2(0.0, 0.10)) - 0.40);
			seen = mix(seen, vec3(0.30, 0.31, 0.30), in_it(suit * big, soft));
			float glass = length((w - vec2(0.0, 0.11)) * vec2(1.0, 1.15)) - 0.30;
			vec3 in_helmet = mix(vec3(0.75, 0.42, 0.10), vec3(0.16, 0.60, 0.24), step(0.5, a)) * 0.75;
			float blink = step(0.06, abs(fract(TIME * 0.21 + a * 5.0) - 0.5));
			float one_eye = step(a, 0.35);
			float eye = length(vec2(abs(w.x) - 0.11 * (1.0 - one_eye), (w.y - 0.15) * mix(6.0, 1.0, blink))) - mix(0.055, 0.10, one_eye);
			float mouth = sd_line(w, vec2(-0.09, -0.02), vec2(0.09, -0.02 + 0.03 * sin(TIME * 0.4 + a * 9.0))) - 0.012;
			in_helmet = mix(in_helmet, vec3(0.012), in_it(min(eye, mouth) * big, soft));
			seen = mix(seen, in_helmet, in_it(glass * big, soft));
			float belt = abs(abs(w.x) - 0.20 - 0.15 * (w.y + 0.6)) - 0.045;   // strapped in
			seen = mix(seen, stripe.rgb, in_it(max(belt, w.y + 0.30) * big, soft));
			shine = seen * is_in * 0.95;
			c = mix(c, vec3(0.006), is_in);
		}
		// the count
		vec2 k = p - vec2(0.0, 6.4);
		float box = sd_box(k, vec2(1.75, 0.95), 0.12);
		c = mix(c, vec3(0.010, 0.012, 0.014), in_it(box, soft));
		c = mix(c, hull.rgb * 1.3, in_it(abs(box) - 0.07, soft));
		float t = mod(TIME * 0.8 + side, 14.0);
		int now = t < 1.0 ? 5 : (t < 2.0 ? 4 : (t < 3.0 ? 3 : 2));
		float lit = min(digit((k - vec2(0.62, 0.0)) / 0.72, now), digit((k + vec2(0.62, 0.0)) / 0.72, 0)) * 0.72;
		float on = t > 3.0 ? 0.6 + 0.4 * smoothstep(0.0, 0.2, fract(t)) : 1.0;
		shine += vec3(1.0, 0.50, 0.06) * (in_it(lit, soft) * 1.1 + 0.10 * exp(-max(lit, 0.0) * 6.0)) * on * in_it(box, soft);
		// what it stands on: three bells, and cold breath
		vec2 b = p - vec2(clamp(floor(p.x / 3.1 + 0.5), -1.0, 1.0) * 3.1, 0.0);
		float bell = max(abs(b.x) - 0.55 - 0.75 * smoothstep(2.4, 0.2, b.y), max(b.y - 2.4, 0.25 - b.y));
		c = mix(c, vec3(0.060, 0.058, 0.062) * (0.6 + 0.8 * smoothstep(0.0, -0.5, bell)), in_it(bell, soft));
		c *= 1.0 - 0.45 * in_it(abs(fract(b.y / 0.55) - 0.5) * 0.55 - 0.03, soft) * in_it(bell, soft);
		// the fins, painted down both edges
		float fin = max(4.9 - abs(p.x) - 2.6 * smoothstep(6.6, 1.6, p.y), max(p.y - 6.6, 1.5 - p.y));
		c = mix(c, stripe.rgb * (0.55 + 0.7 * wear), in_it(fin, soft));
		c *= 1.0 - 0.6 * in_it(abs(fin) - 0.035, soft) * step(p.y, 6.6);
		float mist = smoothstep(1.7, 0.0, p.y + 1.1 * fbm(vec2(p.x * 0.6 + TIME * 0.10, p.y * 0.8 - TIME * 0.12)) - 0.3);
		c = mix(c, vec3(0.13, 0.17, 0.20), mist * 0.7);
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
	SPECULAR = 0.15;
	EMISSION = shine + c * 0.10 + EDGE * top_line(p, UV2, side, px);
}
