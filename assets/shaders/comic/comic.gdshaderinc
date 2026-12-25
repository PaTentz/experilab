// What everything drawn by hand says to the comic's last pass (the one that draws the lines round things and makes light flat): it is drawn, how light its
// own paint is, and where it is ink. It reads that out of the roughness: 0.54 = ink, up to 0.76 = the lightest paint.
#include "res://assets/shaders/comic/kind.gdshaderinc"
varying float st_strokes;   // how the edge of the light breaks up here, 0..1

// paint: the flat colour. left: 1 = no ink here, 0 = solid ink.
void comic_paint(vec3 paint, float left, out vec3 albedo, out float rough) {
	float v = sqrt(max(dot(paint, vec3(0.3, 0.6, 0.1)), 0.004));
	albedo = paint * max(left * left, 0.0001);
	rough = 0.54 + 0.22 * clamp(v, 0.10, 1.0) * left;
}

// Flat tones: which of the three paints is here (b of a sheet), with an edge as sharp as the screen can show.
vec3 comic_tone(vec3 low, vec3 base, vec3 high, float tone) {
	float k = max(fwidth(tone), 0.004);
	return mix(mix(low, base, smoothstep(0.36 - k, 0.36 + k, tone)), high, smoothstep(0.66 - k, 0.66 + k, tone));
}

float comic_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float comic_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(comic_h(i), comic_h(i + vec2(1.0, 0.0)), f.x), mix(comic_h(i + vec2(0.0, 1.0)), comic_h(i + vec2(1.0, 1.0)), f.x), f.y); }
vec3 comic_h3(vec3 p) { return fract(sin(vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)))) * 43758.5453); }

// Cuts that open on a body: above 0 inside one (metres in from its edge). at: where on the body, n: its outside there, size: metres between them, much: 0..1 of them are open.
float comic_cuts(vec3 at, vec3 n, float size, float much) {
	float best = -1.0;
	vec3 c0 = floor(at / size);
	for (int i = 0; i < 8; i++) {
		vec3 c = c0 + vec3(ivec3(i & 1, (i >> 1) & 1, (i >> 2) & 1)) - step(fract(at / size), vec3(0.5));
		vec3 h = comic_h3(c);
		if (h.x * 0.96 + 0.02 > much) { continue; }
		vec3 d = at - (c + 0.25 + 0.5 * comic_h3(c + 7.0)) * size, way = comic_h3(c + 19.0) - 0.5;
		way = normalize(way - n * dot(way, n) + vec3(0.001));
		float a = dot(d, way) / (size * (0.30 + 0.25 * h.y)), b = length(d - way * dot(d, way) - n * dot(d, n));
		best = max(best, size * 0.085 * (1.0 - a * a) - b);
	}
	return best;
}

// Light whose edge breaks up into brush strokes that lie across the form.
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
