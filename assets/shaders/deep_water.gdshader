shader_type spatial;
// Black water in a hole that goes down much further than there is room for, and what looks up out of it. The shaft and
// the eye aren't there: they're worked out from where you look in. Its mesh: a flat round (radius `hole`), y = up out of it.
render_mode cull_back, specular_schlick_ggx, shadows_disabled;
#include "res://assets/shaders/noise3.gdshaderinc"

uniform float hole = 0.775;                                         // the shaft's radius, in the mesh's metres
uniform vec4 wall : source_color = vec4(0.10, 0.17, 0.17, 1.0);      // its stones, just under the water
uniform vec4 white : source_color = vec4(0.50, 0.45, 0.30, 1.0);     // the white of the eye
uniform vec4 iris : source_color = vec4(0.40, 0.27, 0.07, 1.0);
uniform float eye_size = 0.52;                                      // its radius, in metres
uniform float murk : hint_range(0.0, 3.0) = 0.62;                   // how soon the water goes black
uniform float glow : hint_range(0.0, 4.0) = 1.0;                    // how bright what's down there is
instance uniform float deep = 3.4;                                  // how far down the eye is, in metres
instance uniform float shut : hint_range(0.0, 1.0) = 0.0;           // its lids
instance uniform float swell : hint_range(0.0, 1.0) = 0.0;          // the water bulges: something is coming up
instance uniform float edge = 9.0;                                  // a puddle: how far it has spread (9 = the whole round)
instance uniform float shift = 0.0;

varying vec3 at;
varying flat vec3 from;

void vertex() {
	float r = COLOR.r;
	float hump = swell * 0.42 * pow(1.0 - r * r, 2.0);
	VERTEX.y += hump + swell * 0.025 * sin(r * 19.0 - TIME * 17.0) * (1.0 - r);
	NORMAL = normalize(vec3(VERTEX.x * swell * 1.9 * (1.0 - r * r), 1.0, VERTEX.z * swell * 1.9 * (1.0 - r * r)));
	at = VERTEX;
	from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	float r = length(at.xz) / hole;
	if (edge < 8.0) {
		float ang = atan(at.z, at.x);
		if (r > edge * (0.72 + 0.28 * noise3(vec3(cos(ang) * 2.2, sin(ang) * 2.2, shift)))) {
			discard;
		}
	}
	vec3 p = vec3(at.xz * 5.0, TIME * 0.6 + shift);
	float e = 0.08;
	float h = noise3(p) + swell * 0.4 * noise3(p * vec3(3.0, 3.0, 9.0));
	vec2 slope = vec2(noise3(p + vec3(e, 0, 0)) + swell * 0.4 * noise3((p + vec3(e, 0, 0)) * vec3(3.0, 3.0, 9.0)) - h, noise3(p + vec3(0, e, 0)) + swell * 0.4 * noise3((p + vec3(0, e, 0)) * vec3(3.0, 3.0, 9.0)) - h) / e;
	vec3 n = normalize(vec3(-slope.x * 0.10, 1.0, -slope.y * 0.10));
	vec3 ray = normalize(at - from);
	float facing = clamp(dot(-ray, n), 0.0, 1.0);
	vec3 in_way = refract(ray, n, 0.752);
	in_way.y = min(in_way.y, -0.05);

	// the shaft
	vec2 o = at.xz;
	vec2 d = in_way.xz;
	float a = dot(d, d) + 1e-5;
	float b = dot(o, d);
	float t = (-b + sqrt(max(b * b - a * (dot(o, o) - hole * hole), 0.0))) / a;
	vec3 hit = at + in_way * t;
	float row = hit.y * 2.6;
	float turn = atan(hit.z, hit.x) / 6.28318 * 10.0 + floor(row) * 0.5;
	vec2 joint = abs(fract(vec2(turn, row)) - 0.5);
	float stones = smoothstep(0.5, 0.44, joint.x) * smoothstep(0.5, 0.42, joint.y) * (0.4 + 0.9 * hash3(vec3(floor(turn), floor(row), 3.0)));
	stones *= 0.6 + 0.6 * noise3(hit * 9.0);
	vec3 c = wall.rgb * stones * exp(-t * 1.15) * 0.55;

	// the eye: it fills most of the shaft, and it's always on whoever looks in
	vec2 lean = from.xz / max(length(from), 0.1);   // (it leans to the side it can see you from)
	vec3 mid = vec3(sin(TIME * 0.31 + shift) * 0.08 + lean.x * 0.30, -deep, cos(TIME * 0.23 + shift) * 0.08 + lean.y * 0.30);
	vec3 oc = at - mid;
	float bb = dot(oc, in_way);
	float disc = bb * bb - dot(oc, oc) + eye_size * eye_size;
	if (disc > 0.0) {
		float te = -bb - sqrt(disc);
		if (te > 0.0 && te < t + 0.35) {
			vec3 q = (at + in_way * te - mid) / eye_size;
			vec3 f = normalize(from - mid);
			f = normalize(vec3(f.x * 0.75, max(f.y, 0.4), f.z * 0.75));
			vec3 s = normalize(cross(f, vec3(0.0, 0.0, 1.0)));
			vec3 u = cross(s, f);
			vec2 w = vec2(dot(q, s), dot(q, u));
			float rr = length(w);
			float an = atan(w.y, w.x);
			vec2 vw = w * 9.0 + 1.6 * vec2(noise3(q * 7.0), noise3(q * 7.0 + 5.0));
			float v1 = 1.0 - smoothstep(0.0, 0.11, abs(noise3(vec3(vw, 2.0)) - 0.5));
			float v2 = 1.0 - smoothstep(0.0, 0.14, abs(noise3(vec3(vw * 2.3, 8.0)) - 0.5));
			float veins = clamp(v1 + v2 * 0.6, 0.0, 1.0) * smoothstep(0.5, 0.95, rr);
			vec3 ball = white.rgb * (0.55 + 0.6 * noise3(q * 3.5)) * mix(vec3(1.0), vec3(0.75, 0.42, 0.30), smoothstep(0.62, 1.0, rr));
			ball = mix(ball, vec3(0.20, 0.02, 0.015), veins * 0.8);
			float ring = smoothstep(0.60, 0.55, rr);
			float fan_ = noise3(vec3(cos(an) * 14.0, sin(an) * 14.0, rr * 2.0)) * 0.65 + noise3(vec3(cos(an) * 31.0, sin(an) * 31.0, rr * 4.0)) * 0.35;
			vec3 ir = iris.rgb * (0.15 + 1.5 * fan_ * fan_) * smoothstep(0.60, 0.40, rr) * mix(1.0, 1.5, smoothstep(0.5, 0.3, rr));
			ball = mix(ball, ir, ring);
			float wide = mix(0.15, 0.24, smoothstep(2.6, 1.0, deep));
			float pupil = smoothstep(0.03, -0.03, max(abs(w.y) - wide * (1.0 - pow(abs(w.x) / 0.50, 3.0)), abs(w.x) - 0.48));   // (a bar, like a goat's)
			ball = mix(ball, vec3(0.0), pupil);
			float lid = mix(0.92, -0.04, shut) - 0.22 * w.x * w.x;
			float skin = smoothstep(-0.02, 0.03, abs(w.y) - lid);
			ball = mix(ball, vec3(0.05, 0.07, 0.065) * (0.6 + 0.8 * noise3(q * 8.0)), skin);
			ball *= 0.12 + 0.88 * clamp(dot(q, vec3(0.0, 1.0, 0.0)), 0.0, 1.0);
			c = mix(c, ball * 1.5, 1.0) * exp(-te * murk);
		}
	}
	float mirror = pow(1.0 - facing, 4.0);
	ALBEDO = vec3(0.002, 0.004, 0.004);
	ROUGHNESS = 0.04;
	SPECULAR = 0.7;
	NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * normalize(n + vec3(0.0)), 0.0)).xyz + (NORMAL - normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * vec3(0, 1, 0), 0.0)).xyz)));
	EMISSION = c * glow * (1.0 - mirror * 0.8) + vec3(0.05, 0.09, 0.09) * mirror * 0.3;
}
