shader_type spatial;
// Flats in a morgue: one drawer each. Now and then one slides open, and there lie two feet with a tag on
// the toe, and a reading lamp.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 steel : source_color = vec4(0.115, 0.135, 0.150, 1.0);
uniform vec4 lamp : source_color = vec4(0.08, 0.72, 0.85, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec2 DRAWER = vec2(2.2, 1.42);
const vec3 BULB[4] = {vec3(1.0, 0.48, 0.09), vec3(1.0, 0.62, 0.20), vec3(0.06, 0.80, 0.62), vec3(1.0, 0.20, 0.45)};
const vec3 SKIN[4] = {vec3(0.46, 0.33, 0.22), vec3(0.22, 0.38, 0.17), vec3(0.22, 0.34, 0.40), vec3(0.40, 0.20, 0.28)};

vec3 plate(vec2 p, float px) {
	float brushed = n2(vec2(p.x * 0.8, p.y * 40.0)) * clamp(1.0 - px * 20.0, 0.0, 1.0);
	return steel.rgb * (0.75 + 0.35 * fbm(p * 1.1) + 0.20 * brushed);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c = plate(p, px);
	vec3 shine = vec3(0.0);
	float metal = 0.35;
	float rough = 0.55;
	if (side > 3.5) {   // the lid, with a tag painted on it
		vec2 q = abs(fract(p / 4.0) - 0.5) * 4.0;
		float seam = 2.0 - max(q.x, q.y);
		c *= 0.4 + 0.6 * smoothstep(0.02, 0.06 + px, seam);
		c = mix(c, steel.rgb * 2.2, in_it(length(q - 1.75) - 0.06, px));
		float frost = smoothstep(0.50, 0.72, fbm(p * 0.6 + 3.0));
		c = mix(c, vec3(0.24, 0.34, 0.37), frost * 0.55);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		vec2 s = vec2(p.x / DRAWER.x + 0.5, (p.y - 0.35) / DRAWER.y);
		vec2 id = floor(s);
		vec2 q = (fract(s) - 0.5) * DRAWER;
		if (abs(id.x) < 3.5 && id.y >= 0.0 && id.y < 8.0) {
			float a = h1(id + side * 19.0 + 2.0);
			float b = h1(id + side * 7.0 + 33.0);
			float gap = sd_box(q, DRAWER * 0.5 - 0.06, 0.06);
			c *= mix(0.10, 1.0, in_it(gap, px));
			c *= 0.8 + 0.5 * smoothstep(-0.10, 0.0, gap) * step(0.0, q.y);
			// its front slides away to the side: some stay open, some never do
			float t = sin(TIME * (0.10 + 0.12 * b) + a * 70.0);
			float open = a < 0.30 ? 1.0 : (a < 0.62 ? smoothstep(0.35, 0.60, t) : 0.0);
			float hole = max(sd_box(q, DRAWER * 0.5 - 0.10, 0.05), q.x - (DRAWER.x * 0.5 - 0.1) + (1.0 - open) * (DRAWER.x - 0.2));
			float in_hole = in_it(hole, px);
			if (open > 0.01 && hole < px) {
				vec3 bulb = BULB[int(fract(a * 17.0) * 3.99)];
				float glow = exp(-length(q - vec2(0.62, 0.36)) * 1.2);
				vec3 room = bulb * (0.10 + 0.85 * glow) * (0.75 + 0.25 * step(0.06, abs(fract(q.x / 0.7) - 0.5)));
				room += bulb * in_it(length(q - vec2(0.70, 0.44)) - 0.075, px) * 0.8;
				// a blanket, and two feet under it, toes up
				vec2 f = vec2(q.x + 0.12, q.y + 0.16);
				float wiggle = 0.06 * sin(TIME * 2.2 + a * 50.0) * step(0.5, fract(a * 31.0));
				float left = length((f - vec2(-0.21 - wiggle, 0.0)) * vec2(1.55, 1.0)) - 0.31;
				float right = length((f - vec2(0.21 + wiggle, 0.0)) * vec2(1.55, 1.0)) - 0.31;
				float foot = min(left, right);
				float toes = 10.0;
				for (int i = 0; i < 4; i++) {
					float x = (float(i) - 1.5) * 0.095;
					toes = min(toes, length(f - vec2(-0.21 - wiggle + x, 0.34 - 0.35 * abs(x + 0.04))) - (i == 3 ? 0.065 : 0.045));
					toes = min(toes, length(f - vec2(0.21 + wiggle + x, 0.34 - 0.35 * abs(x - 0.04))) - (i == 0 ? 0.065 : 0.045));
				}
				vec3 skin = SKIN[int(fract(a * 23.0) * 3.99)];
				float in_foot = in_it(min(foot, toes), max(px, 0.008));
				room = mix(room, skin * (0.35 + 1.1 * glow) * (0.75 + 0.25 * smoothstep(0.0, -0.12, min(foot, toes))), in_foot);
				float sheet = q.y + 0.40 + 0.05 * sin(q.x * 7.0 + a * 9.0);
				room = mix(room, vec3(0.34, 0.30, 0.22) * (0.3 + 0.8 * glow) * (0.8 + 0.2 * sin(q.x * 21.0 + a * 30.0)), in_it(sheet, px));
				// the tag
				vec2 g = f - vec2(0.21 + wiggle - 0.16, 0.26);
				float sway = 0.25 * sin(TIME * 1.3 + a * 20.0);
				g = mat2(vec2(cos(sway), -sin(sway)), vec2(sin(sway), cos(sway))) * g;
				float tag = min(sd_box(g + vec2(0.0, 0.24), vec2(0.09, 0.13), 0.02), max(abs(g.x) - 0.008, abs(g.y + 0.06) - 0.06));
				room = mix(room, vec3(0.55, 0.46, 0.26) * (0.4 + glow), in_it(tag, max(px, 0.006)));
				shine = room * in_hole * brightness;
				c = mix(c, vec3(0.0), in_hole);
				metal *= 1.0 - in_hole;
			}
			// the front: a handle, a name, a light that says somebody's home
			float shown = (1.0 - in_hole) * step(gap, 0.0);
			float grip = min(abs(sd_box(q - vec2(0.0, -0.18), vec2(0.30, 0.07), 0.06)) - 0.022, 10.0);
			c = mix(c, steel.rgb * 2.6, in_it(grip, px) * shown);
			float name = sd_box(q - vec2(0.0, 0.22), vec2(0.34, 0.13), 0.01);
			float line = max(abs(fract(q.y / 0.08) - 0.5) * 0.08 - 0.014, abs(q.x) - 0.26 + 0.14 * h1(vec2(floor(q.y / 0.08), a)));
			c = mix(c, mix(vec3(0.40, 0.35, 0.22), vec3(0.05), in_it(line, px)), in_it(name, px) * shown);
			float home = length(q - vec2(0.86, 0.44)) - 0.045;
			shine += (b > 0.25 ? vec3(0.10, 0.9, 0.40) : vec3(1.0, 0.45, 0.03)) * in_it(home, px) * 1.2 * shown;
		} else {
			float rivet = length((fract(p / 0.71) - 0.5) * 0.71) - 0.04;
			c = mix(c, steel.rgb * 2.2, in_it(rivet, px));
		}
		float drip = smoothstep(0.58, 0.80, n2(vec2(p.x * 2.6, p.y * 0.15) + side * 11.0));
		c = mix(c, c * vec3(0.55, 0.50, 0.40), drip * 0.7);
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
