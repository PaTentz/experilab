shader_type spatial;
// Grandma knitted this one, and isn't finished: the top row is still on the needle. The moths moved in first.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 lamp : source_color = vec4(1.0, 0.50, 0.10, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec2 STITCH = vec2(0.40, 0.34);
const vec3 WOOL[5] = {vec3(0.30, 0.035, 0.085), vec3(0.42, 0.22, 0.025), vec3(0.025, 0.170, 0.160), vec3(0.42, 0.36, 0.24), vec3(0.075, 0.050, 0.140)};

// a skull, 9 stitches wide and 9 high, row by row from the bottom
float skull(vec2 at) {
	const int ROWS[9] = {84, 84, 124, 254, 471, 403, 403, 254, 124};
	ivec2 i = ivec2(floor(at));
	if (i.x < 0 || i.x > 8 || i.y < 0 || i.y > 8) {
		return 0.0;
	}
	return float((ROWS[i.y] >> i.x) & 1);
}

// which wool a stitch is made of
vec3 wool(vec2 id, float turn) {
	float r = mod(id.y, 40.0);
	vec3 c = WOOL[0];
	if (r < 3.0) {
		c = WOOL[3];
	} else if (r < 6.0) {
		c = mod(id.x + id.y, 2.0) < 1.0 ? WOOL[1] : WOOL[2];
	} else if (r < 8.0) {
		c = WOOL[3];
	} else if (r < 21.0) {
		c = mix(WOOL[2], WOOL[3], skull(vec2(mod(id.x + 5.0 + turn, 13.0) - 2.0, r - 10.0)));
	} else if (r < 23.0) {
		c = WOOL[1];
	} else if (r < 32.0) {   // zigzag
		float z = abs(mod(id.x + turn, 10.0) - 5.0);
		c = abs(r - 23.0 - z * 1.0 - 1.5) < 1.6 ? WOOL[1] : WOOL[0];
	} else if (r < 34.0) {
		c = WOOL[3];
	} else {
		c = mod(id.x, 4.0) < 1.0 && mod(r, 2.0) < 1.0 ? WOOL[3] : WOOL[4];
	}
	return c * (0.80 + 0.4 * h1(id + 60.0));
}

// the stitches' height: two slanting threads each, like a V
float knit(vec2 p) {
	vec2 q = vec2((fract(p.x / STITCH.x) - 0.5) * STITCH.x, p.y);
	float y = fract((p.y - abs(q.x) * 0.95) / STITCH.y) - 0.5;
	float thread = sqrt(max(0.0, 1.0 - y * y * 4.0)) * smoothstep(0.0, 0.05, abs(q.x)) * smoothstep(0.5 * STITCH.x, 0.5 * STITCH.x - 0.05, abs(q.x));
	return thread * 0.075;
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float e = max(px, 0.02);
	float near = clamp(1.3 - px * 9.0, 0.0, 1.0);
	vec3 shine = vec3(0.0);
	vec3 c;
	vec2 k = p;
	float turn = side * 4.0;
	if (side > 3.5) {   // knitted round and round
		float r = max(abs(p.x), abs(p.y));
		k = vec2(abs(p.x) > abs(p.y) ? p.y : p.x, r);
	}
	vec2 id = vec2(floor(k.x / STITCH.x), floor((k.y - abs((fract(k.x / STITCH.x) - 0.5) * STITCH.x) * 0.95) / STITCH.y));
	c = wool(side > 3.5 ? id + vec2(0.0, 5.0) : id, turn);
	float h = knit(k);
	c *= mix(0.80, 0.30 + 0.80 * h / 0.075, near);
	c *= 0.80 + 0.35 * fbm(p * 1.5);
	float fuzz = n2(p * 40.0) * near;
	c *= 0.85 + 0.3 * fuzz;
	float hh = h * near;
	float hu = knit(k + vec2(e, 0.0)) * near;
	float hv = knit(k + vec2(0.0, e)) * near;
	if (side > 3.5) {
		hu = hh;
		hv = hh;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		vec2 b = vec2(length(p) - 1.5, 0.0);   // the button in the middle
		float holes = length(abs(p) - 0.42) - 0.20;
		vec3 button = vec3(0.40, 0.20, 0.03) * (0.7 + 0.5 * smoothstep(0.0, 0.3, abs(b.x + 0.3)));
		c = mix(c, mix(button, vec3(0.01), in_it(holes, px)), in_it(b.x, px));
		c *= 1.0 - 0.5 * smoothstep(0.35, 0.0, b.x) * step(0.0, b.x);
		shine = lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		// windows: holes the moths made, light in them, threads hanging across
		vec2 s = vec2(p.x / 3.6 + 0.5 * mod(floor(p.y / 3.4), 2.0), p.y / 3.4);
		vec2 w = floor(s);
		float a = h1(w + side * 23.0 + 5.0);
		vec2 q = (fract(s) - 0.5) * vec2(3.6, 3.4) - (h2(w + side) - 0.5) * 0.7;
		float ragged = 0.22 * n2(q * 3.0 + a * 40.0) + 0.10 * n2(q * 9.0 + a * 9.0);
		float hole = length(q * vec2(1.0, 0.8 + 0.3 * a)) - 0.62 - 0.35 * fract(a * 7.0) + ragged;
		float ok = step(0.35, a) * step(abs(p.x - q.x), 6.4) * step(1.0, p.y - q.y) * step(p.y - q.y, 12.5);
		hole = mix(10.0, hole, ok);
		float g = in_it(hole, px);
		if (g > 0.0) {
			vec3 bulb = fract(a * 5.0) < 0.6 ? lamp.rgb : vec3(0.06, 0.78, 0.60);
			vec3 room = bulb * (0.30 + 0.75 * exp(-length(q - vec2(0.0, 0.4)) * 1.3));
			float who = somebody((q + vec2(0.1, 0.85)) / 1.35, fract(a * 37.0), TIME * 0.4) * 1.35;
			room *= 1.0 - 0.93 * in_it(who, max(px, 0.02));
			// the moth: it eats the window, they let it
			vec2 m = q - vec2(0.45 * sin(TIME * 0.7 + a * 9.0), 0.45 * cos(TIME * 0.9 + a * 30.0));
			float flap = 0.35 + 0.65 * abs(sin(TIME * 9.0 + a * 10.0));
			float moth = min(length(vec2(abs(m.x) / flap - 0.10, m.y - 0.03)) - 0.085, length(m * vec2(2.6, 1.0)) - 0.10);
			room = mix(room, vec3(0.05, 0.03, 0.02), in_it(moth, max(px, 0.015)));
			float strand = abs(q.x - 0.9 * (fract(a * 11.0) - 0.5) + 0.06 * sin(q.y * 5.0 + TIME)) - 0.025;
			room = mix(room, wool(w, turn) * 0.8, in_it(strand, px));
			shine = room * g * brightness;
			c = mix(c, vec3(0.0), g);
		}
		c = mix(c, c * 0.35, smoothstep(0.30, 0.0, hole) * (1.0 - g));
		// the top row, on its needle
		float up = UV2.y - p.y;
		float loops = abs(length(vec2((fract(p.x / STITCH.x) - 0.5) * STITCH.x * 1.2, up - 0.55)) - 0.20) - 0.055;
		float gone = step(up, 0.75);
		c = mix(c, vec3(0.05, 0.02, 0.015), gone);
		hh *= 1.0 - gone;
		hu *= 1.0 - gone;
		hv *= 1.0 - gone;
		float bend = clamp((up - 0.50) / 0.16, -1.0, 1.0);
		c = mix(c, vec3(0.40, 0.22, 0.07) * (0.55 + 0.55 * sqrt(1.0 - bend * bend)) * (0.8 + 0.3 * n2(p * vec2(1.5, 20.0))), in_it(abs(up - 0.50) - 0.15, px));
		c = mix(c, WOOL[0] * (0.9 + 0.5 * h1(vec2(id.x, 3.0))), in_it(loops, px) * gone);
		shine *= 1.0 - gone;
		shine += lamp.rgb * in_it(abs(up - 0.10) - 0.045, px) * 0.9;
	}
	NORMAL = tilted(NORMAL, TANGENT, BINORMAL, hh, hu, hv, e);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.05;
	EMISSION = shine;
}
