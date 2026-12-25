shader_type spatial;
// Blood flung out of a cut (BloodSplash.spray): long streaks along the way the blade went, thin where they leave the wound, thick at their ends, drops flying ahead, ink round them like
// all that's drawn. It turns round its own length to you. `age` 0 = the very moment the blade is through (it's long at once), 1 = gone: it tears off from the wound and flies away.
// Far darker than the red that says dodge, and it never shines.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform float line = 1.0;   // how thick the ink round it is
instance uniform float age = 0.0;
instance uniform float which = 0.0;
instance uniform vec3 whose = vec3(0.0245, 0.0014, 0.0023);   // the colour of the blood of who it comes out of
const float STREAKS = 16.0;
const float BEFORE = 0.16;   // how much of it lies behind the wound's middle: the blade came from there
const float IN_FRONT = 0.9;  // metres of him it is seen through
const float LEAST = 0.6;     // as long as this at least, when it flies straight at you or away
varying flat vec2 fall;      // which way is down on it

float wh(float n) { return fract(sin(n * 91.345 + 4.7) * 47453.547); }
float wn(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(wh(i), wh(i + 1.0), f); }

void vertex() {
	vec3 mid = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz, to = mat3(VIEW_MATRIX) * MODEL_MATRIX[0].xyz, eye = normalize(-mid);
	float big = length(to);
	vec3 along = to - eye * dot(to, eye);
	float seen = length(along);
	along = seen > 0.02 * big ? along / seen : normalize(cross(eye, vec3(0.0, 0.0, 1.0)) + vec3(0.001, 0.0, 0.0));
	vec3 side = cross(eye, along), down = mat3(VIEW_MATRIX) * vec3(0.0, -1.0, 0.0);
	fall = vec2(dot(down, along), dot(down, side));
	vec3 at = mid + along * (VERTEX.x + 0.5 - BEFORE) * max(seen, big * LEAST) + side * VERTEX.y * big;
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
	vec4 near = PROJECTION_MATRIX * vec4(at * (1.0 - min(IN_FRONT / length(at), 0.45)), 1.0);
	POSITION.z = near.z / near.w * POSITION.w;   // (what sticks out of his body doesn't hide it; a wall does)
}

// How far in from the edge of the blood this spot is (in lengths of the whole thing; under 0 = outside). `p`: along it 0..1, across it.
float blood(vec2 p) {
	float out_ = 1.0 - pow(1.0 - min(age * 1.2, 1.0), 3.0), grown = mix(0.66, 1.0, out_), thin = 1.0 - smoothstep(0.3, 1.0, age);
	float in_ = -1.0;
	// what wells out of the whole cut
	float lens = clamp((p.x - 0.01) / 0.42, 0.0, 1.0);
	in_ = (0.026 * pow(lens, 0.4) * pow(1.0 - lens, 0.7) * 1.7 + 0.008 * (wn(p.x * 40.0 + which * 50.0) - 0.5)) * mix(0.3, 1.0, thin) - abs(p.y + 0.02 * (wn(p.x * 11.0 + which * 31.0) - 0.5));
	in_ = min(in_, min(p.x - 0.005, 0.43 - p.x));
	for (float i = 0.0; i < STREAKS; i++) {
		float own = i + which * 83.0, luck = wh(own + 3.0), lane = (i + 0.5 + 0.8 * (wh(own) - 0.5)) / STREAKS - 0.5;   // (each in its own lane of the fan)
		vec2 from = vec2(0.02 + 0.26 * wh(own + 1.0), lane * 0.036);
		float l = mix(0.16, 0.95 - from.x, luck * sqrt(luck)) * (1.0 - 1.1 * lane * lane) * grown, a = lane * 0.72 + 0.10 * (wh(own + 21.0) - 0.5);   // (a few go far, most don't)
		vec2 q = p - from, to = vec2(cos(a), sin(a));
		q = vec2(dot(q, to), dot(q, vec2(-to.y, to.x)));
		float s = clamp(q.x / l, 0.0, 1.0);
		q.y += 0.05 * lane * s * s + (wn(q.x * 8.0 + own * 5.0) - 0.5) * 0.026;   // (never straight)
		float fat = 0.45 + 0.9 * wh(own + 7.0);
		float wide = mix(0.0035, 0.0115, smoothstep(0.0, 0.8, s)) * fat * mix(0.3, 1.0, thin) * (0.6 + 0.8 * wn(q.x * 19.0 + own * 3.0));
		in_ = max(in_, min(wide - abs(q.y), min(q.x, l - q.x)));                                        // its tail
		float head = mix(0.006, 0.021, wh(own + 11.0) * wh(own + 13.0) * 1.5) * fat * mix(0.3, 1.0, thin);
		in_ = max(in_, head - length((q - vec2(l, 0.0)) * vec2(0.30, 1.0)));                            // the thick end
		for (float o = 0.0; o < 4.0; o++) {   // what came off it
			vec2 at = vec2(l + 0.03 + (0.03 + 0.07 * out_) * (o + wh(own + o)), (wh(own + 5.0 + o) - 0.5) * 0.05);
			in_ = max(in_, head * mix(0.8, 0.28, o / 3.0) - length((q - at) * vec2(0.42, 1.0)));
		}
	}
	float gone = smoothstep(0.10, 1.0, age) * 1.15 - 0.06 + 0.10 * (wn(p.y * 26.0 + which * 19.0) - 0.5);   // it tears off from where it came
	return age > 0.05 ? min(in_, p.x - gone) : in_;
}

void fragment() {
	vec2 p = vec2(UV.x, (0.5 - UV.y) * 0.62);
	p -= fall * age * age * 0.09;   // (it falls)
	float in_ = blood(p), k = max(fwidth(in_), 0.0005), ink = 0.0052 * line;
	if (in_ < -ink - k || age >= 1.0) { discard; }
	vec3 paint = st_paint(whose), c = mix(paint * 0.32, paint * 0.82, smoothstep(0.0045 - k, 0.0045 + k, in_ - 0.005 * wn(p.x * 30.0 + p.y * 17.0 + which * 8.0)));
	ALBEDO = mix(vec3(0.004), c, smoothstep(-k, k, in_ + 2.0 * k * max(1.0 - line, 0.0)));
	ALPHA = smoothstep(-ink - k, -ink + k, in_);
}
