shader_type spatial;
// The offices' roof is a keyboard (the skylights are missing keys): light runs over it, somebody types, and
// the key you stand on goes down. Underneath it's the rooms' ceiling. World-aligned: its pieces meet.
#include "res://assets/shaders/city/office.gdshaderinc"

global uniform vec3 camera_to_you;   // (third person: from the camera behind you to your own eyes; else nothing)
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

varying vec3 at;
varying vec3 out_of;

// the long keys: middle x, middle z, half as wide, half as deep (their words are CitySigns)
const vec4 LONG[6] = {vec4(-81.0, -15.0, 4.0, 1.0), vec4(-70.0, 1.0, 5.0, 1.0), vec4(-35.0, 1.0, 4.0, 1.0),
	vec4(-60.0, 15.0, 3.0, 1.0), vec4(-32.0, -15.0, 3.0, 1.0), vec4(-70.0, 13.0, 3.0, 1.0)};

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// a letter nobody here can read either
float letter(vec2 q, vec2 id) {
	float d = 10.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i) * 3.0;
		vec2 a = floor(h2(id + k + 1.0) * 2.99) - 1.0;
		vec2 b = floor(h2(id + k + 2.0) * 2.99) - 1.0;
		d = min(d, sd_line(q, a * vec2(0.24, 0.32), b * vec2(0.24, 0.32) + 0.001) - 0.045);
	}
	return d;
}

vec3 running(vec2 p) {   // mint, blue, pink, amber, in waves from one end to the other
	float w = fract((p.x * 0.8 + p.y * 0.5) / 34.0 - TIME * 0.07) * 4.0;
	vec3 mint = vec3(0.04, 0.85, 0.50);
	vec3 blue = vec3(0.06, 0.45, 1.0);
	vec3 pink = vec3(1.0, 0.18, 0.48);
	vec3 amber = vec3(1.0, 0.50, 0.06);
	float f = smoothstep(0.2, 0.8, fract(w));
	return w < 1.0 ? mix(mint, blue, f) : (w < 2.0 ? mix(blue, pink, f) : (w < 3.0 ? mix(pink, amber, f) : mix(amber, mint, f)));
}

void fragment() {
	vec2 p = at.xz;
	vec3 c = vec3(0.03);
	vec3 shine = vec3(0.0);
	float rough = 0.6;
	if (out_of.y > 0.5) {
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		c = vec3(0.030, 0.032, 0.042) * (0.6 + 0.8 * fbm(p * 1.1));
		vec2 id = floor(vec2(p.x - 1.0, p.y) * 0.5);
		vec2 mid = (id + 0.5) * 2.0 + vec2(1.0, 0.0);
		vec2 half_size = vec2(1.0);
		bool words = false;
		for (int i = 0; i < 6; i++) {
			if (abs(p.x - LONG[i].x) < LONG[i].z && abs(p.y - LONG[i].y) < LONG[i].w) {
				mid = LONG[i].xy;
				half_size = LONG[i].zw;
				words = true;
			}
		}
		vec2 q = p - mid;
		bool west = p.x < -50.0;
		bool key = abs(p.y) < 16.0 && (west ? mid.x - half_size.x > -85.1 && mid.x + half_size.x < -54.9 : mid.x - half_size.x > -43.1 && mid.x + half_size.x < -26.9);
		float a = h1(floor(mid) + 4.0);
		float typed = smoothstep(0.93, 1.0, sin(TIME * (0.7 + 1.1 * a) + a * 90.0));
		vec3 eye = CAMERA_POSITION_WORLD + camera_to_you;
		vec2 me = abs(eye.xz - mid) - half_size;
		float stood = step(max(me.x, me.y), 0.0) * step(5.0, eye.y) * smoothstep(3.2, 2.2, eye.y - 5.5);
		float down = max(typed, stood);
		vec3 light = running(p);
		if (key) {
			float between = 1.0 - in_it(sd_box(q, half_size - 0.10, 0.16), px);
			float face = in_it(sd_box(q - vec2(0.0, -0.03), half_size - mix(0.24, 0.20, down), 0.14), px);
			shine += light * between * (0.22 + 0.5 * down);
			vec3 cap = vec3(0.075, 0.072, 0.085) * (0.7 + 0.5 * fbm(p * 2.2)) * mix(1.0, 0.75, down);
			vec2 out_way = normalize(q / half_size + 1e-4);
			cap *= mix(1.0, 0.75 - 0.55 * out_way.y, (1.0 - face) * (1.0 - between));
			cap *= 1.0 - 0.4 * smoothstep(0.55, 0.75, fbm(p * 0.9 + 9.0));   // worn and greasy
			c = mix(c, cap, 1.0 - between);
			if (!words) {
				shine += light * in_it(letter(q + vec2(0.0, 0.05), id), px) * face * (0.55 + 0.9 * down);
			}
			shine += light * face * stood * 0.16;
		}
		float rim = min(17.0 - abs(p.y), west ? min(p.x + 85.0, -55.5 - p.x) : min(p.x + 42.5, -27.0 - p.x));
		vec2 hole = vec2(p.x < -70.0 ? p.x + 77.0 : (west ? p.x + 63.0 : p.x + 35.0), abs(p.y) - 8.0);
		rim = min(rim, max(abs(hole.x), abs(hole.y)) - 2.0);
		shine = mix(shine, EDGE * 1.1, in_it(abs(rim - 0.10) - 0.045, px));
	} else if (out_of.y < -0.5) {   // the ceiling: tiles, a lamp in every fifth
		float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
		vec2 s = p / 1.4;
		vec2 id = floor(s);
		vec2 q = (fract(s) - 0.5) * 1.4;
		float a = h1(id + 70.0);
		c = vec3(0.085, 0.082, 0.070) * (0.55 + 0.6 * fbm(p * 1.5)) * (0.8 + 0.3 * a);
		float tile = 0.7 - max(abs(q.x), abs(q.y));
		c *= 0.35 + 0.65 * smoothstep(0.01, 0.04 + px, tile);
		c = mix(c, vec3(0.075, 0.050, 0.018), smoothstep(0.62, 0.70, fbm(p * 0.5 + 20.0)) * 0.7);
		float lit = step(mod(id.x + id.y * 2.0, 5.0), 0.5);
		float tube = sd_box(q, vec2(0.52, 0.16), 0.03);
		shine = LAMP[room_of(p)] * lit * (in_it(tube, px) * 1.15 + 0.10 * exp(-max(tube, 0.0) * 5.0));
		float missing = step(0.93, a) * (1.0 - lit);       // (one tile's gone, and somebody lives up there)
		c *= 1.0 - missing * in_it(0.04 - tile, px);
		float open = step(sin(TIME * 0.8 + a * 400.0), 0.97);
		vec2 e = vec2(abs(q.x) - 0.12, q.y / max(0.08, open));
		shine += vec3(0.9, 0.65, 0.05) * missing * in_it(length(e) - 0.06, px) * (1.0 - in_it(length(vec2(e.x * 2.5, e.y)) - 0.04, px));
	} else {   // its edges: you can grab those
		float px = max(length(dFdx(UV)), length(dFdy(UV))) * 0.75;
		c = vec3(0.04, 0.042, 0.05) * (0.7 + 0.5 * fbm(vec2(at.x + at.z, at.y) * 2.0));
		shine = EDGE * in_it(abs(UV2.y - UV.y - 0.10) - 0.045, px);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine * brightness;
}
