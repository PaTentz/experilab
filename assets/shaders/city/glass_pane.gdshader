shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
// The panes of the outer walls (glass_wall.gdshader draws the irons): nearly clear, dirty at the edges, a few
// cracked, the ones up in the points colored.
#include "res://assets/shaders/city/city.gdshaderinc"
#include "res://assets/shaders/city/glass_wall.gdshaderinc"

uniform float dirt : hint_range(0.0, 1.0) = 0.5;
uniform float colored : hint_range(0.0, 1.0) = 0.30;      // how solid the colored panes are
uniform float lit : hint_range(0.0, 3.0) = 0.28;          // how much they glow

const vec3 STAIN[5] = {vec3(0.03, 0.70, 0.42), vec3(0.85, 0.08, 0.36), vec3(0.95, 0.42, 0.04), vec3(0.36, 0.70, 0.04), vec3(0.03, 0.38, 0.70)};

void fragment() {
	float side = COLOR.g * 10.0;
	if (side > 3.5 || UV2.x < 3.0) {
		discard;
	}
	vec2 p = UV + vec2(UV2.x * 0.5, 0.0);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec2 pane;
	float d = irons(p, UV2, pane);
	if (d < -px * 0.5) {
		discard;
	}
	float smear = fbm(p * vec2(1.2, 0.35) + pane.x * 20.0);
	float grime = (smoothstep(0.75, 0.0, d) * 0.45 + smoothstep(0.5, 0.8, smear) * 0.30) * dirt;
	vec3 stain = STAIN[int(pane.x * 4.99)];
	vec3 c = mix(vec3(0.10, 0.12, 0.10), stain, pane.y);
	float a = mix(0.03 + grime * 0.8, colored + grime * 0.6, pane.y);
	if (pane.y < 0.5 && pane.x > 0.88) {   // cracked
		vec2 mid = vec2(pane.x * 31.0, pane.x * 57.0);
		vec2 q = mod(p, vec2(2.8, 3.6)) - vec2(1.4, 1.8) + (fract(mid) - 0.5);
		float ray = abs(fract(atan(q.y, q.x) * 1.43 + 0.35 * n2(q * 2.0)) - 0.5) / 1.43 * length(q) - 0.008;
		float web = abs(fract(length(q) * 1.7 + 0.4 * n2(q * 3.0)) - 0.5) / 1.7 - 0.006;
		float lines = max(in_it(ray, px), in_it(web, px) * step(length(q), 1.1));
		c = mix(c, vec3(0.75, 0.85, 0.80), lines);
		a = max(a, lines * 0.5);
	}
	float glance = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = c;
	EMISSION = stain * pane.y * lit * (0.35 + 0.65 * smear);
	ROUGHNESS = 0.35 + 0.4 * grime;
	SPECULAR = 0.12;
	ALPHA = clamp(a + glance * 0.12, 0.0, 0.9);
}
