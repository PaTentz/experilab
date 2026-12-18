shader_type spatial;
// The slot machine's Grandma: carved wood under old paint (the paint's color comes with the shape). The paint has
// fine cracks, is darker in what's carved, and has come off here and there down to the wood.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 wood : source_color = vec4(0.30, 0.17, 0.09, 1.0);
uniform float chips : hint_range(0.0, 1.0) = 0.35;      // how much paint has come off
uniform float cracks : hint_range(0.0, 1.0) = 0.75;     // how dark the fine cracks are
uniform float own_light : hint_range(0.0, 1.0) = 0.08;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
}

float three(vec3 p, vec3 w, float s) {
	return fbm(p.zy * s) * w.x + fbm(p.xz * s + 7.0) * w.y + fbm(p.xy * s + 13.0) * w.z;
}

float web(vec2 p) {   // thin lines where two noises meet their middle
	vec2 q = p + vec2(n2(p * 0.7), n2(p * 0.7 + 9.0)) * 0.6;
	float a = abs(n2(q) - 0.5);
	float b = abs(n2(q * 1.7 + 31.0) - 0.5);
	return min(a, b * 1.3);
}

void fragment() {
	vec3 w = pow(abs(way), vec3(4.0));
	w /= w.x + w.y + w.z;
	float f = three(at, w, 9.0);
	float fine = three(at, w, 42.0);
	float line = web(at.zy * 26.0) * w.x + web(at.xz * 26.0) * w.y + web(at.xy * 26.0) * w.z;
	vec3 c = COLOR.rgb * (0.74 + 0.42 * f + 0.12 * fine);
	float dirt = min(COLOR.a / 0.9, 1.0);   // (how deep in a cut; over 0.9: inside her mouth)
	c *= mix(vec3(1.0), vec3(0.42, 0.26, 0.17), dirt);
	float throat = step(0.95, COLOR.a);
	float seam = 1.0 - smoothstep(0.006, 0.045, line);
	c *= 1.0 - seam * cracks * smoothstep(0.35, 0.62, f);
	float grain = 0.6 + 0.4 * sin((at.x + 0.22 * n2(at.yz * vec2(3.0, 9.0))) * 190.0);
	// (little chips in patches, never whole areas)
	float patchy = smoothstep(0.52, 0.80, three(at + 3.7, w, 5.0));
	float off = smoothstep(0.0, 0.03, three(at, w, 30.0) * 0.8 + fine * 0.2 - 0.93 + chips * (0.35 + 0.95 * patchy) + dirt * 0.04) * (1.0 - throat);
	c = mix(c, wood.rgb * (0.55 + 0.6 * grain * fine + 0.25 * fine), off);
	c = mix(c, vec3(0.030, 0.004, 0.006), throat);
	ALBEDO = c;
	ROUGHNESS = mix(0.42 + 0.25 * fine, 0.85, off);
	SPECULAR = mix(0.4, 0.15, off);
	EMISSION = c * own_light;
}
