shader_type spatial;
// All weathers included: every window has its own (rain, snow, sun, a storm, a night, fish), and it leaks
// out under the sill. The roof is the map of it.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 plaster : source_color = vec4(0.075, 0.095, 0.165, 1.0);
uniform vec4 trim_color : source_color = vec4(0.20, 0.17, 0.12, 1.0);
uniform vec4 lamp : source_color = vec4(0.10, 0.62, 0.95, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

float cloud(vec2 q, float a) {
	float x = q.x + 0.12 * sin(TIME * 0.3 + a * 20.0);
	float d = length(vec2(x + 0.55, q.y)) - 0.34;
	d = melt(d, length(vec2(x, q.y - 0.16)) - 0.46, 0.1);
	d = melt(d, length(vec2(x - 0.58, q.y - 0.02)) - 0.36, 0.1);
	return melt(d, sd_box(vec2(x, q.y + 0.18), vec2(0.8, 0.14), 0.12), 0.1);
}

float fish(vec2 q) {
	float body = length(q * vec2(1.0, 1.9)) - 0.17;
	float tail = max(abs(q.y) - (q.x - 0.12) * 0.8, q.x - 0.29);
	tail = max(tail, 0.12 - q.x);
	return min(body, tail);
}

vec3 weather(vec2 q, float kind, float a, float px) {
	float t = TIME;
	vec3 sky;
	if (kind < 1.0) {   // rain
		sky = mix(vec3(0.02, 0.07, 0.14), vec3(0.05, 0.22, 0.34), smoothstep(-1.2, 1.2, q.y));
		vec2 r = vec2(q.x * 7.0 + q.y * 0.8, q.y * 1.1 + t * 3.0);
		float streak = step(0.72, h1(floor(r))) * smoothstep(0.5, 0.1, abs(fract(r.x) - 0.5)) * smoothstep(0.0, 0.8, fract(r.y));
		sky += vec3(0.10, 0.45, 0.65) * streak * clamp(1.0 - px * 8.0, 0.2, 1.0);
		return mix(sky, vec3(0.09, 0.13, 0.19), in_it(cloud(q - vec2(0.0, 0.85), a), 0.03 + px));
	}
	if (kind < 2.0) {   // snow, and it's up to the sill
		sky = mix(vec3(0.07, 0.17, 0.24), vec3(0.05, 0.10, 0.22), smoothstep(-1.2, 1.2, q.y));
		for (int i = 0; i < 2; i++) {
			float k = float(i);
			vec2 s = (q + vec2(0.15 * sin(t * 0.6 + q.y * 2.0 + k), t * (0.35 + 0.15 * k))) * (4.0 + 2.0 * k);
			vec2 o = (h2(floor(s) + k * 9.0) - 0.5) * 0.6;
			sky += vec3(0.32, 0.44, 0.50) * in_it(length(fract(s) - 0.5 - o) - 0.13, 0.05 + px * 5.0);
		}
		float heap = q.y + 0.85 + 0.12 * sin(q.x * 2.3 + a * 9.0);
		return mix(sky, vec3(0.30, 0.42, 0.50), in_it(heap, px));
	}
	if (kind < 3.0) {   // a good day
		sky = mix(vec3(0.75, 0.30, 0.06), vec3(0.05, 0.36, 0.50), smoothstep(-1.0, 1.0, q.y));
		vec2 s = q - vec2(0.15, 0.15);
		float ray = in_it(abs(fract(atan(s.y, s.x) / TAU * 10.0 + t * 0.06) - 0.5) * 0.6 - 0.10, 0.04) * step(0.5, length(s)) * smoothstep(1.1, 0.6, length(s));
		sky = mix(sky, vec3(1.0, 0.55, 0.05), ray * 0.7);
		sky = mix(sky, vec3(1.0, 0.60, 0.06), in_it(length(s) - 0.44, px));
		float face = min(length(vec2(abs(s.x) - 0.15, s.y - 0.08)) - 0.045, max(abs(length(s) - 0.24) - 0.022, s.y + 0.08));   // it's pleased
		return mix(sky, vec3(0.10, 0.03, 0.0), in_it(face, px));
	}
	if (kind < 4.0) {   // a storm: the cloud glows green from inside, slowly
		float roll = 0.5 + 0.5 * n2(vec2(t * 0.8, a * 30.0));
		sky = mix(vec3(0.05, 0.10, 0.02), vec3(0.008, 0.020, 0.030), smoothstep(-1.3, 0.6, q.y)) * (0.5 + roll);
		float bolt = abs(q.x - 0.1 + 0.35 * (n2(vec2(q.y * 3.0, floor(t * 0.35) + a * 9.0)) - 0.5)) - 0.03;
		bolt = max(bolt, q.y - 0.5);
		sky += vec3(0.65, 0.75, 0.06) * in_it(bolt, 0.02 + px) * smoothstep(0.0, 0.15, fract(t * 0.35)) * smoothstep(0.75, 0.3, fract(t * 0.35));
		float puff = cloud(q - vec2(0.0, 0.75), a);
		return mix(sky, vec3(0.015, 0.03, 0.04) + vec3(0.12, 0.22, 0.02) * roll * smoothstep(0.0, -0.35, puff), in_it(puff, 0.03 + px));
	}
	if (kind < 5.0) {   // always night: stars, a moon with a bite out of it
		sky = mix(vec3(0.16, 0.03, 0.14), vec3(0.012, 0.015, 0.06), smoothstep(-1.2, 0.8, q.y));
		vec2 s = q * 4.0;
		sky += vec3(0.6, 0.5, 0.25) * in_it(length(fract(s) - 0.5 - (h2(floor(s) + a * 50.0) - 0.5) * 0.7) - 0.06, 0.03 + px * 4.0) * step(0.5, h1(floor(s) + a * 70.0));
		float moon = max(length(q - vec2(-0.3, 0.35)) - 0.42, 0.36 - length(q - vec2(-0.08, 0.50)));
		return mix(sky, vec3(0.80, 0.62, 0.22), in_it(moon, px));
	}
	// fish
	sky = mix(vec3(0.02, 0.16, 0.15), vec3(0.04, 0.30, 0.26), smoothstep(-1.2, 1.2, q.y));
	vec2 s = vec2(q.x * 1.4, q.y * 1.1 + t * 0.9 + 0.4 * h1(vec2(floor(q.x * 1.4), a)));
	vec2 id = floor(s);
	vec2 f = (fract(s) - 0.5) / vec2(1.4, 1.1);
	float way = t * 2.0 * (h1(id + a) - 0.5) + h1(id) * TAU;
	f = mat2(vec2(cos(way), -sin(way)), vec2(sin(way), cos(way))) * f;
	sky = mix(sky, mix(vec3(1.0, 0.40, 0.05), vec3(1.0, 0.25, 0.45), step(0.5, h1(id + 4.0))), in_it(fish(f), px) * step(0.25, h1(id + 7.0)));
	return mix(sky, vec3(0.05, 0.14, 0.14), in_it(cloud(q - vec2(0.0, 0.85), a), 0.03 + px));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 0.8 + side * 8.0);
	vec3 c = plaster.rgb * (0.55 + 0.9 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.75;
	if (side > 3.5) {   // the map: lines of the same pressure, going round two middles
		float h = fbm(p * 0.22 + vec2(TIME * 0.012, 0.0)) * 5.0 + 1.6 * exp(-length(p - vec2(3.0, 2.5)) * 0.35) - 1.3 * exp(-length(p + vec2(3.2, 2.0)) * 0.4);
		float slope = max(length(vec2(dFdx(h), dFdy(h))), 1e-4);
		float iso = abs(fract(h * 2.0) - 0.5) * 0.5;
		float line = clamp(1.2 - (0.25 - iso) / slope * px * 18.0, 0.0, 1.0) * clamp(0.5 / (slope * 6.0), 0.0, 1.0);
		c *= 0.7 + 0.3 * smoothstep(0.0, 0.03 + px, 1.0 - max(abs(fract(p.x / 2.0) - 0.5), abs(fract(p.y / 2.0) - 0.5)) * 2.0);
		vec3 warm = mix(vec3(0.03, 0.22, 0.42), vec3(0.50, 0.22, 0.03), smoothstep(1.6, 3.6, h));
		c = mix(c, warm * 0.5, 0.55);
		c = mix(c, vec3(0.45, 0.42, 0.30), line * 0.7);
		shine = warm * line * 0.5 * brightness;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine += lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		vec2 cell = vec2(3.8, 3.55);
		vec2 s = vec2(p.x / cell.x, (p.y - 0.55) / cell.y);
		vec2 id = floor(s);
		vec2 q = (fract(s) - 0.5) * cell;
		float a = h1(id + side * 13.0 + 1.0);
		float kind = floor(mod(id.x * 2.0 + id.y * 3.0 + side * 1.0 + floor(a * 2.0), 6.0));
		float w = sd_box(q - vec2(0.0, 0.10), vec2(1.45, 1.22), 0.10);
		float ok = step(abs(id.x + 0.5), 2.0) * step(0.0, id.y) * step(id.y, 3.0);
		// under the sill, what comes out
		vec3 leak = kind < 1.0 ? vec3(0.04, 0.16, 0.24) : (kind < 2.0 ? vec3(0.28, 0.36, 0.42) : (kind < 3.0 ? vec3(0.32, 0.15, 0.03) : (kind < 4.0 ? vec3(0.02, 0.05, 0.03) : (kind < 5.0 ? vec3(0.10, 0.03, 0.10) : vec3(0.06, 0.20, 0.16)))));
		float below = q.y + 1.15;
		float run = smoothstep(0.42, 0.62, n2(vec2(p.x * 3.2, p.y * 0.35 + (kind < 1.0 ? TIME * 0.6 : 0.0)) + a * 20.0)) * smoothstep(-0.65, 0.0, below) * step(abs(q.x), 1.4);
		c = mix(c, leak, run * ok * step(below, 0.0) * 0.85);
		c = mix(c, trim_color.rgb * (0.6 + 0.6 * grime), in_it(abs(w - 0.10) - 0.10, px) * ok);
		float sill = sd_box(q - vec2(0.0, -1.24), vec2(1.72, 0.10), 0.03);
		c = mix(c, trim_color.rgb * 1.4, in_it(sill, px) * ok);
		float g = in_it(w, px) * ok;
		if (g > 0.0) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.12));
			vec2 deep = q + clamp(into.xy / into.z * 0.35, vec2(-0.5), vec2(0.5));
			vec3 seen = weather(deep - vec2(0.0, 0.1), kind, a, px);
			float who = somebody((deep - vec2(0.75 * sign(a - 0.5), -1.15)) / 1.15, fract(a * 29.0), TIME * 0.25) * 1.15;   // (they've got an umbrella for it somewhere)
			seen *= 1.0 - 0.92 * in_it(who, max(px, 0.02)) * step(0.45, fract(a * 3.0));
			float cross_bar = min(abs(q.x), abs(q.y - 0.1)) - 0.04;
			float bar = in_it(cross_bar, px);
			shine = seen * g * (1.0 - bar) * 0.95 * brightness;
			c = mix(c, mix(vec3(0.006), trim_color.rgb * 0.8, bar), g);
			rough = mix(rough, 0.55, g);
		}
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine;
}
