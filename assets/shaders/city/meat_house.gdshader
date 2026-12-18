shader_type spatial;
// The building that's made of meat. It breathes. Its windows are perfectly ordinary.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 meat : source_color = vec4(0.46, 0.085, 0.075, 1.0);
uniform vec4 deep : source_color = vec4(0.13, 0.012, 0.018, 1.0);
uniform vec4 fat : source_color = vec4(0.80, 0.56, 0.42, 1.0);
uniform vec4 vein : source_color = vec4(0.16, 0.035, 0.12, 1.0);
uniform float breath : hint_range(0.0, 0.4) = 0.10;       // how far its sides move, metres
uniform float breath_time : hint_range(1.0, 12.0) = 5.5;  // seconds for one breath
uniform float brightness : hint_range(0.0, 4.0) = 1.15;
uniform vec2 bay = vec2(4.0, 3.75);                       // one window every so many metres

varying float lungs;

float breathing(float t) {
	float f = fract(t / breath_time);
	return smoothstep(0.0, 0.42, f) - smoothstep(0.50, 1.0, f);
}

void vertex() {
	float pin = smoothstep(0.0, 2.5, UV2.x * 0.5 - abs(UV.x));
	pin *= COLOR.g > 0.35 ? smoothstep(0.0, 2.5, UV2.y * 0.5 - abs(UV.y)) : smoothstep(0.0, 2.0, UV.y) * smoothstep(0.0, 2.5, UV2.y - UV.y);
	lungs = breathing(TIME + UV.y * 0.05);
	VERTEX += NORMAL * breath * pin * (lungs - 0.45 + 0.35 * sin(UV.x * 0.8 + UV.y * 0.5));
}

// How high the flesh stands there (metres), then its fibres, its fat, its veins.
vec4 flesh(vec2 p, float window_away) {
	vec2 bend = vec2(fbm(p * 0.35), fbm(p * 0.35 + 17.0)) - 0.5;
	vec2 q = p + bend * 3.2;
	float strands = n2(vec2(q.x * 7.0 + 2.0 * n2(q * 1.1), q.y * 0.9));
	float bundle = abs(sin(q.x * 2.1 + 2.2 * n2(q * vec2(0.5, 0.25))));
	float marble = fbm(q * vec2(1.7, 0.55) + 40.0);
	float f = smoothstep(0.56, 0.66, marble);
	float v = abs(n2(q * 0.75 + 11.0) - 0.5) + 0.25 * abs(n2(q * 2.3 + 3.0) - 0.5);
	float veins = smoothstep(0.060, 0.012, v);
	float lip = smoothstep(0.75, 0.10, window_away) * smoothstep(-0.12, 0.05, window_away);
	float h = strands * 0.035 + sqrt(bundle) * 0.11 + f * 0.03 + veins * 0.07 + lip * 0.16;
	return vec4(h, strands * 0.6 + bundle * 0.4, f, veins);
}

void fragment() {
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	bool roof = COLOR.g > 0.35;
	// its windows
	vec2 at = vec2(p.x + UV2.x * 0.5, p.y) / bay;
	vec2 id = floor(at) + floor(COLOR.g * 10.0 + 0.5) * 17.0;
	vec2 q = vec2((fract(at.x) - 0.5) * bay.x, fract(at.y) * bay.y);
	float a = h1(id + 2.0);
	float b = h1(id + 31.0);
	vec2 half_size = vec2(0.78, 0.98);
	vec2 mid = vec2(0.25 * (a - 0.5), 2.15);
	bool has_window = !roof && floor(at.y) > 0.5;
	float e = max(px * 1.5, 0.02);
	float w = has_window ? sd_box(q - mid, half_size, 0.02) : 10.0;
	float wu = has_window ? sd_box(q - mid + vec2(e, 0.0), half_size, 0.02) : 10.0;
	float wv = has_window ? sd_box(q - mid + vec2(0.0, e), half_size, 0.02) : 10.0;
	float beat = pow(max(sin(TIME * 2.4), 0.0), 8.0);
	vec4 f = flesh(p, w);
	vec3 c = mix(deep.rgb, meat.rgb, smoothstep(0.05, 0.75, f.y)) * (0.65 + 0.6 * fbm(p * 0.6 + 3.0));
	c = mix(c, fat.rgb * (0.7 + 0.35 * f.y), f.z * 0.75);
	c = mix(c, vein.rgb * (1.0 + 0.8 * beat), f.w * 0.75);
	float lip = smoothstep(0.55, 0.05, w) * step(0.0, w);
	c = mix(c, vec3(0.62, 0.20, 0.17), lip * 0.6);
	c *= mix(1.0, 0.25, smoothstep(0.10, 0.0, w) * step(0.0, w));
	vec3 n = tilted(NORMAL, TANGENT, BINORMAL, f.x, flesh(p + vec2(e, 0.0), wu).x, flesh(p + vec2(0.0, e), wv).x, e);
	float rough = mix(0.30, 0.48, f.z) + 0.15 * (n2(p * 6.0) - 0.5);
	float edge = pow(1.0 - clamp(dot(n, VIEW), 0.0, 1.0), 3.0);
	vec3 shine = meat.rgb * 0.05 * (0.6 + lungs) + vec3(0.50, 0.07, 0.06) * edge * 0.22;
	if (roof) {   // goose bumps, and a few hairs
		vec2 g = fract(p * 1.4) - 0.5 + (h2(floor(p * 1.4)) - 0.5) * 0.5;
		float bump = length(g);
		c = mix(c, fat.rgb * vec3(0.55, 0.38, 0.34), 0.40);
		c *= 0.45 + 0.6 * smoothstep(0.30, 0.0, bump);
		float hair = sd_line(g, vec2(0.0), vec2(0.28, 0.16) * (0.5 + h1(floor(p * 1.4)))) / 1.4 - 0.008;
		c = mix(c, vec3(0.02, 0.01, 0.01), in_it(hair, px));
	}
	if (w < 0.0) {
		vec2 r = q - mid + vec2(0.0, half_size.y);
		float frame = max(w + 0.10, -min(abs(q.x - mid.x), abs(q.y - mid.y - 0.25)) + 0.035);
		float glass = in_it(frame, px);
		vec3 bulb = mix(vec3(1.0, 0.46, 0.12), vec3(1.0, 0.20, 0.30), step(0.72, b));
		vec3 room = curtain(r, half_size * 2.0, bulb, fract(a + b * 3.0), TIME, px);
		c = mix(vec3(0.66, 0.63, 0.54) * (0.75 + 0.4 * n2(p * 9.0)), vec3(0.02), glass);
		shine = room * brightness * step(0.15, b) * glass;
		rough = mix(0.6, 0.12, glass);
		n = NORMAL;
	}
	if (has_window) {   // a flower box under it
		float box = sd_box(q - mid + vec2(0.0, half_size.y + 0.17), vec2(0.86, 0.13), 0.02);
		vec2 fl = vec2(q.x - mid.x, q.y - mid.y + half_size.y - 0.02);
		float stem = floor(fl.x * 5.5 + 0.5);
		float tall = 0.10 + 0.16 * h1(vec2(stem, a * 70.0));
		vec2 bloom = fl - vec2(stem / 5.5 + 0.015 * sin(TIME + stem), tall);
		float there = step(abs(stem), 4.0);
		c = mix(c, vec3(0.06, 0.20, 0.05), in_it(max(abs(bloom.x) - 0.010, max(bloom.y, -fl.y)), px) * there);
		float ball = in_it(length(bloom) - 0.062, px) * there;   // (they look at you)
		vec2 to = normalize(vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) + 1e-4) * 0.022;
		c = mix(c, vec3(0.75, 0.72, 0.62), ball);
		c = mix(c, vec3(0.05, 0.30, 0.25), in_it(length(bloom - to) - 0.030, px) * there);
		c = mix(c, vec3(0.0), in_it(length(bloom - to) - 0.015, px) * there);
		shine = mix(shine, vec3(0.10, 0.095, 0.08), ball);
		c = mix(c, vec3(0.30, 0.15, 0.07) * (0.7 + 0.5 * n2(p * vec2(4.0, 30.0))), in_it(box, px));
		shine *= 1.0 - in_it(box, px);
	}
	NORMAL = n;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.6;
	EMISSION = shine;
}
