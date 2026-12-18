shader_type spatial;
// The hotel under the bed. The bed is as big as the house: a quilt and two pillows on top, a blanket hanging
// down its sides, and under it, between the legs, the rooms: some lit, some with eyes in the dark.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 wood : source_color = vec4(0.13, 0.055, 0.025, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.50, 0.10, 1.0);
uniform vec4 lamp_b : source_color = vec4(0.06, 0.85, 0.50, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec3 PATCH[5] = {vec3(0.030, 0.150, 0.150), vec3(0.300, 0.130, 0.020), vec3(0.200, 0.035, 0.100), vec3(0.260, 0.220, 0.130), vec3(0.045, 0.060, 0.170)};

// one patch of the quilt: its cloth, its pattern, the stitches round it
vec3 quilt(vec2 p, float px, out float puff) {
	vec2 id = floor(p / 2.0);
	vec2 q = (fract(p / 2.0) - 0.5) * 2.0;
	float a = h1(id + 40.0);
	float b = h1(id + 71.0);
	vec3 c = PATCH[int(a * 4.99)];
	vec3 other = PATCH[int(b * 4.99)];
	float mark;
	if (b < 0.3) {
		mark = length(fract(p / 0.5) - 0.5) * 0.5 - 0.12;
	} else if (b < 0.55) {
		mark = abs(fract((p.x + p.y) / 0.6) - 0.5) * 0.6 - 0.10;
	} else if (b < 0.8) {
		mark = abs(length(q) - 0.50) - 0.10;
	} else {   // a small skull
		mark = min(length(q - vec2(0.0, 0.08)) - 0.38, sd_box(q + vec2(0.0, 0.32), vec2(0.19, 0.16), 0.04));
		mark = max(mark, 0.11 - length(vec2(abs(q.x) - 0.15, q.y - 0.06)));
	}
	c = mix(c, mix(other, vec3(0.34, 0.29, 0.18), 0.5), in_it(mark, px) * 0.8);
	float edge = 1.0 - max(abs(q.x), abs(q.y));
	float along = abs(q.x) > abs(q.y) ? p.y : p.x;
	float stitch = in_it(max(abs(edge - 0.10) - 0.014, abs(fract(along / 0.16) - 0.5) * 0.16 - 0.05), px);
	c = mix(c, vec3(0.50, 0.43, 0.28), stitch * 0.8);
	puff = smoothstep(0.0, 0.35, edge) * 0.16;
	return c * mix(0.45, 1.0, smoothstep(0.0, 0.16, edge)) * (0.75 + 0.4 * fbm(p * 2.0));
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float e = max(px, 0.03);
	vec3 shine = vec3(0.0);
	vec3 c;
	float rough = 0.9;
	float h;
	float h_u;
	float h_v;
	if (side > 3.5) {
		c = quilt(p, px, h);
		quilt(p + vec2(e, 0.0), px, h_u);
		quilt(p + vec2(0.0, e), px, h_v);
		vec2 q = vec2(abs(p.x) - 3.7, p.y - 5.2);
		float pillow = sd_box(q, vec2(3.2, 1.9), 0.7);
		float sheet = 2.6 - p.y;   // folded back under the pillows
		vec3 linen = vec3(0.42, 0.37, 0.27) * (0.7 + 0.4 * fbm(p * vec2(0.8, 2.0)));
		c = mix(c, linen * 0.75, in_it(sheet, px));
		c = mix(c, linen * (0.45 + 0.6 * smoothstep(0.0, 0.8, -pillow)), in_it(pillow, px));
		c *= 1.0 - 0.5 * smoothstep(0.4, 0.0, abs(pillow - 0.1)) * step(0.0, pillow) * step(sheet, 0.0);
		c = mix(c, vec3(0.16, 0.10, 0.03), smoothstep(0.60, 0.70, fbm(p * 0.8 + 12.0)) * 0.6);   // (best not to ask)
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		float hang = 2.15 + 0.35 * sin(p.x * 0.9 + side) + 0.15 * sin(p.x * 2.3 + side * 3.0);
		float cloth = hang - p.y;
		if (p.y > 1.9) {
			float fold = sin(p.x * 3.1 + 1.5 * sin(p.x * 0.7) + side);
			c = quilt(vec2(p.x, p.y - 6.0), px, h);
			quilt(vec2(p.x + e, p.y - 6.0), px, h_u);
			quilt(vec2(p.x, p.y + e - 6.0), px, h_v);
			h += 0.10 * fold;
			h_u += 0.10 * sin((p.x + e) * 3.1 + 1.5 * sin((p.x + e) * 0.7) + side);
			h_v += 0.10 * fold;
			c *= 0.75 + 0.35 * fold;
			float fringe = max(cloth, abs(fract(p.x / 0.22) - 0.5) * 0.22 - 0.06 - 0.2 * max(0.18 + cloth, 0.0));
			c = mix(c, vec3(0.45, 0.30, 0.06), in_it(abs(cloth + 0.16) - 0.05, px));
			fringe = in_it(p.y > hang + 0.10 ? -1.0 : fringe, px);
			c *= fringe;
			c = mix(wood.rgb * 0.15, c, fringe);
			shine = lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
		} else {   // under the bed
			vec2 id = vec2(floor(p.x / 2.0), side);
			vec2 q = vec2((fract(p.x / 2.0) - 0.5) * 2.0, p.y);
			float a = h1(id + 5.0);
			float b = h1(id + 23.0);
			vec3 bulb = mix(lamp.rgb, lamp_b.rgb, step(0.62, b));
			c = wood.rgb * 0.25 * (0.6 + 0.6 * fbm(p * vec2(1.0, 5.0)));
			if (a < 0.62) {
				float w = sd_box(q - vec2(0.0, 0.90), vec2(0.66, 0.72), 0.10);
				vec3 in_room = curtain(q - vec2(0.0, 0.18), vec2(1.32, 1.44), bulb.rgb * 0.75, a * 1.6, TIME * 0.7, px);
				shine = in_room * in_it(w, px) * brightness;
				c = mix(c, wood.rgb * 1.6, in_it(abs(w - 0.05) - 0.06, px));
			} else {   // somebody's awake in there
				float y = 0.5 + 0.9 * b;
				float apart = 0.10 + 0.12 * fract(b * 9.0);
				float shut = smoothstep(0.94, 1.0, sin(TIME * (0.5 + b) + a * 60.0));
				vec2 eye = vec2(abs(q.x - 0.3 * sin(TIME * 0.2 + a * 20.0)) - apart, (q.y - y) / max(1.0 - shut, 0.05));
				shine = bulb * in_it(length(eye) - apart * 0.55, px) * step(0.02, length(eye * vec2(2.2, 0.8)) - apart * 0.3) * brightness;
			}
			float leg = abs(abs(p.x) - 7.55) - 0.42;
			float in_leg = in_it(leg, px);
			c = mix(c, wood.rgb * (0.7 + 0.7 * fbm(p * vec2(6.0, 0.8))), in_leg);
			shine *= 1.0 - in_leg;
			c *= 0.55 + 0.45 * smoothstep(1.9, 1.0, p.y);
			h = 0.0;
			h_u = 0.0;
			h_v = 0.0;
		}
	}
	NORMAL = tilted(NORMAL, TANGENT, BINORMAL, h, h_u, h_v, e);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.1;
	EMISSION = shine;
}
