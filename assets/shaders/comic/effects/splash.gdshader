shader_type spatial;
// Blood bursting out round your fist (BloodSplash): jets of it all round, thick at their ends, torn open from the middle out as they fly, with ink round them like all that's drawn.
// Turned to you; `age` 0 = the very moment it lands (it's big at once: the game stands still on that picture), 1 = gone. Far darker than the red that says dodge, and it never shines.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform float line = 1.0;   // how thick the ink round it is
instance uniform float age = 0.0;
instance uniform float which = 0.0;
instance uniform vec3 whose = vec3(0.0245, 0.0014, 0.0023);   // the colour of the blood of who it comes out of
const float JETS = 21.0;

float wh(float n) { return fract(sin(n * 91.345 + 4.7) * 47453.547); }
float wn(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(wh(i), wh(i + 1.0), f); }

void vertex() {
	vec4 mid = VIEW_MATRIX * MODEL_MATRIX[3];
	float turn = which * 6.283, big = length(MODEL_MATRIX[0].xyz);
	mid.xyz += vec3(VERTEX.xy * big, 0.0);
	POSITION = PROJECTION_MATRIX * mid;
}

// How far in from the edge of the blood this spot is (in half sizes of the whole thing; under 0 = outside).
float blood(vec2 p) {
	float out_ = 1.0 - pow(1.0 - min(age * 1.15, 1.0), 3.0), far = length(p), turn = atan(p.y, p.x);
	float grown = mix(0.62, 1.0, out_), thin = 1.0 - smoothstep(0.35, 1.0, age);
	float in_ = -1.0;
	float mass = (0.20 + 0.09 * sin(turn * 5.0 + which * 40.0) * sin(turn * 3.0 + which * 17.0) + 0.045 * sin(turn * 11.0 + which * 9.0) + 0.03 * sin(turn * 19.0 + which * 23.0)) * grown;
	in_ = mass - far;
	for (float i = 0.0; i < JETS; i++) {
		float own = i + which * 71.0, a = (i + 1.5 * (wh(own) - 0.5)) / JETS * 6.283, luck = wh(own + 3.0), l = mix(0.26, 0.95, luck * luck) * grown;   // (a few go far, most don't)
		vec2 to = vec2(cos(a), sin(a)), q = vec2(dot(p, to), dot(p, vec2(-to.y, to.x)));
		q.y += (wn(q.x * 9.0 + own * 5.0) - 0.5) * 0.055;   // (never straight)
		float s = clamp(q.x / l, 0.0, 1.0), wide = mix(0.085, 0.006, pow(s, 0.55)) * (0.5 + 0.9 * wh(own + 7.0)) * mix(0.35, 1.0, thin) * (0.65 + 0.7 * wn(q.x * 17.0 + own * 3.0));
		in_ = max(in_, min(wide - abs(q.y), min(q.x, l - q.x)));                                   // its tail
		float head = mix(0.012, 0.042, wh(own + 11.0) * wh(own + 13.0) * 1.6) * mix(0.25, 1.0, thin);
		in_ = max(in_, head - length((q - vec2(l, 0.0)) * vec2(0.45, 1.0)));                       // the thick end
		for (float o = 0.0; o < 2.0; o++) {   // what came off it
			vec2 at = vec2(l + 0.045 + (0.05 + 0.13 * out_) * (o + wh(own + o)), (wh(own + 5.0 + o) - 0.5) * 0.12);
			in_ = max(in_, head * mix(0.65, 0.35, o) - length((q - at) * vec2(0.6, 1.0)));
		}
	}
	float hole = smoothstep(0.12, 0.95, age) * (0.80 + 0.12 * sin(turn * 7.0 + which * 30.0) + 0.10 * sin(turn * 4.0 + which * 12.0));   // it opens from the middle
	return hole > 0.001 ? min(in_, far - hole) : in_;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	p.y += age * age * 0.10;   // (it falls)
	float in_ = blood(p), k = max(fwidth(in_), 0.001), ink = 0.013 * line;
	if (in_ < -ink - k || age >= 1.0) { discard; }
	vec3 paint = st_paint(whose), c = mix(paint * 0.32, paint * 0.82, smoothstep(0.016 - k, 0.016 + k, in_ - 0.012 * wn(p.x * 14.0 + p.y * 9.0 + which * 8.0)));
	ALBEDO = mix(vec3(0.004), c, smoothstep(-k, k, in_ + 2.0 * k * max(1.0 - line, 0.0)));
	ALPHA = smoothstep(-ink - k, -ink + k, in_);
}
