// What you did to a body, drawn on it as sharp as its own lines however near you are (scripts/comic/comic_wounds.gd puts them there, one row of `st_wounds` for each piece).
// A wound is known by where it is on the piece (in the piece's own space), the way it lies and the way the blade came: it shows on whatever of the piece faces that way.
// In the row: [what shows inside, 1 = it bleeds], [the colour of its blood], then four for each wound: [its middle, how far it reaches], [half of it, how wide], [the way it was cut + which one it is],
// [down, how far its blood has run: 0..1; + 2 for a hole, + 4 for a scratch, + 6 where your fist hit]
#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform sampler2D st_wounds : hint_default_black, filter_nearest, repeat_disable;
instance uniform vec2 hurt : instance_index(12) = vec2(0.0);   // which row is this piece's, how many wounds it has
varying vec3 st_on;
varying vec3 st_out;

float st_wh(float n) { return fract(sin(n * 91.345 + 4.7) * 47453.547); }
float st_wn(float x, float which) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(st_wh(i + which * 37.0), st_wh(i + 1.0 + which * 37.0), f); }

// c: the paint there, left: 1 = no ink, 0 = solid ink.
void st_wounded(inout vec3 c, inout float left) {
	int w_many = int(hurt.y + 0.5), w_row = int(hurt.x + 0.5);
	if (w_many == 0) { return; }
	float dot_ = max(length(dFdx(st_on)), length(dFdy(st_on))) * 0.75;   // one dot of the screen there, metres
	vec3 w_way = normalize(st_out);
	vec4 w_is = texelFetch(st_wounds, ivec2(0, w_row), 0);
	vec3 w_blood = st_paint(texelFetch(st_wounds, ivec2(1, w_row), 0).rgb), w_hue = w_blood / max(max(w_blood.r, max(w_blood.g, w_blood.b)), 0.0001);
	float w_other = w_is.a * (1.0 - smoothstep(0.55, 0.80, w_hue.r - max(w_hue.g, w_hue.b)));   // (1: it bleeds something that isn't red, and a bruise on it is of that)
	for (int i = 0; i < w_many; i++) {
		vec4 w_mid = texelFetch(st_wounds, ivec2(2 + i * 4, w_row), 0);
		vec3 q = st_on - w_mid.xyz;
		if (dot(q, q) > w_mid.w * w_mid.w) { continue; }
		vec4 a = texelFetch(st_wounds, ivec2(3 + i * 4, w_row), 0), b = texelFetch(st_wounds, ivec2(4 + i * 4, w_row), 0), d = texelFetch(st_wounds, ivec2(5 + i * 4, w_row), 0);
		float w_faces = -dot(w_way, b.xyz);
		if (w_faces < 0.08) { continue; }
		float w_which = b.w, w_kind = floor(d.w * 0.5), w_run = d.w - w_kind * 2.0, half_ = length(a.xyz), w_wide = a.w;
		vec3 w_along = a.xyz / half_, w_side = normalize(cross(d.xyz, b.xyz) + w_along * 0.001);
		vec2 p = vec2(dot(q, w_side), dot(q, d.xyz)), w_lies = vec2(dot(w_along, w_side), dot(w_along, d.xyz));   // (looked at the way it was hit, down is down)
		float w_sore = 0.0, w_slit, w_lip, w_wet;   // (w_sore: how much of a bruise is round it)
		// metres in from the edge of each: what's open, the flesh round it, the blood round that
		if (w_kind == 1.0) {   // a hole
			float w_turn = atan(p.y, p.x), w_far = length(p);
			float w_torn = 0.90 + 0.20 * sin(w_turn * 5.0 + w_which) * sin(w_turn * 2.0 + w_which * 3.0) + 0.14 * sin(w_turn * 7.0 + w_which) + 0.08 * sin(w_turn * 11.0 + w_which * 2.0);
			w_slit = w_wide * 0.50 * w_torn - w_far;
			w_lip = w_wide * 0.95 * w_torn - w_far;
			w_wet = w_wide * (1.25 + 0.6 * w_torn * w_torn) - w_far;
		} else if (w_kind == 3.0) {   // your fist: a dent, dark all over, and the skin split from its middle out
			float w_turn = atan(p.y, p.x), w_far = length(p) / w_wide, w_ray = w_turn * 0.79577 + w_which, w_own = mod(floor(w_ray), 5.0);   // (five splits round it)
			float w_long = 0.55 + 0.75 * st_wh(w_own + w_which * 3.0), w_bend = (st_wn(w_far * 5.0, w_which + w_own) - 0.5) * 0.35;
			float w_split = 0.115 * (1.0 - w_far / w_long) * smoothstep(-0.05, 0.18, w_far) - abs(fract(w_ray) - 0.5 + w_bend) * w_far * 1.2566;
			float w_dent = 1.0 + 0.09 * sin(w_turn * 3.0 + w_which) + 0.07 * sin(w_turn * 5.0 + w_which * 2.0) + 0.05 * sin(w_turn * 9.0 + w_which) - w_far, w_soft = dot_ / w_wide;
			c = mix(c, c * mix(vec3(0.52, 0.34, 0.40), 0.34 + 0.22 * w_hue, w_other), smoothstep(-w_soft, w_soft, w_dent));
			c = mix(c, c * 0.55, smoothstep(-w_soft, w_soft, w_dent - 0.42));
			w_slit = max(w_split, 0.13 - w_far) * w_wide;
			w_lip = (max(w_split, 0.13 - w_far) + 0.05) * w_wide;
			w_sore = 0.5 * step(w_long, w_far);
			if (w_sore > 0.0) { w_lip = -1.0; }
			w_wet = (max(w_split, 0.13 - w_far) + 0.11) * w_wide;
			if (w_far > w_long * 1.1) { w_wet = -1.0; }
		} else {
			float s = dot(q, w_along) / half_, w_off = dot(q, cross(b.xyz, w_along));
			float w_taper = max(1.0 - s * s, 0.0), w_rough = st_wn(s * half_ * 38.0, w_which) - 0.5;
			w_off += (w_taper - 0.5) * half_ * 0.10 * (st_wh(w_which) - 0.5);   // (never quite straight)
			float w = w_wide * pow(w_taper, 0.75);
			w_slit = w * (0.46 + 0.22 * w_rough) - abs(w_off);
			w_lip = w * (1.0 + 0.35 * w_rough) - abs(w_off + w * 0.10);
			w_wet = w * (1.55 + 1.5 * max(st_wn(s * half_ * 17.0, w_which + 5.0) - 0.35, 0.0)) - abs(w_off);
			if (abs(s) > 1.0) { w_slit = w_lip = w_wet = -1.0; }
			if (w_kind == 2.0) { w_slit = w * (w_is.a > 0.5 ? 0.30 : 0.55) - abs(w_off); w_lip = w_is.a > 0.5 ? -1.0 : w * 1.2 - abs(w_off + w * 0.3); w_wet = w * 0.9 - abs(w_off); }   // a scratch: one thin line
		}
		if (w_is.a > 0.5 && w_run > 0.001) {   // what runs out of it, in lines down the body
			const float EACH = 0.052;
			float w_cell = floor(p.x / EACH), w_pick = st_wh(w_cell * 3.1 + w_which * 11.0);
			float x = (w_cell + 0.3 + 0.4 * st_wh(w_cell + w_which)) * EACH, w_from = 0.0, w_share = 1.0;
			bool w_runs = true;
			if (w_kind == 1.0 || w_kind == 3.0) {
				w_runs = abs(x) < w_wide * (w_kind == 1.0 ? 1.1 : 0.45);
			} else if (abs(w_lies.x) > 0.25) {   // (from where the cut is over there)
				float s = x / (w_lies.x * half_);
				w_from = s * half_ * w_lies.y;
				w_share = 1.0 - s * s;
				w_runs = abs(s) < 0.92 && w_pick < (w_kind == 2.0 ? 0.2 : 0.62);
			} else {   // (it stands: only out of its lower end)
				w_from = half_ * abs(w_lies.y) * 0.9;
				x = sign(w_lies.y) * half_ * w_lies.x;
				w_runs = abs(p.x - x) < EACH * 0.5;
			}
			if (w_runs) {
				float w_far = w_run * (0.07 + 0.42 * w_pick * w_share) * (w_kind == 2.0 ? 0.35 : 1.0) * clamp(w_wide / 0.03, 0.5, 1.4), w_thick = 0.0060 + 0.0070 * st_wh(w_cell * 1.7 + w_which + 2.0);
				float y = p.y - w_from, t = clamp(y / w_far, 0.0, 1.0);
				float dx = p.x - x + (st_wn(y * 14.0, w_which + w_cell) - 0.5) * 0.010;
				float w_line = w_thick * (1.25 - 0.65 * t) - abs(dx);
				w_line = min(w_line, min(y + 0.01, w_far - y));
				w_line = max(w_line, w_thick * 1.15 - length(vec2(dx, (y - w_far) * 0.7)));   // (the drop at its end)
				w_wet = max(w_wet, w_line);
			}
		}
		float w_red = max(smoothstep(-dot_, dot_, w_wet), w_sore) * w_is.a, w_open = smoothstep(-dot_, dot_, w_lip), w_dark = smoothstep(-dot_, dot_, max(w_slit, w_slit + dot_ * 0.6 * step(0.0, w_lip)));
		c = mix(c, mix(w_blood * 0.25, w_blood, smoothstep(0.0025 - dot_, 0.0025 + dot_, w_wet)), w_red);
		c = mix(mix(c, w_is.rgb, w_open), mix(w_is.rgb, w_blood, w_other), w_sore);
		left = mix(left, 1.0, max(w_open, w_sore));
		left *= 1.0 - w_dark;
	}
}
