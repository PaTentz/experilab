shader_type spatial;
// RITUAL LOOP's machine: what it's made of. One look for meat, bone, rusty iron and stone, after the clay the game's
// creatures were photographed in (its tools/matter.gdshaderinc); the paint comes with the shape (vertex color), its
// alpha is how dirty a spot is (over 0.9: the dark inside the eye's hole, or on a rune stone the sign that burns).
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 second : source_color = vec4(0.30, 0.02, 0.03, 1.0);   // the darker blotches
uniform vec4 third : source_color = vec4(0.80, 0.42, 0.30, 1.0);    // the lighter streaks
uniform float blotches : hint_range(0.0, 1.0) = 0.6;
uniform float streaks : hint_range(0.0, 1.0) = 0.3;
uniform float veins : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.6;
uniform float bumps : hint_range(0.0, 2.0) = 0.8;      // how deep the fine bumps are
uniform float fine : hint_range(1.0, 60.0) = 11.0;     // and how small
uniform float metal : hint_range(0.0, 1.0) = 0.0;
uniform float own_light : hint_range(0.0, 1.0) = 0.05;
uniform float breath = 0.0;                            // how far the lump heaves, in metres
uniform vec3 breath_from = vec3(0.0, 2.66, 0.3);       // (not at its eye)
instance uniform vec4 sign_color : source_color = vec4(1.0, 0.3, 0.1, 1.0);
instance uniform float lit : hint_range(0.0, 8.0) = 0.0;   // a rune stone: how bright its sign burns

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	if (breath > 0.0) {
		float far = length((VERTEX - breath_from) * vec3(1.0, 1.5, 1.0));
		float up = smoothstep(1.0, 2.0, VERTEX.y) * smoothstep(0.72, 1.25, far) * smoothstep(3.75, 3.4, VERTEX.y);
		VERTEX += NORMAL * breath * up * sin(TIME * 1.25 + VERTEX.x * 0.7);
	}
}

float three(vec3 p, vec3 w, float s) {
	return fbm(p.zy * s) * w.x + fbm(p.xz * s + 7.0) * w.y + fbm(p.xy * s + 13.0) * w.z;
}

float web(vec2 p) {
	vec2 q = p + vec2(n2(p * 0.7), n2(p * 0.7 + 9.0)) * 0.8;
	return abs(n2(q) - 0.5);
}

void fragment() {
	vec3 w = pow(abs(way), vec3(4.0));
	w /= w.x + w.y + w.z;
	float a = three(at, w, fine);
	float b = three(at + 5.0, w, fine * 3.1);
	vec3 c = COLOR.rgb * (0.45 + 1.05 * a);
	c = mix(c, second.rgb, smoothstep(0.50, 0.72, b) * blotches);
	c = mix(c, third.rgb * (0.5 + a), smoothstep(0.60, 0.80, three(at * vec3(1.0, 0.45, 1.0) + 2.0, w, fine * 1.7)) * streaks);
	float line = web(at.zy * 5.5) * w.x + web(at.xz * 5.5) * w.y + web(at.xy * 5.5) * w.z;
	float vein = (1.0 - smoothstep(0.004, 0.035, line)) * veins;
	c = mix(c, vec3(0.16, 0.015, 0.05), vein * 0.75);
	float dirt = COLOR.a;
	float hole = step(0.9, dirt);
	c *= mix(vec3(1.0), vec3(0.30, 0.20, 0.17), min(dirt / 0.9, 1.0) * (1.0 - hole));
	c = mix(c, vec3(0.020, 0.003, 0.004), hole);
	// the fine bumps, from how the surface's noise climbs across the screen (gone far off, where they'd only shimmer)
	float high = (a * 0.7 + b * 0.3 + vein * 0.12) * bumps * 0.030;
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	float near = 1.0 - smoothstep(5.0, 11.0, -VERTEX.z);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 grad = sign(det) * (dFdx(high) * r1 + dFdy(high) * r2);
	NORMAL = normalize(abs(det) * NORMAL - grad * near * 0.8);
	ALBEDO = c;
	METALLIC = metal * (1.0 - smoothstep(0.5, 0.72, b));
	ROUGHNESS = clamp(mix(0.92, 0.26 + 0.35 * b, wet), 0.05, 1.0);
	SPECULAR = mix(0.2, 0.6, wet) * (1.0 - hole);
	EMISSION = c * own_light + sign_color.rgb * lit * hole * (0.7 + 0.6 * a);
}
