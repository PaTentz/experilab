shader_type spatial;
// Eyeballs that look at something (the Witness). Each is a true ball, so which way a point faces says where on
// the eye it is. Baked in: colour = the way its socket faces, alpha = its own number; UV.x = how big it is.

uniform vec4 white : source_color = vec4(0.62, 0.56, 0.44, 1.0);
uniform vec4 vein : source_color = vec4(0.30, 0.05, 0.03, 1.0);
uniform vec4 iris : source_color = vec4(0.55, 0.36, 0.08, 1.0);
uniform vec4 iris_b : source_color = vec4(0.10, 0.22, 0.20, 1.0);      // the other colour they come in
uniform vec4 lid : source_color = vec4(0.22, 0.18, 0.15, 1.0);
uniform float iris_size : hint_range(0.05, 1.5) = 0.62;                // radians from its middle
uniform float pupil : hint_range(0.0, 1.0) = 0.42;                     // share of the iris
uniform float slit : hint_range(0.0, 1.0) = 0.0;                       // 1 = a slit like a goat's, lying down
uniform float lids : hint_range(0.0, 1.0) = 0.55;                      // how far open they are at rest (1 = no lids at all)
uniform float glow : hint_range(0.0, 8.0) = 0.0;                       // light from its iris
uniform float rove : hint_range(0.0, 1.5) = 0.75;                      // how far they look about when they aren't watching

instance uniform float watch : hint_range(0.0, 1.0) = 0.0;             // 0 = each looks somewhere else, 1 = all at `target`
instance uniform vec3 target = vec3(0.0);                              // in the world
instance uniform float burn : hint_range(0.0, 1.0) = 0.0;              // they light up (just before the gaze)

instance uniform float shut_tight : hint_range(0.0, 1.0) = 0.0;        // squeezed shut, whatever else they do (they don't all do it at once)

varying vec3 ball_way;
varying vec3 gaze;
varying vec3 out_way;
varying vec3 long_way;
varying float own;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float hash3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	ball_way = NORMAL;
	own = COLOR.a;
	out_way = normalize(COLOR.rgb * 2.0 - 1.0);
	vec3 middle = VERTEX - NORMAL * UV.x;
	long_way = abs(out_way.y) > 0.5 ? normalize(vec3(middle.x, 0.0, middle.z) + vec3(1e-4)) : normalize(cross(vec3(0.0, 1.0, 0.0), out_way));
	vec3 up_way = cross(out_way, long_way);
	// where it looks: about, in jumps; or at you
	float beat = TIME * (0.5 + hash(own) * 0.7) + own * 37.0;
	float n0 = floor(beat), k = smoothstep(0.0, 0.12, fract(beat));
	vec2 a = mix(vec2(hash(n0 + own), hash(n0 + own + 5.3)), vec2(hash(n0 + 1.0 + own), hash(n0 + own + 6.3)), k) * 2.0 - 1.0;
	vec3 about = normalize(out_way + (long_way * a.x + up_way * a.y * 0.6) * rove);
	vec3 at_you = normalize((inverse(MODEL_MATRIX) * vec4(target, 1.0)).xyz - middle);
	at_you = normalize(out_way * max(dot(at_you, out_way), 0.35) + (at_you - out_way * dot(at_you, out_way)));   // (as far round as an eye can turn)
	gaze = normalize(mix(about, at_you, smoothstep(0.0, 1.0, clamp(watch * 1.6 - own * 0.6, 0.0, 1.0))));
}

void fragment() {
	vec3 d = normalize(ball_way);
	vec3 up_way = cross(out_way, long_way);
	float off = acos(clamp(dot(d, gaze), -1.0, 1.0));
	vec3 side = d - gaze * dot(d, gaze);
	float r = off / iris_size;
	float ang = atan(dot(side, up_way), dot(side, long_way));
	float threads = noise3(vec3(cos(ang) * 7.0, sin(ang) * 7.0, r * 1.6 + own * 20.0));
	float own_pupil = pupil * (1.0 - 0.45 * watch);
	float p = mix(r, length(vec2(dot(side, long_way) * 0.55, dot(side, up_way) * 2.6)) / iris_size, slit);
	vec3 c = white.rgb * (0.75 + 0.35 * noise3(d * 5.0 + own * 9.0));
	float vn = smoothstep(0.035, 0.0, abs(noise3(d * 7.0 + own * 31.0) - 0.5)) * smoothstep(1.0, 2.4, r);
	c = mix(c, vein.rgb, vn * 0.8 + smoothstep(1.6, 3.2, r) * 0.45);
	vec3 col = mix(iris.rgb, iris_b.rgb, step(0.72, hash(own + 2.0)));
	col *= 0.45 + 1.1 * threads;
	float in_iris = smoothstep(1.03, 0.95, r);
	c = mix(c, col * (1.0 - 0.75 * smoothstep(0.72, 1.0, r)), in_iris);
	float in_pupil = smoothstep(own_pupil + 0.05, own_pupil - 0.02, p);
	c = mix(c, vec3(0.002), in_pupil);
	float lit = in_iris * (1.0 - in_pupil) * (glow + burn * 9.0) * (0.4 + threads);
	// its lids: an almond, and it blinks
	float u = dot(d, long_way), v = dot(d, up_way);
	float blink_t = fract(TIME * (0.13 + hash(own + 8.0) * 0.12) + own * 7.0);
	float open = lids * (1.0 + 0.9 * watch) * (1.0 - smoothstep(0.02, 0.0, abs(blink_t - 0.5) - 0.012) * (1.0 - watch));
	open *= 1.0 - smoothstep(own * 0.4, own * 0.4 + 0.6, shut_tight);
	float edge = open * 0.95 * sqrt(max(1.0 - u * u * 1.15, 0.0));
	float shut = lids >= 1.0 && shut_tight <= 0.0 ? 0.0 : smoothstep(edge - 0.02, edge + 0.02, abs(v + 0.06));
	float fold = 0.5 + 0.5 * sin((abs(v) - edge) * 42.0 + noise3(d * 9.0) * 3.0);
	vec3 lid_c = lid.rgb * (0.55 + 0.6 * fold) * (0.8 + 0.4 * noise3(d * 14.0));
	lid_c = mix(lid_c, vein.rgb * 0.6, smoothstep(0.10, 0.0, abs(v + 0.06) - edge) * 0.8);   // (wet at its rim)
	c = mix(c * (1.0 - 0.55 * smoothstep(edge - 0.30, edge, abs(v + 0.06)) * step(lids, 0.999)), lid_c, shut);
	ALBEDO = c;
	ROUGHNESS = mix(0.06, 0.62, shut);
	SPECULAR = 0.6;
	CLEARCOAT = (1.0 - shut) * 0.8;
	CLEARCOAT_ROUGHNESS = 0.04;
	EMISSION = col * lit * (1.0 - shut);
}
