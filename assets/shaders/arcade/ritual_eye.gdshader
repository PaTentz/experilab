shader_type spatial;
// The eye of RITUAL LOOP's god (the game's clay: tools/matter.gdshaderinc, EYE). It looks along +z.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 iris : source_color = vec4(0.93, 0.42, 0.06, 1.0);
uniform float own_light : hint_range(0.0, 1.0) = 0.16;
varying vec3 n;

void vertex() {
	n = normalize(NORMAL);
}

void fragment() {
	float ang = atan(n.y, n.x);
	float off = acos(clamp(n.z, -1.0, 1.0));        // how far from where it looks
	vec3 col = mix(vec3(0.50, 0.41, 0.27), vec3(0.34, 0.025, 0.015), smoothstep(0.62, 1.25, off));
	vec2 v = vec2(n.x, n.y) * 5.0;                  // veins
	col *= 0.75 + 0.5 * fbm(n.xy * 6.0 + 3.0);
	float vein = 1.0 - smoothstep(0.02, 0.11, abs(n2(v + vec2(n2(v * 0.9), n2(v * 0.9 + 5.0)) * 1.6) - 0.5));
	col = mix(col, vec3(0.36, 0.01, 0.01), vein * smoothstep(0.60, 0.85, off) * 0.9);
	vec2 round_ = vec2(n.x, n.y) / max(length(n.xy), 0.001);
	float streak = n2(round_ * 9.0 + off * 2.0) * 0.6 + n2(round_ * 22.0 + 4.0) * 0.4;
	vec3 ring = iris.rgb * (0.30 + 1.15 * streak) * mix(0.45, 1.0, 1.0 - smoothstep(0.50, 0.64, off));
	col = mix(col, ring, 1.0 - smoothstep(0.60, 0.64, off));
	col = mix(col, vec3(0.006, 0.002, 0.002), 1.0 - smoothstep(0.27, 0.31, off + (streak - 0.5) * 0.022));
	ALBEDO = col;
	ROUGHNESS = 0.07;
	SPECULAR = 0.7;
	EMISSION = col * own_light;
}
