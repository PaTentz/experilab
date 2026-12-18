shader_type spatial;
render_mode cull_disabled;
// A skin hung out to dry (a flat quad, UV 0..1, its top on the line): arms, legs, holes where the face was.
// Its wind is its own; what it's of changes with `who`.
#include "res://assets/shaders/city/city.gdshaderinc"

instance uniform float who : hint_range(0.0, 1.0) = 0.0;
uniform vec2 size = vec2(1.5, 2.2);
uniform float wind : hint_range(0.0, 1.0) = 0.22;

const vec3 SKIN[4] = {vec3(0.72, 0.48, 0.36), vec3(0.35, 0.52, 0.28), vec3(0.72, 0.42, 0.14), vec3(0.30, 0.48, 0.55)};

void vertex() {
	float down = UV.y;
	VERTEX.z += sin(TIME * 1.7 + who * 30.0 + down * 2.5 + UV.x * 1.5) * wind * down;
	VERTEX.x += sin(TIME * 1.1 + who * 17.0) * wind * 0.3 * down;
}

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * size.x, (1.0 - UV.y) * size.y);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float top = size.y;
	vec2 q = vec2(abs(p.x), p.y);
	float d = sd_box(p - vec2(0.0, top - 0.95), vec2(0.27, 0.45), 0.12);
	d = melt(d, sd_line(q, vec2(0.15, top - 0.62), vec2(0.60, top - 0.06)) - 0.085, 0.10);          // arms, pegged to the line
	d = melt(d, sd_line(q, vec2(0.16, top - 1.30), vec2(0.20 + 0.05 * who, 0.12)) - 0.105, 0.10);   // legs
	float extra = step(0.5, fract(who * 7.0));
	d = melt(d, mix(10.0, sd_line(q, vec2(0.2, top - 1.0), vec2(0.56, top - 1.35)) - 0.07, extra), 0.08);   // (some had four arms)
	vec2 f = p - vec2(0.0, top - 0.36);
	d = melt(d, length(f * vec2(1.15, 0.9)) - 0.20, 0.08);
	d = max(d, 0.045 - length(vec2(abs(f.x) - 0.075, f.y - 0.03)));
	d = max(d, 0.055 - length(f * vec2(0.7, 1.0) + vec2(0.0, 0.10)));
	d += 0.02 * (n2(p * 12.0) - 0.5);
	float peg = sd_box(vec2(q.x - 0.60, p.y - top + 0.06), vec2(0.022, 0.06), 0.005);
	if (min(d, peg) > 0.0) {
		discard;
	}
	vec3 c = SKIN[int(who * 3.99)] * (0.65 + 0.5 * fbm(p * 3.0 + who * 9.0));
	c = mix(c, vec3(0.45, 0.07, 0.06), smoothstep(-0.035, 0.0, d) * 0.8);
	c = mix(c, vec3(0.65, 0.50, 0.25), in_it(peg, px));
	ALBEDO = c;
	ROUGHNESS = 0.55;
	BACKLIGHT = c * 0.5;
	EMISSION = c * 0.04;
}
