// Written by tools/comic/writer from res://assets/shaders/city/shop_window.gdshader: don't change it here. (made from: b068431acee99ff03a092f3df88d42d7)
// sheet: st_sheet = city_wall
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
varying float st_hatch;
uniform sampler2D st_sheet : filter_linear_mipmap_anisotropic, repeat_enable;

// A shop's window with the shop behind it (a flat quad on a wall; UV 0..1). kind: 0 = the butcher, where
// the meat serves the customers; 1 = used heads, bought and sold; 2 = the cloakroom of
// the club for souls, where you leave your body.
// What VERTIGO's city looks share: chance, soft edges, somebody behind a curtain, a look into a room.
// Everything is drawn in metres. `px` is always how many metres one pixel covers there: edges are that
// soft, and what's smaller than a pixel fades into its average, so nothing shimmers while you run.

float h1(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 h2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = n2(p) * 0.66 + n2(p * 2.03 + 7.1) * 0.34, k = clamp(fwidth(v) * 0.7, 0.004, 0.2);
	return 0.40 + 0.12 * smoothstep(0.40 - k, 0.40 + k, v) + 0.12 * smoothstep(0.62 - k, 0.62 + k, v);
}

float sd_box(vec2 p, vec2 half_size, float round_by) {
	vec2 q = abs(p) - half_size + round_by;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - round_by;
}

float sd_line(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// a window with a round top: half width w, from y = 0 up to h
float sd_arch(vec2 p, float w, float h) {
	p.y -= h - w;
	return p.y > 0.0 ? length(p) - w : max(abs(p.x) - w, -p.y - (h - w));
}

// how much of the pixel is inside (d < 0)
float in_it(float d, float px) {
	return clamp(0.5 - d / max(px, 1e-4), 0.0, 1.0);
}

float melt(float a, float b, float k) {
	float h = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - h * h * k * 0.25;
}

// Somebody, 1 high, standing at 0: how far p is from their shadow. who = which of them (0..1).
float somebody(vec2 p, float who, float t) {
	float k = floor(who * 7.0);
	float beat = t * (3.0 + who * 2.5) + who * 40.0;
	float s = sin(beat);
	float c = cos(beat * 0.5);
	if (k < 2.0) {   // dancing
		vec2 hip = vec2(0.05 * s, 0.45);
		vec2 neck = hip + vec2(-0.04 * s, 0.30);
		float d = sd_line(p, hip, neck) - 0.075;
		d = melt(d, length(p - neck - vec2(0.02 * s, 0.14)) - 0.085, 0.03);
		d = melt(d, sd_line(p, hip, vec2(-0.10, 0.0)) - 0.035, 0.04);
		d = melt(d, sd_line(p, hip, vec2(0.11, 0.04 * max(s, 0.0))) - 0.035, 0.04);
		d = melt(d, sd_line(p, neck, neck + vec2(-0.20, 0.12 + 0.12 * s)) - 0.027, 0.03);
		return melt(d, sd_line(p, neck, neck + vec2(0.20, 0.12 - 0.12 * s)) - 0.027, 0.03);
	}
	if (k < 3.0) {   // too many arms
		float d = sd_box(p - vec2(0.0, 0.40), vec2(0.10, 0.38), 0.10);
		d = melt(d, length(p - vec2(0.0, 0.86)) - 0.10, 0.03);
		for (int i = 0; i < 4; i++) {
			float y = 0.36 + float(i) * 0.11;
			float w = sin(beat + float(i) * 1.3) * 0.12;
			d = melt(d, sd_line(p, vec2(0.0, y), vec2(-0.27, y + w)) - 0.02, 0.03);
			d = melt(d, sd_line(p, vec2(0.0, y), vec2(0.27, y - w)) - 0.02, 0.03);
		}
		return d;
	}
	if (k < 4.0) {   // two heads, not agreeing
		float d = sd_box(p - vec2(0.0, 0.34), vec2(0.15, 0.32), 0.12);
		vec2 a = vec2(-0.13 + 0.03 * s, 0.82 + 0.02 * c);
		vec2 b = vec2(0.13 + 0.03 * s, 0.82 - 0.02 * c);
		d = melt(d, sd_line(p, vec2(0.0, 0.6), a) - 0.035, 0.05);
		d = melt(d, sd_line(p, vec2(0.0, 0.6), b) - 0.035, 0.05);
		d = min(d, min(length(p - a) - 0.085, length(p - b) - 0.095));
		return melt(d, sd_line(p, vec2(0.1, 0.5), vec2(0.30, 0.62 + 0.10 * s)) - 0.025, 0.03);
	}
	if (k < 5.0) {   // a bag of tentacles with one big head
		float d = length((p - vec2(0.0, 0.66)) * vec2(1.0, 0.85)) - 0.24;
		for (int i = 0; i < 5; i++) {
			float x = (float(i) - 2.0) * 0.10;
			float sway = sin(p.y * 9.0 + beat + float(i) * 1.7) * 0.05 * (1.0 - p.y);
			d = melt(d, max(abs(p.x - x - sway) - 0.028, max(p.y - 0.6, -p.y)), 0.06);
		}
		return d;
	}
	if (k < 6.0) {   // hammering on the wall
		float hit = abs(fract(beat * 0.16) * 2.0 - 1.0);
		hit = hit * hit;
		float d = sd_line(p, vec2(-0.04, 0.45), vec2(0.0, 0.76)) - 0.085;
		d = melt(d, length(p - vec2(0.02, 0.91)) - 0.085, 0.02);
		d = melt(d, min(sd_line(p, vec2(-0.04, 0.45), vec2(-0.13, 0.0)), sd_line(p, vec2(-0.04, 0.45), vec2(0.09, 0.0))) - 0.038, 0.04);
		vec2 hand = mix(vec2(0.30, 0.72), vec2(0.10, 1.02), hit);
		d = melt(d, sd_line(p, vec2(0.0, 0.73), hand) - 0.028, 0.03);
		vec2 way = normalize(mix(vec2(0.9, 0.3), vec2(-0.2, 1.0), hit));
		d = min(d, sd_line(p, hand, hand + way * 0.16) - 0.012);
		vec2 q = p - hand - way * 0.16;
		return min(d, sd_box(vec2(dot(q, way), dot(q, vec2(-way.y, way.x))), vec2(0.03, 0.07), 0.01));
	}
	// a very long neck, looking about
	float d = length((p - vec2(0.0, 0.20)) * vec2(0.8, 1.0)) - 0.19;
	vec2 head = vec2(0.22 * c, 0.86 + 0.03 * s);
	vec2 mid = vec2(-0.10 * c, 0.58);
	d = melt(d, min(sd_line(p, vec2(0.0, 0.3), mid), sd_line(p, mid, head)) - 0.032, 0.05);
	d = melt(d, length((p - head) * vec2(0.8, 1.2)) - 0.075, 0.03);
	return min(d, sd_line(p, head, head + vec2(0.03, 0.13)) - 0.008);
}

// A curtained window's light: p = metres from the middle of its bottom edge, wide and high as said.
vec3 curtain(vec2 p, vec2 size, vec3 light, float chance, float t, float px) {
	float folds = 0.5 + 0.5 * sin(p.x * 31.0 / size.x + 3.0 * n2(vec2(p.x * 4.0, chance * 50.0)) + 0.6 * sin(p.y * 1.5));
	float gap = abs(p.x + size.x * (chance - 0.5) * 0.3);   // where the two halves meet
	float open = smoothstep(0.02 + 0.06 * chance, 0.0, gap - 0.02) * 0.5;
	float bulb = exp(-dot(p - vec2(0.0, size.y * 0.72), p - vec2(0.0, size.y * 0.72)) / (size.y * size.y * 0.35));
	vec3 c = light * (0.42 + 0.22 * folds + 0.75 * bulb + open);
	float walk = sin(t * 0.23 + chance * 60.0) * size.x * 0.26;
	float tall = size.y * 0.86;
	float d = somebody(vec2(p.x - walk, p.y) / tall, fract(chance * 7.31), t) * tall;
	float soft = max(px, size.y * 0.025);
	float shadow = clamp(0.5 - d / soft, 0.0, 1.0) * step(0.22, fract(chance * 13.7));   // (some are empty)
	return c * (1.0 - 0.88 * shadow);
}

// Looking through a pane into a box of a room: p = where on the pane (0..room), look = the way you look
// (z = into the wall). How far until a wall; `at` = where on it; `side` = which (0 walls, 1 floor or ceiling, 2 back).
float room_hit(vec2 p, vec3 look, vec3 room, out vec3 at, out float side) {
	look += vec3(1e-4);
	vec3 far = (step(vec3(0.0), look) * room - vec3(p, 0.0)) / look;
	float d = min(far.z, min(far.x, far.y));
	side = d == far.z ? 2.0 : (d == far.y ? 1.0 : 0.0);
	at = vec3(p, 0.0) + look * d;
	return d;
}

// the surface tilted by a height (metres) that's known three times: here, a step along u, a step along v
vec3 tilted(vec3 n, vec3 u, vec3 v, float h, float hu, float hv, float stp) {
	return normalize(n - u * (hu - h) / stp - v * (hv - h) / stp);
}


uniform vec2 size = vec2(6.0, 2.8);       // the quad's size, metres
uniform int kind = 0;
uniform float shop_depth = 3.0;
uniform vec4 lamp : source_color = vec4(1.0, 0.80, 0.52, 1.0);
uniform vec4 awning_a : source_color = vec4(0.75, 0.68, 0.50, 1.0);
uniform vec4 awning_b : source_color = vec4(0.08, 0.35, 0.28, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.05;

float steak(vec2 p) {   // a T-bone
	float d = length(p * vec2(0.85, 0.70) - vec2(0.0, 0.02)) - 0.30;
	d = melt(d, length(p - vec2(0.10, -0.30)) - 0.20, 0.15);
	return d;
}

vec4 butcher(vec2 p, float z_layer, float t, float px_in, out vec3 glow) {
	float px = px_in;
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	if (z_layer < 0.5) {   // at the back: what's hanging from the hooks
		for (int i = 0; i < 4; i++) {
			float x = -2.1 + float(i) * 1.4;
			float sway = 0.06 * sin(t * 0.9 + float(i) * 2.0);
			vec2 q = vec2(p.x - x - sway * (2.4 - p.y), p.y);
			c = mix(c, vec4(0.25, 0.25, 0.25, 1.0), in_it(max(abs(q.x) - 0.012, 2.05 - q.y), px));
			float leg = melt(length((q - vec2(0.0, 1.72)) * vec2(1.35, 0.85)) - 0.26, sd_line(q, vec2(0.0, 1.6), vec2(0.05, 1.05)) - 0.09, 0.15);
			leg = melt(leg, sd_line(q, vec2(0.05, 1.05), vec2(0.22, 0.98)) - 0.055, 0.06);   // (with the shoe still on)
			vec3 skin = mod(float(i), 2.0) < 0.5 ? vec3(0.30, 0.50, 0.25) : vec3(0.70, 0.50, 0.38);
			c = mix(c, vec4(skin * (0.7 + 0.5 * n2(q * 9.0)), 1.0), in_it(leg, px));
			c = mix(c, vec4(0.10, 0.08, 0.10, 1.0), in_it(max(leg, q.y - 1.12), px));
			c = mix(c, vec4(0.50, 0.06, 0.05, 1.0), in_it(max(leg, 1.88 - q.y), px));
		}
	} else if (z_layer < 1.5) {   // behind the counter: him, with his hat and his cleaver
		vec2 q = (p - vec2(0.45 + 0.35 * sin(t * 0.5), 1.42 + 0.02 * sin(t * 5.0))) / 1.45;
		px /= 1.45;
		float chop = pow(abs(sin(t * 2.2)), 3.0);
		float d = steak(q);
		c = mix(c, vec4(0.86, 0.70, 0.55, 1.0), in_it(d - 0.035, px));
		c = mix(c, vec4(vec3(0.72, 0.16, 0.14) * (0.75 + 0.5 * n2(q * vec2(14.0, 5.0))), 1.0), in_it(d, px));
		float bone = min(sd_line(q, vec2(-0.02, 0.36), vec2(0.03, -0.35)) - 0.025, sd_line(q, vec2(-0.16, 0.22), vec2(0.15, 0.24)) - 0.025);
		c = mix(c, vec4(0.85, 0.80, 0.65, 1.0), in_it(bone, px));
		vec2 eye = vec2(abs(q.x) - 0.11, q.y - 0.12);
		c = mix(c, vec4(0.95, 0.95, 0.88, 1.0), in_it(length(eye) - 0.065, px));
		c = mix(c, vec4(0.0, 0.0, 0.0, 1.0), in_it(length(eye - vec2(0.0, -0.01)) - 0.028, px));
		float smile = max(abs(length(q - vec2(0.0, -0.02)) - 0.13) - 0.014, q.y + 0.06);
		c = mix(c, vec4(0.12, 0.0, 0.0, 1.0), in_it(smile, px));
		float hat = min(sd_box(q - vec2(0.0, 0.47), vec2(0.17, 0.11), 0.05), length(q * vec2(0.7, 1.2) - vec2(0.0, 0.70)) - 0.15);
		c = mix(c, vec4(0.90, 0.88, 0.82, 1.0), in_it(hat, px));
		vec2 hand = vec2(-0.52, 0.05 + 0.34 * chop);
		c = mix(c, vec4(0.72, 0.20, 0.16, 1.0), in_it(sd_line(q, vec2(-0.30, 0.0), hand) - 0.045, px));
		vec2 blade = q - hand - vec2(-0.12, 0.13);
		c = mix(c, vec4(0.72, 0.78, 0.78, 1.0), in_it(sd_box(blade, vec2(0.15, 0.095), 0.01), px));
	} else {   // the counter, and who's on it; and a customer, waiting with a number
		float counter = sd_box(p - vec2(0.4, 0.42), vec2(2.3, 0.50), 0.04);
		c = mix(c, vec4(vec3(0.42, 0.44, 0.40) * (0.7 + 0.4 * step(0.5, fract(p.x * 2.5))), 1.0), in_it(counter, px));
		c = mix(c, vec4(0.22, 0.12, 0.07, 1.0), in_it(sd_box(p - vec2(0.4, 0.94), vec2(2.4, 0.05), 0.01), px));
		for (int i = 0; i < 4; i++) {   // somebody's hands and feet, laid out nicely
			vec2 q = p - vec2(1.0 + float(i) * 0.42, 1.03);
			float d = length(q * vec2(0.8, 1.6)) - 0.10;
			for (int k = 0; k < 4; k++) {
				d = min(d, sd_line(q, vec2(0.0), vec2(-0.12 + 0.07 * float(k), 0.15)) - 0.018);
			}
			c = mix(c, vec4(mix(vec3(0.72, 0.52, 0.40), vec3(0.35, 0.55, 0.30), step(1.5, float(i))), 1.0), in_it(d, px));
		}
		vec2 q = p - vec2(-2.15, 0.0);
		float d = somebody(q / 1.75, 0.99, t * 0.8) * 1.75;
		c = mix(c, vec4(0.16, 0.30, 0.26, 1.0), in_it(d, px));
	}
	return c;
}

vec4 heads(vec2 p, float z_layer, float t, float px, out vec3 glow) {
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	if (z_layer < 0.5) {
		return c;
	}
	float tall = 0.92;
	float row = floor(p.y / tall);
	if (z_layer < 1.5) {   // shelves of jars, each with somebody in it
		float wide = 0.80;
		float i = floor(p.x / wide + 0.5);
		vec2 q = vec2(p.x - i * wide, p.y - row * tall);
		float a = h1(vec2(i + 9.0, row + 4.0));
		c = mix(c, vec4(0.24, 0.13, 0.07, 1.0), in_it(abs(q.y - 0.03) - 0.035, px));
		float jar = sd_box(q - vec2(0.0, 0.42), vec2(0.29, 0.34), 0.10);
		vec3 juice = mix(vec3(0.55, 0.95, 0.25), vec3(0.15, 0.85, 0.75), step(0.5, a));
		glow = juice * 0.30 * in_it(jar, px) + juice * 0.5 * in_it(abs(jar) - 0.012, px);
		c = mix(c, vec4(0.45, 0.35, 0.15, 1.0), in_it(sd_box(q - vec2(0.0, 0.79), vec2(0.22, 0.035), 0.01), px));
		vec2 h = q - vec2(0.02 * sin(t + a * 9.0), 0.42 + 0.025 * sin(t * 1.3 + a * 20.0));
		float head = length(h * vec2(1.0 + 0.5 * a, 1.45 - 0.5 * a)) - 0.20;
		head = melt(head, sd_box(h + vec2(0.0, 0.17), vec2(0.06, 0.05), 0.02), 0.06);
		vec3 skin = a < 0.33 ? vec3(0.75, 0.52, 0.40) : (a < 0.66 ? vec3(0.35, 0.60, 0.40) : vec3(0.80, 0.55, 0.15));
		float there = in_it(head, px);
		c = mix(c, vec4(skin * (0.6 + 0.4 * n2(h * 12.0)), 1.0), there);
		glow *= 1.0 - there * 0.8;
		float eyes = 1.0 + floor(a * 3.0);   // one, two or three
		float s = (fract(h.x / 0.13 + 0.5 * eyes) - 0.5) * 0.13;
		float within = step(abs(h.x), eyes * 0.065);
		float blink = step(0.04, fract(t * 0.21 + a * 7.0));
		float eye = length(vec2(s, (h.y - 0.04) * mix(8.0, 1.0, blink))) - 0.048;
		c = mix(c, vec4(0.92, 0.90, 0.80, 1.0), in_it(eye, px) * within);
		c = mix(c, vec4(0.0, 0.0, 0.0, 1.0), in_it(length(vec2(s - 0.015 * sin(t * 0.6 + a * 5.0), h.y - 0.04)) - 0.020, px) * within * blink);
		c = mix(c, vec4(0.15, 0.02, 0.03, 1.0), in_it(sd_line(h, vec2(-0.06, -0.09 - 0.03 * a), vec2(0.06, -0.09 + 0.03 * a)) - 0.010, px));
	}
	return c;
}

vec4 cloakroom(vec2 p, float z_layer, float t, float px, out vec3 glow) {
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	if (z_layer < 1.5) {   // two rails of bodies on hangers, each with its number
		float y = z_layer < 0.5 ? 2.42 : 2.20;
		float wide = z_layer < 0.5 ? 0.52 : 0.74;
		c = mix(c, vec4(0.30, 0.26, 0.16, 1.0), in_it(abs(p.y - y) - 0.02, px));
		float i = floor(p.x / wide + z_layer * 0.5);
		float a = h1(vec2(i + 20.0, z_layer + 3.0));
		if (a > 0.14) {   // (somebody went home)
			vec2 q = vec2((fract(p.x / wide + z_layer * 0.5) - 0.5) * wide, y - p.y);
			q.x += q.y * 0.05 * sin(t * 0.8 + a * 20.0);
			float hanger = min(sd_line(q, vec2(0.0, 0.0), vec2(0.0, 0.16)), min(sd_line(q, vec2(0.0, 0.16), vec2(-0.17, 0.26)), sd_line(q, vec2(0.0, 0.16), vec2(0.17, 0.26)))) - 0.012;
			float d = sd_box(q - vec2(0.0, 0.55), vec2(0.15, 0.30), 0.10);
			d = melt(d, length(q - vec2(0.07, 0.27)) - 0.105, 0.04);             // the head, hanging forward
			d = melt(d, sd_line(vec2(abs(q.x), q.y), vec2(0.17, 0.32), vec2(0.19, 0.92)) - 0.042, 0.04);
			d = melt(d, sd_line(vec2(abs(q.x), q.y), vec2(0.07, 0.80), vec2(0.07, 1.42)) - 0.055, 0.05);
			vec3 skin = a < 0.40 ? vec3(0.30, 0.50, 0.24) : (a < 0.70 ? vec3(0.72, 0.46, 0.33) : vec3(0.25, 0.42, 0.55));
			vec3 suit = mix(vec3(0.35, 0.08, 0.20), vec3(0.10, 0.20, 0.30), step(0.5, fract(a * 9.0)));
			vec3 body = q.y > 0.42 && q.y < 1.34 && abs(q.x) < 0.165 ? suit : skin;
			c = mix(c, vec4(body * (0.65 + 0.4 * n2(q * 8.0)) * (z_layer < 0.5 ? 0.45 : 1.0), 1.0), in_it(d, px));
			vec2 eye = vec2(abs(q.x - 0.07) - 0.04, q.y - 0.27);
			c = mix(c, vec4(0.02, 0.01, 0.01, 1.0), in_it(min(sd_line(eye, vec2(-0.02), vec2(0.02)), sd_line(eye, vec2(-0.02, 0.02), vec2(0.02, -0.02))) - 0.006, px));
			c = mix(c, vec4(0.40, 0.34, 0.20, 1.0), in_it(hanger, px));
			float tag = sd_box(q - vec2(-0.05, 0.58), vec2(0.06, 0.045), 0.01);
			c = mix(c, vec4(0.85, 0.78, 0.55, 1.0), in_it(tag, px));
		}
	} else {   // the counter, the bell, and whoever takes your body
		c = mix(c, vec4(0.16, 0.03, 0.09, 1.0), in_it(sd_box(p - vec2(1.3, 0.40), vec2(1.5, 0.46), 0.03), px));
		c = mix(c, vec4(0.55, 0.32, 0.08, 1.0), in_it(sd_box(p - vec2(1.3, 0.89), vec2(1.6, 0.05), 0.01), px));
		c = mix(c, vec4(0.75, 0.50, 0.12, 1.0), in_it(max(length(p - vec2(0.4, 0.94)) - 0.09, 0.94 - p.y), px));
		vec2 q = p - vec2(1.7 + 0.12 * sin(t * 0.6), 0.75 + 0.05 * sin(t * 1.3));
		float d = somebody(q / 1.5, 0.35, t * 0.6) * 1.5;
		glow = vec3(0.05, 0.80, 0.50) * (0.20 + 0.6 * smoothstep(-0.10, 0.0, d)) * in_it(d, max(px, 0.03)) * step(0.95, p.y);
	}
	return c;
}

void fragment() {
	vec3 st_n = NORMAL;
	float st_more = 0.0;

	vec2 p = vec2(UV.x, 1.0 - UV.y) * size;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), -dot(look, BINORMAL), -dot(look, NORMAL));
	if (dot(BINORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz) > 0.0) {
		into.y = -into.y;
	}
	vec3 at;
	float side;
	float far = room_hit(p, into, vec3(size, shop_depth), at, side);
	vec2 tile = fract((side > 1.5 ? at.xy : (side > 0.5 ? at.xz : at.zy)) * 2.5);
	vec3 wall = (kind == 0 ? vec3(0.30, 0.31, 0.25) : vec3(0.10, 0.055, 0.03)) * (0.7 + 0.3 * step(0.06, min(tile.x, tile.y)));
	if (kind == 0) {
		wall = mix(wall, vec3(0.22, 0.008, 0.006), smoothstep(0.50, 0.60, fbm(at.xy * 1.3 + at.z) + 0.10 * (1.0 - at.y / size.y)) * 0.9);
	}
	vec3 bulb = lamp.rgb * (0.12 + 1.3 * exp(-length(at - vec3(size.x * 0.5, size.y - 0.4, shop_depth * 0.5)) * 0.75));
	vec3 room = wall * bulb;
	vec2 m = p - vec2(size.x * 0.5, 0.0);
	for (int i = 0; i < 3; i++) {
		float z = shop_depth * (0.88 - 0.32 * float(i));
		if (far * into.z < z) {
			continue;
		}
		vec2 q = m + into.xy / max(into.z, 0.02) * z;
		float soft = px * (1.0 + z / max(into.z, 0.2) / max(length(VERTEX), 1.0));
		vec3 glow;
		vec4 c = kind == 0 ? butcher(q, float(i), TIME, soft, glow) : (kind == 1 ? heads(q, float(i), TIME, soft, glow) : cloakroom(q, float(i), TIME, soft, glow));
		room = mix(room, c.rgb * lamp.rgb * 0.72, c.a) + glow;
	}
	float frame = min(min(p.x, size.x - p.x), min(p.y, size.y - p.y)) - 0.09;
	float bar = max(in_it(frame, px), in_it(abs(abs(m.x) - size.x / 6.0) - 0.035, px) * 0.0);
	float hem = size.y - 0.42 - 0.07 * abs(sin(p.x * 3.14159 * 1.5));   // the awning's edge, in scallops
	float cloth = in_it(hem - p.y, px);
	float stripe = step(0.5, fract(p.x * 0.75));
	vec3 paint = mix(awning_a.rgb, awning_b.rgb, stripe) * (0.6 + 0.5 * smoothstep(size.y - 0.5, size.y, p.y));
	vec3 solid = mix(vec3(0.10, 0.06, 0.04), paint, cloth);
	float cover_it = max(bar, cloth);
	ALBEDO = mix(vec3(0.01), solid, cover_it);
	EMISSION = room * brightness * (1.0 - cover_it) + paint * cloth * 0.10;
	ROUGHNESS = mix(0.08, 0.8, cover_it);

	{
		const vec3 LUM = vec3(0.3, 0.6, 0.1);
		// what shines by itself is paint too, always lit
		float st_lp = dot(ALBEDO, LUM), st_lg = dot(EMISSION, LUM);
		float st_g = st_lg / max(st_lp * 0.45 + st_lg, 0.0005) * smoothstep(0.004, 0.012, st_lg), st_kg = clamp(fwidth(st_g) * 0.7, 0.01, 0.3);
		float st_on = smoothstep(0.5 - st_kg, 0.5 + st_kg, st_g);
		vec3 st_c = mix(ALBEDO + EMISSION * 0.5, EMISSION, st_on);
		float st_l = max(dot(st_c, LUM), 0.0002);
		float st_far = min(fwidth(st_lg) * 0.8, 0.8) * st_on * smoothstep(0.03, 0.08, length(fwidth(st_at)));   // (a thin light from far stays as strong as from near)
		vec3 st_hue = max(mix(vec3(1.0), st_c / st_l, mix(1.18, 0.92, smoothstep(0.25, 0.55, st_l))), 0.0);
		float st_red = smoothstep(2.2, 4.0, st_c.r / max(max(st_c.g, st_c.b), 0.0005)) * (1.0 - st_on);   // (red paint: darker and wine, bright red is only for "dodge")
		st_l = st_l * mix(1.0, 0.62, st_red) + st_far;
		st_hue = mix(st_hue, st_hue * vec3(0.80, 1.0, 1.0) + vec3(0.0, 0.10, 0.22), st_red);
		// flat steps, each a little lighter than the last (never enough for a line between two)
		float st_s = log2(max(sqrt(st_l), 0.03)) / 0.34, st_f = floor(st_s), st_ks = clamp(fwidth(st_s) * 0.7, 0.02, 0.5);
		float st_v = exp2((st_f + smoothstep(0.5 - st_ks, 0.5 + st_ks, st_s - st_f)) * 0.34);
		st_v = mix(st_v * 1.12 + 0.09, clamp(st_v * 1.08, 0.30, 1.0), st_on);
		// the pen
		float st_ink = 0.0;
		st_hatch = 0.5;
		if (true) {
			vec3 st_n3 = normalize(st_way), st_w = abs(st_n3);
			vec2 st_p = (st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? vec2(st_at.z, -st_at.y) : vec2(st_at.x, -st_at.y)) / 8.0;
			vec4 st_t = texture(st_sheet, st_p);
			float st_foot = length(fwidth(st_at)), st_calm = smoothstep(0.016, 0.040, st_foot), st_simple = smoothstep(0.020, 0.075, st_foot);
			float st_k = clamp(fwidth(st_t.r) * 0.8, 0.004, 0.45);
			st_ink = smoothstep(0.5 - st_k, 0.5 + st_k, st_t.r) * (1.0 - st_simple);
			float st_dark = 0.02 + 0.14 * smoothstep(-0.25, -0.7, st_n3.y) + 0.14 * smoothstep(0.1, -0.5, dot(st_n3, vec3(0.45, 0.60, 0.66))) + st_more;
			if (false && st_w.y < 0.62) {   // (a wall: darker at its foot, under its top edge and along its corners)
				st_dark += 0.42 * smoothstep(min(1.5, UV2.y * 0.4), 0.0, UV.y) + 0.26 * smoothstep(0.9, 0.1, UV2.y - UV.y) * step(1.6, UV2.y) + 0.22 * smoothstep(0.7, 0.0, UV2.x * 0.5 - abs(UV.x)) * step(2.0, UV2.x);
			}
			st_dark *= mix(0.25, 1.0, smoothstep(0.62, 0.46, st_v));   // (light paint is a face, a sign, a tooth: hardly a stroke on it)
			float st_kh = clamp(fwidth(st_t.a) * 0.7, 0.02, 0.5);
			st_ink = max(st_ink, (1.0 - smoothstep(st_dark - st_kh, st_dark + st_kh, st_t.a)) * smoothstep(0.04, 0.10, st_dark) * (1.0 - st_calm));
			st_v *= mix(1.0, 0.72, smoothstep(0.12, 0.7, st_dark) * st_calm * (1.0 - st_on));      // (far away: a darker tone instead of strokes)
			float st_kt = clamp(fwidth(st_t.b) * 0.7, 0.01, 0.12), st_kp = clamp(fwidth(st_t.g) * 0.8, 0.004, 0.45);
			st_v *= mix(1.0, mix(0.93, 1.07, smoothstep(0.5 - st_kt, 0.5 + st_kt, st_t.b)), 1.0 - st_on);
			st_v *= mix(1.0, 1.22, smoothstep(0.5 - st_kp, 0.5 + st_kp, st_t.g) * (1.0 - st_simple) * (1.0 - st_on));
			st_ink *= 1.0 - st_on;
			st_hatch = st_t.a;
		}
		float st_left = 1.0 - st_ink;
		vec3 st_out = st_hue * st_v * st_v;
		st_shine = 0.0;
		ALBEDO = st_out * (1.0 - st_on) * st_left * st_left;
		EMISSION = st_out * max(st_on, 0.36 * smoothstep(0.10, 0.16, st_g) * st_left * st_left);   // (light that falls on it from something the game paints there: the lava)
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;
		st_true = normalize(st_n);
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
}

void vertex() {
	{ // where on the thing (metres, its own space or the world's)
		bool st_own = false;
		st_at = st_own ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		st_way = st_own ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	}
}


void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.70, 1.30, st_hatch);
}
