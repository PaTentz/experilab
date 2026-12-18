shader_type spatial;
// A good old house, built the wrong way up: its door and steps at the top, its roof on the street, and
// whoever lives there walks on the ceiling. On top: what's under a house.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 brick_a : source_color = vec4(0.55, 0.30, 0.05, 1.0);
uniform vec4 brick_b : source_color = vec4(0.36, 0.17, 0.03, 1.0);
uniform vec4 trim : source_color = vec4(0.50, 0.47, 0.34, 1.0);
uniform vec4 slate : source_color = vec4(0.04, 0.11, 0.15, 1.0);
uniform vec4 front_door : source_color = vec4(0.02, 0.34, 0.28, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.15;

const vec3 BULB[4] = {vec3(1.0, 0.46, 0.12), vec3(1.0, 0.15, 0.38), vec3(0.05, 0.80, 0.52), vec3(1.0, 0.55, 0.14)};
const float STOREY = 2.95;

// the ground it was torn out of: earth, roots, pipes, somebody
vec3 under(vec2 p, float px, out float shine) {
	shine = 0.0;
	vec3 c = mix(vec3(0.045, 0.022, 0.010), vec3(0.17, 0.085, 0.035), smoothstep(0.3, 0.7, fbm(p * 1.4)));
	float root = abs(n2(p * 0.7 + 1.5 * n2(p * 0.9)) - 0.5) - 0.018 - 0.02 * n2(p);
	c = mix(c, vec3(0.30, 0.19, 0.09) * (0.6 + 0.6 * n2(p * 9.0)), in_it(root, px));
	vec2 cell = floor(p / 3.2);
	float a = h1(cell + 60.0);
	vec2 q = (fract(p / 3.2) - 0.5) * 3.2 - (h2(cell + 9.0) - 0.5) * 1.4;
	float turn = a * 40.0;
	q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * q;
	if (a < 0.40) {   // a skull
		float skull = melt(length(q * vec2(1.0, 0.92)) - 0.38, sd_box(q - vec2(0.0, -0.40), vec2(0.20, 0.15), 0.06), 0.12);
		float holes = min(length(vec2(abs(q.x) - 0.15, q.y + 0.04)) - 0.10, length(q - vec2(0.0, -0.22)) - 0.05);
		holes = min(holes, max(abs(fract(q.x * 9.0) - 0.5) / 9.0 - 0.008, abs(q.y + 0.46) - 0.07));
		c = mix(c, vec3(0.62, 0.55, 0.36) * (0.7 + 0.4 * n2(q * 6.0)), in_it(skull, px));
		c = mix(c, vec3(0.01), in_it(max(holes, skull), px));
	} else if (a < 0.60) {   // a bone
		float bone = min(sd_line(q, vec2(-0.5, 0.0), vec2(0.5, 0.0)) - 0.07, length(vec2(abs(q.x) - 0.54, abs(q.y) - 0.07)) - 0.09);
		c = mix(c, vec3(0.58, 0.50, 0.32), in_it(bone, px));
	} else if (a < 0.78) {   // a pipe, cut off
		float r = length(q) - 0.42;
		c = mix(c, vec3(0.20, 0.10, 0.04), in_it(r, px));
		c = mix(c, vec3(0.005), in_it(r + 0.10, px));
		shine = in_it(r + 0.10, px) * 0.22 * (0.6 + 0.4 * sin(TIME * 0.8 + a * 20.0));
	}
	return c;
}

void fragment() {
	float side = floor(COLOR.g * 10.0 + 0.5);
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 0.8 + side * 6.0);
	vec3 paint = trim.rgb * (0.55 + 0.6 * grime);
	vec3 c;
	vec3 shine = vec3(0.0);
	float rough = 0.8;
	if (side > 3.5) {
		float e = max(px, 0.04);
		NORMAL = tilted(NORMAL, TANGENT, BINORMAL, fbm(p * 1.4) * 0.35, fbm((p + vec2(e, 0.0)) * 1.4) * 0.35, fbm((p + vec2(0.0, e)) * 1.4) * 0.35, e);
		float pipe;
		c = under(p, px, pipe);
		shine = vec3(0.04, 0.80, 0.50) * pipe;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		c = mix(c, paint, in_it(edge - 0.45, px));
		shine += vec3(1.0, 0.46, 0.06) * in_it(abs(edge - 0.10) - 0.045, px);
	} else {
		vec2 q = vec2(p.x, UV2.y - p.y);   // up is down
		vec2 s = q / vec2(0.62, 0.24);
		s.x += 0.5 * mod(floor(s.y), 2.0);
		float gap = -sd_box((fract(s) - 0.5) * vec2(0.62, 0.24), vec2(0.29, 0.10), 0.02);
		float seen = clamp(1.5 - px * 12.0, 0.0, 1.0);   // (far off: only their average)
		c = mix(brick_a.rgb, brick_b.rgb, mix(0.5, h1(floor(s) + side), seen)) * (0.5 + 0.9 * grime);
		c *= mix(0.85, smoothstep(-0.02, 0.02 + px, gap) * 0.6 + 0.4, seen);
		c *= 1.0 - 0.5 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.1, p.y * 0.15) + 2.0));
		if (q.y > 3.0 && q.y < 11.85) {   // three floors of windows
			vec2 id = vec2(floor(q.x / 3.1 + 0.5), floor((q.y - 3.0) / STOREY));
			vec2 w = vec2(q.x - id.x * 3.1, q.y - 3.0 - id.y * STOREY - 0.60);
			float a = h1(id + vec2(side * 9.0, 4.0));
			if (abs(id.x) < 2.5) {
				c = mix(c, paint, in_it(sd_box(w - vec2(0.0, 0.95), vec2(0.88, 1.12), 0.05), px));
				float g = in_it(sd_arch(w, 0.68, 1.95), px);
				float bar = in_it(min(abs(w.x), abs(w.y - 1.15)) - 0.035, px);
				vec3 room = curtain(w, vec2(1.36, 1.95), BULB[int(a * 3.99)], fract(a * 23.0), TIME, px);
				shine = room * brightness * step(0.16, fract(a * 9.1)) * g * (1.0 - bar);
				c = mix(c, mix(vec3(0.012, 0.018, 0.025), trim.rgb * 0.6, bar), g);
				rough = mix(rough, 0.5, g * (1.0 - bar));
				c = mix(c, vec3(0.16, 0.06, 0.02), in_it(sd_box(w - vec2(0.0, -0.18), vec2(0.82, 0.14), 0.02), px));   // flowers. They grow down. Up.
				vec2 fl = vec2((fract(w.x / 0.27) - 0.5) * 0.27, w.y - 0.10 - 0.10 * h1(vec2(floor(w.x / 0.27), a * 50.0)));
				float in_box = step(abs(w.x), 0.80);
				c = mix(c, vec3(0.04, 0.16, 0.03), in_it(max(abs(fl.x) - 0.02, abs(fl.y + 0.12) - 0.12), px) * in_box);
				vec3 petal = BULB[int(fract(a * 5.0) * 3.99)];
				float bud = in_it(length(fl) - 0.075, px) * in_box;
				c = mix(c, petal, bud);
				shine = mix(shine, petal * 0.25, bud);
			}
		} else if (q.y >= 11.85) {   // the gutter, the slates, the little windows in the roof
			float row = floor(q.y / 0.42);
			float x = q.x / 0.5 + 0.5 * mod(row, 2.0);
			vec2 r = vec2((fract(x) - 0.5) * 0.5, fract(q.y / 0.42) * 0.42);
			float hem = 0.45 + 0.55 * smoothstep(0.0, 0.10, r.y - 1.6 * r.x * r.x);
			c = slate.rgb * (0.6 + 0.9 * mix(0.5, h1(vec2(floor(x), row + side * 20.0)), seen)) * mix(0.85, hem, seen);
			rough = 0.5;
			float i = floor(q.x / 5.0 + 0.5);
			vec2 w = vec2(q.x - i * 5.0, q.y - 12.35);
			float gable = max(max(abs(w.x) + w.y * 0.75 - 1.75, -w.y), abs(w.x) - 1.05);
			c = mix(c, paint, in_it(gable, px));
			w.y -= 0.15;
			float a = h1(vec2(i, side + 70.0));
			float g = in_it(sd_arch(w, 0.55, 1.15), px);
			shine = curtain(w, vec2(1.1, 1.15), BULB[int(a * 3.99)], a, TIME, px) * brightness * g * in_it(0.03 - abs(w.x), px);
			c = mix(c, vec3(0.015), g);
			float gutter = q.y - 11.98;
			c = mix(c, vec3(0.16, 0.20, 0.15) * (0.6 + 0.8 * smoothstep(-0.1, 0.1, -gutter)), in_it(abs(gutter) - 0.13, px));
		} else {   // its front door, up there, with the steps and the lamps
			c = mix(c, paint * (0.6 + 0.3 * step(0.5, fract(q.y * 1.6))), in_it(q.y - 0.75, px));
			vec2 d = q - vec2(0.0, 0.75);
			c = mix(c, paint, in_it(sd_box(d - vec2(0.0, 1.1), vec2(1.05, 1.2), 0.04), px));
			float panel = step(0.04, abs(sd_box(vec2(abs(d.x) - 0.34, d.y - 1.0), vec2(0.22, 0.62), 0.03)));
			c = mix(c, front_door.rgb * (0.55 + 0.5 * panel), in_it(sd_box(d - vec2(0.0, 0.95), vec2(0.72, 0.98), 0.03), px));
			c = mix(c, vec3(0.70, 0.40, 0.08), in_it(length(d - vec2(0.55, 0.85)) - 0.06, px));
			float steps = max(abs(q.x) - 1.7 + 0.45 * floor(q.y / 0.25), q.y - 0.75);
			c = mix(c, trim.rgb * (0.4 + 0.7 * fract(q.y / 0.25)), in_it(steps, px));
			vec2 l = vec2(abs(q.x) - 1.55, q.y - 2.15);
			shine += vec3(1.0, 0.52, 0.14) * (in_it(sd_box(l, vec2(0.14, 0.22), 0.04), px) * 1.6 + 0.10 * exp(-length(l) * 1.8));
			vec2 w = vec2(abs(q.x) - 4.6, q.y - 1.0);
			float pane = sd_box(w - vec2(0.0, 0.75), vec2(1.5, 0.75), 0.05);
			c = mix(c, paint, in_it(pane - 0.16, px));
			float g = in_it(pane, px);
			float bar = in_it(0.04 - abs(fract(w.x) - 0.5), px);
			vec3 room = curtain(w, vec2(3.0, 1.5), BULB[0], 0.37 + 0.2 * step(0.0, q.x), TIME, px);
			shine = mix(shine, room * brightness * step(0.04, abs(fract(w.x) - 0.5)), g);
			c = mix(c, vec3(0.015), g * max(bar, 0.5));
		}
		shine += vec3(1.0, 0.46, 0.06) * in_it(abs(q.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine;
}
