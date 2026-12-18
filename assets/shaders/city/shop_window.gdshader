shader_type spatial;
// A shop's window with the shop behind it (a flat quad on a wall; UV 0..1). kind: 0 = the butcher, where
// the meat serves the customers; 1 = used heads, bought and sold; 2 = the cloakroom of
// the club for souls, where you leave your body.
#include "res://assets/shaders/city/city.gdshaderinc"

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
}
