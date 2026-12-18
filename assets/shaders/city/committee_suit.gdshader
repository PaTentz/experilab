shader_type spatial;
// What the Welcome Committee wears: one suit for all of them (the spire's base), shirt collar and bow tie on the step
// above it. Inside the suit: the tourist information (racks of leaflets, the model city's desk). World-aligned.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 cloth : source_color = vec4(0.035, 0.075, 0.105, 1.0);
uniform vec4 shirt : source_color = vec4(0.46, 0.43, 0.35, 1.0);
uniform vec4 tie : source_color = vec4(0.80, 0.33, 0.04, 1.0);

const vec3 EDGE = vec3(0.04, 0.90, 0.50);

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 weave(vec2 p, float px) {
	float near = clamp(1.0 - px * 14.0, 0.0, 1.0);
	float threads = mix(0.9, 0.75 + 0.3 * step(0.5, fract((p.x + p.y) / 0.12)), near);
	float pin = in_it(abs(fract(p.x / 0.55) - 0.5) * 0.55 - 0.018, px);
	return mix(cloth.rgb * threads * (0.75 + 0.5 * fbm(p * 0.9)), vec3(0.16, 0.22, 0.24), pin * 0.7);
}

// 16 m wide, 3.8 high: lapels, buttons, a pocket
vec3 jacket(vec2 p, float px) {
	float soft = max(px, 0.015);
	vec3 c = weave(p, px);
	float m = abs(p.x);
	c *= 1.0 - 0.5 * in_it(abs(m - 6.9 - 0.15 * sin(p.y)) - 0.03, 0.06);           // where the sleeves start
	float v = 2.9 * clamp((p.y - 0.2) / 3.6, 0.0, 1.0);                             // the V the shirt shows in
	c = mix(c, c * 0.3, in_it(abs(p.x - 0.03) - 0.025, px) * step(p.y, 0.6));
	float lapel_out = v + 1.35 * smoothstep(0.2, 2.5, p.y) - 1.1 * smoothstep(2.5, 2.62, p.y) * (1.0 - smoothstep(2.62, 3.5, p.y));
	float lapel = max(v - m, m - lapel_out);
	c = mix(c, cloth.rgb * vec3(1.5, 1.35, 1.3) * (0.7 + 0.5 * n2(p * 3.0)), in_it(lapel, soft));
	c *= 1.0 - 0.55 * in_it(abs(m - lapel_out) - 0.03, 0.05) * step(0.3, p.y);
	float front = in_it(m - v, soft);
	vec3 s = shirt.rgb * (0.7 + 0.3 * fbm(p * 1.2)) * (1.0 - 0.35 * smoothstep(0.35, 0.0, v - m));
	s *= 1.0 - 0.4 * in_it(abs(p.x - 0.22) - 0.015, px);
	float button = length(vec2(p.x, (fract(p.y / 0.9) - 0.5) * 0.9)) - 0.11;
	s = mix(s, vec3(0.20, 0.17, 0.12), in_it(button, soft));
	c = mix(c, s, front);
	vec2 q = vec2(p.x - 5.0, p.y - 2.35);                                           // the pocket, a handkerchief with a nose's worth in it
	float cloth_up = max(abs(q.x) - 0.75, max(-q.y, q.y - 0.35 - 0.30 * abs(fract(q.x * 0.9 + 0.2) - 0.5)));
	c = mix(c, vec3(0.55, 0.24, 0.05) * (0.7 + 0.4 * n2(q * 6.0)), in_it(cloth_up, soft));
	c = mix(c, cloth.rgb * 1.6, in_it(sd_box(q + vec2(0.0, 0.10), vec2(0.95, 0.13), 0.02), soft));
	return c;
}

// 10 m wide, 3 high: the collar and the bow tie
vec3 collar(vec2 p, float px) {
	float soft = max(px, 0.015);
	float m = abs(p.x);
	vec3 c = shirt.rgb * (0.55 + 0.35 * fbm(p * 1.1));
	float wing = max(m - 4.4, max(0.35 + 0.28 * m - p.y, 0.12 - m));
	c *= 1.0 - 0.5 * in_it(wing - 0.12, 0.2);
	c = mix(c, shirt.rgb * (0.85 + 0.35 * fbm(p * 0.8)), in_it(wing, soft));
	c *= 1.0 - 0.3 * in_it(abs(wing + 0.14) - 0.012, px) * step(0.5, fract(p.x * 5.0));   // stitches
	vec2 q = vec2(m, p.y - 1.35);
	float lobe = max(abs(q.y) - 0.40 - 0.27 * q.x, max(0.2 - q.x, q.x - 3.1 + 0.25 * cos(q.y * 2.2)));
	c *= 1.0 - 0.55 * in_it(lobe - 0.10, 0.25);
	vec2 d = (fract(vec2(p.x, q.y) / 0.62 + vec2(0.5 * mod(floor(q.y / 0.62), 2.0), 0.0)) - 0.5) * 0.62;
	vec3 silk = mix(tie.rgb, vec3(0.04, 0.42, 0.34), in_it(length(d) - 0.16, soft));
	silk *= 0.55 + 0.55 * smoothstep(0.2, 1.7, q.x) - 0.25 * in_it(abs(q.y - 0.14 * sin(q.x * 2.0)) - 0.04, 0.12) * smoothstep(2.4, 0.4, q.x);
	c = mix(c, silk, in_it(lobe, soft));
	float knot = sd_box(q, vec2(0.48, 0.52), 0.18);
	c = mix(c, tie.rgb * (0.95 + 0.3 * q.y), in_it(knot, soft));
	c *= 1.0 - 0.6 * in_it(abs(knot) - 0.03, 0.05);
	return c;
}

// the racks: places to see, if you have to
vec3 leaflets(vec2 p, float px, out vec3 shine) {
	float soft = max(px, 0.006);
	vec2 cell = vec2(0.86, 1.06);
	vec2 s = vec2(p.x / cell.x, (p.y - 0.36) / cell.y);
	vec2 id = floor(s);
	vec2 q = (fract(s) - 0.5) * cell;
	float a = h1(id + 4.0);
	float b = h1(id + 33.0);
	vec3 c = vec3(0.15, 0.075, 0.030) * (0.5 + 0.8 * n2(vec2(p.x * 1.5, p.y * 22.0)));
	shine = vec3(0.0);
	if (id.y < 0.0 || id.y > 2.0) {
		return c;
	}
	c = mix(c, c * 0.35, in_it(sd_box(q, cell * 0.5 - 0.05, 0.02), soft));
	float lean = (b - 0.5) * 0.12;
	vec2 l = q - vec2(lean * 0.4, 0.03);
	l.x += l.y * lean;
	float sheet = in_it(sd_box(l, vec2(0.29, 0.41), 0.01), soft);
	vec3 sky = a < 0.25 ? vec3(0.04, 0.34, 0.36) : (a < 0.5 ? vec3(0.55, 0.22, 0.04) : (a < 0.75 ? vec3(0.42, 0.06, 0.20) : vec3(0.24, 0.34, 0.05)));
	vec3 page = sky * (0.55 + 0.9 * smoothstep(-0.3, 0.4, l.y));
	vec3 ink = vec3(0.60, 0.54, 0.38);
	vec2 m = l - vec2(0.0, 0.10);
	float art;
	float kind = floor(b * 5.0);
	if (kind < 1.0) {          // an eye
		art = max(length(m * vec2(0.75, 1.3)) - 0.15, -(length(m) - 0.06));
	} else if (kind < 2.0) {   // a hill with a door
		art = max(length(m + vec2(0.0, 0.16)) - 0.22, -sd_arch(m + vec2(0.0, 0.16), 0.05, 0.13));
	} else if (kind < 3.0) {   // somebody waving
		art = somebody((m + vec2(0.0, 0.18)) / 0.38, a, TIME * 0.3) * 0.38;
	} else if (kind < 4.0) {   // a hole
		art = abs(length(m * vec2(1.0, 2.0)) - 0.15) - 0.02;
	} else {                   // two moons
		art = min(length(m - vec2(-0.08, 0.05)) - 0.09, length(m - vec2(0.12, -0.04)) - 0.05);
	}
	page = mix(page, ink, in_it(art, soft));
	float line = max(abs(fract((l.y + 0.41) / 0.075) - 0.5) * 0.075 - 0.014, max(l.y + 0.19, abs(l.x) - 0.12 - 0.11 * h1(vec2(floor((l.y + 0.41) / 0.075), a))));
	page = mix(page, ink, in_it(line, soft));
	float taken = step(0.10, fract(a * 17.0));   // (somebody really went)
	c = mix(c, page, sheet * taken);
	shine = page * 0.16 * sheet * taken;
	c = mix(c, vec3(0.20, 0.10, 0.04), in_it(sd_box(q + vec2(0.0, cell.y * 0.5 - 0.17), vec2(cell.x * 0.5 - 0.04, 0.09), 0.01), soft));
	return c;
}

void fragment() {
	bool runs_x = abs(out_of.z) > 0.5;
	bool lies = abs(out_of.y) > 0.5;
	vec2 p = lies ? at.xz : vec2((runs_x ? at.x * sign(out_of.z) : -at.z * sign(out_of.x)), at.y);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 c;
	vec3 shine = vec3(0.0);
	vec2 spot = abs(at.xz + out_of.xz * 0.3);
	bool inside = max(spot.x, spot.y) < 7.2 && at.y < 3.85;
	if (lies) {
		vec2 e = UV2 * 0.5 - abs(UV);
		if (out_of.y > 0.5 && at.y > 0.5) {   // what you stand on outside, and the desk
			c = at.y < 2.0 ? vec3(0.11, 0.055, 0.022) * (0.6 + 0.7 * n2(vec2(p.x * 2.0, p.y * 20.0)))
				: (at.y < 5.0 ? weave(p, px) : shirt.rgb * (0.45 + 0.4 * fbm(p)));
			shine = EDGE * in_it(abs(min(e.x, e.y) - 0.10) - 0.045, px) * 1.1;
		} else if (out_of.y > 0.5) {          // the room's floor
			vec2 t = p / 1.0;
			float odd = mod(floor(t.x) + floor(t.y), 2.0);
			vec2 g = (0.5 - abs(fract(t) - 0.5)) * 1.0;
			c = mix(vec3(0.030, 0.050, 0.052), vec3(0.105, 0.090, 0.060), odd) * (0.6 + 0.7 * fbm(p * 1.3));
			c *= 0.5 + 0.5 * smoothstep(0.0, 0.02 + px, min(g.x, g.y));
		} else if (at.y < 1.5 || !inside) {   // above a vent
			c = cloth.rgb;
			shine = EDGE * 0.05;
		} else {                              // the lining of the jacket is the ceiling
			vec2 t = vec2(p.x + p.y, p.x - p.y) / 1.3;
			vec2 f = abs(fract(t) - 0.5);
			c = vec3(0.050, 0.135, 0.140) * (0.45 + 0.5 * smoothstep(0.0, 0.12, 0.5 - max(f.x, f.y)));
			shine = c * 0.10;
		}
	} else if (UV2.x < 1.05 && min(abs(at.x), abs(at.z)) < 1.6) {                // beside a vent
		c = cloth.rgb;
		float wide = max(length(dFdx(UV)), length(dFdy(UV))) * 0.75;
		shine = EDGE * (in_it(abs(UV2.x * 0.5 - abs(UV.x) - 0.10) - 0.045, wide) * 1.1 + 0.05);
	} else if (at.y > 4.19) {
		c = collar(vec2(p.x, at.y - 4.2), px);
		shine = c * 0.14 + EDGE * in_it(abs(7.2 - at.y - 0.10) - 0.045, px) * 1.1;
	} else if (at.y > 3.79) {
		c = weave(p, px);
		shine = EDGE * in_it(abs(4.2 - at.y - 0.10) - 0.045, px) * 1.1;
	} else {
		float gap = 9.0;
		if (runs_x ? at.z > 6.9 : at.x > 6.9) {   // the vents: in the south and the east wall
			gap = sd_box(p, vec2(1.5, 1.1), 0.0);
		}
		if (max(spot.x, spot.y) < 3.2) {       // the desk's sides
			c = vec3(0.12, 0.06, 0.024) * (0.5 + 0.8 * n2(vec2(p.x * 1.5, p.y * 22.0)));
			c *= 0.5 + 0.5 * smoothstep(0.0, 0.03, abs(fract(p.x / 1.3) - 0.5) * 1.3 - 0.02);
			shine = EDGE * in_it(abs(0.9 - at.y - 0.08) - 0.035, px) * 0.8;
		} else if (inside) {
			c = leaflets(p, px, shine);
		} else {
			c = jacket(p, px);
			shine = c * 0.16;
		}
		float frame = in_it(gap - 0.22, px);
		c = mix(c, cloth.rgb * 0.8, frame);
		shine = mix(shine, EDGE * in_it(abs(gap - 0.09) - 0.045, px) * 1.1, frame);
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.08;
	EMISSION = shine;
}
