shader_type spatial;
// The street: six-sided paving stones, wet, with puddles that show the buildings' lights upside down.
// World-aligned: what's cut into pieces still meets.
#include "res://assets/shaders/city/arrivals.gdshaderinc"

uniform vec4 stone_a : source_color = vec4(0.050, 0.050, 0.070, 1.0);
uniform vec4 stone_b : source_color = vec4(0.095, 0.078, 0.088, 1.0);
uniform float slab = 1.1;                                   // one stone, metres
uniform float puddles : hint_range(0.0, 1.0) = 0.30;
uniform float mirror : hint_range(0.0, 3.0) = 1.0;          // how strongly the lights show in the wet
uniform vec4 houses[9];                                     // each building: middle x, middle z, half its width, height
uniform vec4 glows[9] : source_color;                       // and the color of its lights
uniform vec4 hole = vec4(0.0);                              // a hole in it (low x, low z, high x, high z): its edge gets the bright line, its sides the cut street

uniform vec4 more_holes[3];                                  // more holes (the ways down to Arrivals): they get the line and the cut sides too

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// x = how deep inside its stone, yz = which stone
vec3 hexagon(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return vec3(0.5 - max(q.x, dot(q, vec2(0.5, 0.8660254))), p - g);
}

// what light there is that way: the nearest building's windows, smeared up and down
vec3 lights(vec3 from, vec3 way) {
	float best = 1e5;
	vec3 c = vec3(0.0);
	vec3 one = 1.0 / (way + vec3(1e-5));
	for (int i = 0; i < 9; i++) {
		vec3 low = vec3(houses[i].x - houses[i].z, -0.1, houses[i].y - houses[i].z);
		vec3 high = vec3(houses[i].x + houses[i].z, houses[i].w, houses[i].y + houses[i].z);
		vec3 t0 = (low - from) * one;
		vec3 t1 = (high - from) * one;
		vec3 small = min(t0, t1);
		vec3 big = max(t0, t1);
		float t = max(small.x, max(small.y, small.z));
		if (t > 0.0 && t < min(big.x, min(big.y, big.z)) && t < best) {
			best = t;
			vec3 h = from + way * t;
			float along = abs(abs(h.x - houses[i].x) - houses[i].z) < 0.02 ? h.z : h.x;
			vec2 cell = vec2(along * 0.55, h.y * 0.8);
			float panes = step(0.45, h1(floor(cell) + float(i) * 13.0)) * smoothstep(0.5, 0.25, abs(fract(cell.x) - 0.5)) * smoothstep(0.5, 0.2, abs(fract(cell.y) - 0.5));
			c = glows[i].rgb * (0.05 + 1.1 * panes) * exp(-t * 0.05);
		}
	}
	return c;
}

// from below: Arrivals' ceiling
vec3 underside(vec2 p, float px, out vec3 shine) {
	vec3 c = ceiling(p, px, shine);
	shine += c * 0.12;
	return c;
}

void fragment() {
	vec2 p = at.xz;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 hex = hexagon(p / slab);
	float own = h1(floor(hex.yz * 2.0 + 0.5));
	float grime = fbm(p * 0.7);
	vec3 c = mix(stone_a.rgb, stone_b.rgb, smoothstep(0.2, 0.8, own)) * (0.6 + 0.7 * own) * (0.6 + 0.8 * grime);
	float joint = smoothstep(0.055 + px, 0.0, hex.x * slab);
	c = mix(c, vec3(0.018, 0.018, 0.022), joint * clamp(1.0 - px * 4.0, 0.25, 1.0));
	float wide = fbm(p * 0.22 + 3.0);
	float pool = smoothstep(0.62 - puddles * 0.22, 0.66 - puddles * 0.22 + 0.03, wide + 0.05 * (n2(p * 3.0) - 0.5) + joint * 0.03);
	c = mix(c, c * 0.35, pool);
	// its tilt: each stone a little its own way; a puddle only ripples
	vec2 lean = (h2(floor(hex.yz * 2.0 + 0.5)) - 0.5) * 0.06 + (vec2(n2(p * 9.0), n2(p * 9.0 + 30.0)) - 0.5) * 0.12;
	vec2 ripple = (vec2(n2(p * 5.0 + TIME * 0.9), n2(p * 5.0 - TIME * 0.8 + 20.0)) - 0.5) * 0.035;
	vec2 tip = mix(lean, ripple, pool);
	vec3 up = normalize(vec3(tip.x, 1.0, tip.y));
	vec3 view = normalize(at - CAMERA_POSITION_WORLD);
	vec3 back = reflect(view, up);
	back.y = abs(back.y);
	float glance = 0.04 + 0.96 * pow(1.0 - clamp(dot(-view, up), 0.0, 1.0), 4.0);
	vec3 shown = lights(at, back);
	EMISSION = shown * mirror * mix(0.10 * glance + 0.004, glance * 0.85 + 0.05, pool);
	float rough = mix(0.58 + 0.25 * grime, 0.14, pool);
	bool many = more_holes[0].z > more_holes[0].x;
	bool cut = (hole.z > hole.x || many) && abs(out_of.y) < 0.5;
	if (cut) {   // where the street was sawn through: stones, gravel, the line along the top
		vec2 q = vec2(at.x + at.z, at.y);
		float w = max(length(dFdx(q)), length(dFdy(q))) * 0.75;
		float down = -q.y;
		c = down < 0.28 ? stone_b.rgb * (0.5 + 0.7 * h1(vec2(floor(q.x / slab), 3.0))) : mix(vec3(0.030, 0.026, 0.026), vec3(0.085, 0.060, 0.040), n2(q * 7.0)) * (0.5 + 0.7 * n2(q * 2.0));
		c *= 0.4 + 0.6 * smoothstep(0.0, 0.03 + w, abs(down - 0.28));
		EMISSION = vec3(0.04, 0.90, 0.50) * in_it(abs(down - 0.10) - 0.045, w) * 1.1;
		rough = 0.9;
	} else if (out_of.y < -0.5) {
		vec3 shine;
		c = underside(p, px, shine);
		EMISSION = shine;
		rough = 0.85;
		cut = true;   // (dull)
	} else {
		NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
		if (hole.z > hole.x) {
			vec2 q = abs(p - 0.5 * (hole.xy + hole.zw)) - 0.5 * (hole.zw - hole.xy);
			EMISSION += vec3(0.04, 0.90, 0.50) * in_it(abs(length(max(q, 0.0)) - 0.10) - 0.045, px) * 1.1;
		}
		for (int i = 0; i < 3 && many; i++) {
			vec4 h = more_holes[i];
			if (h.z > h.x) {
				vec2 q = abs(p - 0.5 * (h.xy + h.zw)) - 0.5 * (h.zw - h.xy);
				EMISSION += EDGE * in_it(abs(length(max(q, 0.0)) - 0.10) - 0.045, px) * 1.1;
			}
		}
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = cut ? 0.05 : 0.35;
}
