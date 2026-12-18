shader_type spatial;
// A vending machine as big as a house: shelves of things nobody should sell, coils, keys, the slot they drop
// into. Now and then one is bought and falls. The shelves sit behind the glass, so they shift as you run past.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 body : source_color = vec4(0.02, 0.20, 0.26, 1.0);
uniform vec4 trim : source_color = vec4(0.85, 0.36, 0.04, 1.0);
uniform vec4 lamp : source_color = vec4(0.45, 0.95, 0.85, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const vec2 CELL = vec2(2.0, 2.2);      // one ware's place, metres
const vec2 FIRST = vec2(-7.5, 3.2);    // the glass's corner; 6 wide, 4 high

// One ware, standing on its shelf at 0, about 1.6 high: rgb = its color, a = is it there; glow = its own light.
vec4 ware(vec2 p, float a, float t, float px, out vec3 glow) {
	glow = vec3(0.0);
	vec4 c = vec4(0.0);
	float kind = floor(a * 7.99);
	float b = fract(a * 41.7);
	if (kind < 1.0) {   // a planet
		vec2 q = p - vec2(0.0, 0.80);
		float d = length(q) - 0.52;
		float band = n2(vec2(q.y * 7.0 + 0.6 * n2(q * 4.0 + t * 0.3), b * 30.0 + q.x * 0.8 + t * 0.15));
		vec3 land = mix(mix(vec3(0.05, 0.25, 0.55), vec3(0.75, 0.30, 0.08), step(0.5, b)), vec3(0.75, 0.70, 0.45), smoothstep(0.35, 0.7, band));
		float ring = abs(length((q + vec2(q.y * 0.35, 0.0)) * vec2(1.0, 4.2)) - 0.80) - 0.07;
		c = mix(c, vec4(0.75, 0.60, 0.35, 1.0), in_it(ring, px) * step(0.0, q.y));
		c = mix(c, vec4(land * (0.35 + 0.9 * smoothstep(-0.6, 0.6, q.x * -0.6 + q.y)), 1.0), in_it(d, px));
		c = mix(c, vec4(0.85, 0.70, 0.40, 1.0), in_it(ring, px) * step(q.y, 0.0));
	} else if (kind < 4.0) {   // a jar: a brain, a grandma, somebody unborn
		float jar = sd_box(p - vec2(0.0, 0.80), vec2(0.56, 0.74), 0.20);
		vec3 juice = kind < 2.0 ? vec3(0.35, 0.90, 0.12) : (kind < 3.0 ? vec3(0.95, 0.60, 0.15) : vec3(0.05, 0.75, 0.60));
		float within = in_it(jar, px);
		c = vec4(juice * 0.22, within);
		glow = juice * (0.10 + 0.25 * smoothstep(0.0, 1.5, p.y)) * within + juice * 0.7 * in_it(abs(jar) - 0.015, px);
		vec2 q = p - vec2(0.0, 0.78 + 0.04 * sin(t * 1.1 + b * 20.0));
		if (kind < 2.0) {
			float d = length(q * vec2(0.85, 1.15)) - 0.34;
			float fold = sin(q.x * 26.0 + 5.0 * sin(q.y * 11.0)) * 0.5 + 0.5;
			c = mix(c, vec4(mix(vec3(0.45, 0.14, 0.16), vec3(0.95, 0.52, 0.50), fold) * step(0.015, abs(q.x)), 1.0), in_it(d, px));
			float stem = sd_line(q, vec2(0.0, -0.25), vec2(0.06 * sin(t), -0.55)) - 0.045;
			c = mix(c, vec4(0.70, 0.35, 0.32, 1.0), in_it(stem, px));
		} else if (kind < 3.0) {
			float cardigan = sd_box(q - vec2(0.0, -0.50), vec2(0.36, 0.30), 0.16);
			c = mix(c, vec4(mix(vec3(0.45, 0.10, 0.30), vec3(0.65, 0.25, 0.42), step(0.5, fract(q.y * 9.0))), 1.0), in_it(cardigan, px));
			float bun = length(q - vec2(0.0, 0.46));
			float hair = min(length(q - vec2(0.0, 0.08)) - 0.33, bun - 0.15);
			c = mix(c, vec4(vec3(0.62, 0.62, 0.60) * (0.8 + 0.3 * sin(bun * 60.0)), 1.0), in_it(hair, px));
			float face = length(q * vec2(1.05, 0.95)) - 0.25;
			c = mix(c, vec4(0.80, 0.55, 0.40, 1.0), in_it(face, px));
			vec2 eye = vec2(abs(q.x) - 0.115, q.y - 0.03);
			float blink = step(0.05, fract(t * 0.23 + b));
			c = mix(c, vec4(0.92, 0.95, 0.90, 1.0), in_it(length(eye) - 0.095, px));
			c = mix(c, vec4(0.02, 0.02, 0.02, 1.0), in_it(length(eye * vec2(1.0, mix(6.0, 1.0, blink))) - 0.035, px));
			float glasses = min(abs(length(eye) - 0.10), max(abs(q.y - 0.04), abs(q.x) - 0.03)) - 0.014;
			c = mix(c, vec4(0.65, 0.40, 0.08, 1.0), in_it(glasses, px));
			c = mix(c, vec4(0.30, 0.04, 0.05, 1.0), in_it(max(abs(length(q - vec2(0.0, -0.22)) - 0.09) - 0.012, -0.17 - q.y), px));
		} else {
			float curl = length(q - vec2(0.05, 0.12)) - 0.24;
			curl = melt(curl, sd_line(q, vec2(0.10, -0.05), vec2(-0.08, -0.32)) - 0.13, 0.12);
			curl = melt(curl, sd_line(q, vec2(-0.08, -0.32), vec2(0.18, -0.36 + 0.05 * sin(t * 2.0))) - 0.05, 0.08);
			c = mix(c, vec4(0.80, 0.42, 0.34, 1.0), in_it(curl, px));
			c = mix(c, vec4(0.01, 0.01, 0.01, 1.0), in_it(length(q - vec2(-0.05, 0.12)) - 0.09, px));
			glow += vec3(0.7, 0.9, 0.8) * in_it(length(q - vec2(-0.08, 0.15)) - 0.025, px);
		}
		c = mix(c, vec4(0.40, 0.30, 0.12, 1.0), in_it(sd_box(p - vec2(0.0, 1.56), vec2(0.46, 0.09), 0.03), px));
	} else if (kind < 5.0) {   // an eye, looking
		vec2 q = p - vec2(0.0, 0.66);
		float d = length(q) - 0.58;
		float vein = smoothstep(0.06, 0.0, abs(n2(q * 5.0 + b * 9.0) - 0.5)) * smoothstep(0.2, 0.55, length(q));
		c = mix(c, vec4(mix(vec3(0.82, 0.80, 0.70), vec3(0.65, 0.08, 0.06), vein) * (0.55 + 0.55 * smoothstep(-0.6, 0.5, q.y)), 1.0), in_it(d, px));
		vec2 way = q - 0.20 * vec2(sin(t * 0.7 + b * 30.0), 0.5 * sin(t * 0.43 + b * 11.0));
		vec3 iris = mix(vec3(0.02, 0.50, 0.45), vec3(0.75, 0.45, 0.02), step(0.5, b));
		c = mix(c, vec4(iris * (0.6 + 0.6 * fract(atan(way.y, way.x) * 5.0)), 1.0), in_it(length(way) - 0.24, px));
		c = mix(c, vec4(0.0, 0.0, 0.0, 1.0), in_it(length(way) - 0.11, px));
	} else if (kind < 6.0) {   // a hand, waving
		vec2 q = p;
		q.x += p.y * 0.16 * sin(t * 2.2 + b * 10.0);
		float d = sd_line(q, vec2(0.0, 0.0), vec2(0.0, 0.45)) - 0.17;
		d = melt(d, sd_box(q - vec2(0.0, 0.72), vec2(0.28, 0.26), 0.12), 0.1);
		for (int i = 0; i < 4; i++) {
			float x = -0.21 + 0.14 * float(i);
			d = melt(d, sd_line(q, vec2(x, 0.85), vec2(x * 1.35, 1.35 + 0.08 * sin(t * 3.0 + float(i)) - 0.5 * x * x)) - 0.062, 0.03);
		}
		d = melt(d, sd_line(q, vec2(0.22, 0.62), vec2(0.50, 0.92)) - 0.070, 0.05);
		vec3 skin = b < 0.5 ? vec3(0.30, 0.55, 0.22) : vec3(0.78, 0.48, 0.34);
		c = mix(c, vec4(skin * (0.75 + 0.4 * n2(q * 8.0)), 1.0), in_it(d, px));
		c = mix(c, vec4(0.40, 0.02, 0.02, 1.0), in_it(max(d, q.y - 0.14), px));
	} else if (kind < 7.0) {   // an egg, not for long
		vec2 q = p - vec2(0.02 * sin(t * 18.0) * step(0.8, fract(t * 0.3 + b)), 0.68);
		float d = length(q * vec2(1.15, q.y > 0.0 ? 0.80 : 1.0)) - 0.58;
		float spot = step(0.62, n2(q * 6.0 + b * 40.0));
		c = mix(c, vec4(mix(vec3(0.55, 0.65, 0.45), vec3(0.20, 0.35, 0.10), spot) * (0.5 + 0.6 * smoothstep(-0.6, 0.6, q.y)), 1.0), in_it(d, px));
		float crack = abs(q.y - 0.12 - 0.10 * (abs(fract(q.x * 4.0) - 0.5) * 4.0 - 1.0)) - 0.07;
		float open = in_it(max(crack, d + 0.04), px);
		c = mix(c, vec4(0.01, 0.01, 0.0, 1.0), open);
		float eyes = length(vec2(abs(q.x - 0.06 * sin(t)) - 0.12, q.y - 0.12)) - 0.055;
		glow = vec3(0.9, 0.75, 0.1) * open * in_it(eyes, px) * step(0.1, fract(t * 0.4 + b));
	} else {   // a city in a glass ball
		vec2 q = p - vec2(0.0, 0.82);
		float ball = length(q) - 0.60;
		float within = in_it(ball, px);
		c = vec4(0.01, 0.05, 0.10, within);
		float i = floor(q.x / 0.15);
		float top = -0.28 + 0.48 * h1(vec2(i, b * 50.0)) * (1.0 - abs(q.x));
		c = mix(c, vec4(0.04, 0.03, 0.05, 1.0), within * in_it(q.y - top, px));
		vec2 w = fract(q / vec2(0.05, 0.07)) - 0.5;
		float lit = step(0.5, h1(floor(q / vec2(0.05, 0.07)))) * step(max(abs(w.x), abs(w.y)), 0.3) * clamp(1.4 - px * 30.0, 0.15, 1.0);
		glow = vec3(1.0, 0.65, 0.2) * within * in_it(q.y - top + 0.03, px) * lit;
		vec2 fl = fract(q * 5.0 + vec2(0.3 * sin(t), t * 0.5)) - 0.5;
		glow += vec3(0.5, 0.7, 0.7) * within * in_it(length(fl) / 5.0 - 0.014, px) + vec3(0.3, 0.8, 0.8) * in_it(abs(ball) - 0.014, px) * 0.6;
		c = mix(c, vec4(0.30, 0.14, 0.05, 1.0), in_it(sd_box(p - vec2(0.0, 0.14), vec2(0.48, 0.14), 0.03), px));
	}
	return c;
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	vec3 look = normalize(-VIEW);
	vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.05));
	float grime = fbm(p * 0.8 + side * 7.0);
	vec3 c = body.rgb * (0.45 + 0.9 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.45 + 0.3 * grime;
	float metal = 0.35;
	if (side > 3.5) {   // its top: ribbed sheets, vents
		float rib = abs(fract(p.x) - 0.5);
		c *= 0.55 + 0.5 * smoothstep(0.02, 0.08 + px, rib);
		float vent = sd_box(abs(p) - vec2(5.2), vec2(1.5), 0.2);
		c = mix(c, vec3(0.02 + 0.06 * step(0.5, fract(p.y * 3.0))), in_it(vent, px));
		c = mix(c, vec3(0.22, 0.09, 0.03), smoothstep(0.55, 0.75, fbm(p * 1.1)) * 0.7);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine = trim.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		float t = TIME;
		vec2 last = FIRST + CELL * vec2(6.0, 4.0);
		float glass = sd_box(p - (FIRST + last) * 0.5, (last - FIRST) * 0.5, 0.25);
		c = mix(c, trim.rgb * (0.5 + 0.5 * grime), in_it(abs(glass - 0.16) - 0.10, px));
		if (glass < px) {
			vec3 room = mix(vec3(0.0, 0.035, 0.045), lamp.rgb * 0.10, smoothstep(0.0, 9.0, p.y - FIRST.y));
			float soft = px * (1.0 + 1.0 / into.z / max(length(VERTEX), 1.0));
			// which one is being bought
			float turn = floor(t / 7.0) + side * 5.0;
			float f = fract(t / 7.0) * 7.0;
			vec2 sold = floor(vec2(h1(vec2(turn, 3.0)) * 5.99, 1.0 + h1(vec2(turn, 8.0)) * 2.99));
			vec2 at = (p + into.xy / into.z - FIRST) / CELL;   // (the wares stand a metre in)
			vec2 id = floor(at);
			if (id.x >= 0.0 && id.x < 6.0 && id.y >= 0.0 && id.y < 4.0) {
				vec2 q = vec2(fract(at.x) - 0.5, fract(at.y)) * CELL - vec2(0.0, 0.20);
				float lit = 0.30 + 0.80 * exp(-length(q - vec2(0.0, 2.0)) * 0.9);
				room += lamp.rgb * 0.16 * lit * lit;
				if (!(id == sold && f > 1.2)) {
					vec3 glow;
					float push = id == sold ? 1.0 + 0.10 * smoothstep(0.0, 1.2, f) : 1.0;
					vec4 w = ware(q / push, h1(id + vec2(side * 13.0 + 2.0, 31.0)), t, soft, glow);
					room = mix(room, w.rgb * lit * 0.9, w.a) + glow * 0.8;
				}
				room = mix(room, vec3(0.05, 0.07, 0.07), in_it(abs(q.y + 0.10) - 0.10, soft));
			}
			// the coils and the price tags, nearer to the glass
			vec2 near = (p + into.xy / into.z * 0.45 - FIRST) / CELL;
			if (near.x > 0.0 && near.x < 6.0 && near.y > 0.0 && near.y < 4.0) {
				vec2 q = vec2(fract(near.x) - 0.5, fract(near.y)) * CELL;
				float coil = 1.0;
				for (int i = -2; i < 3; i++) {
					coil = min(coil, abs(length((q - vec2(float(i) * 0.36, 0.52)) * vec2(2.6, 1.0)) - 0.34) - 0.022);
				}
				room = mix(room, vec3(0.20, 0.26, 0.26), in_it(coil, px) * 0.85);
				room = mix(room, vec3(0.12, 0.15, 0.15), in_it(abs(q.y - 0.09) - 0.09, px));
				float tag = sd_box(q - vec2(0.0, 0.09), vec2(0.28, 0.075), 0.02);
				float digits = step(0.35, h1(floor(q * vec2(16.0, 22.0)) + floor(near) * 7.0));
				room += trim.rgb * in_it(tag, px) * mix(0.5, 0.15 + 0.9 * digits, clamp(1.3 - px * 25.0, 0.0, 1.0));
			}
			if (f > 1.2) {   // falling
				vec2 from = FIRST + CELL * (sold + vec2(0.5, 0.09));
				vec2 q = p + into.xy / into.z * 0.35 - from + vec2(0.0, 5.5 * (f - 1.2) * (f - 1.2));
				if (abs(q.x) < 1.0 && q.y > -0.3 && q.y < 2.0) {
					vec3 glow;
					float tip = 0.5 * (f - 1.2);
					q = mat2(vec2(cos(tip), sin(tip)), vec2(-sin(tip), cos(tip))) * q;
					vec4 w = ware(q / 1.12, h1(sold + vec2(side * 13.0 + 2.0, 31.0)), t, px, glow);
					room = mix(room, w.rgb, w.a) + glow;
				}
			}
			room += lamp.rgb * 0.018 * smoothstep(0.10, 0.0, abs(fract((p.x + p.y * 0.7) / 9.0 + 0.3) - 0.5) - 0.05);   // the glass itself
			float g = in_it(glass, px);
			shine = room * brightness * g;
			c = mix(c, vec3(0.01), g);
			rough = mix(rough, 0.45, g);
			metal *= 1.0 - g;
		}
		// the panel: a screen, keys, a hole for your arm
		vec2 q = p - vec2(6.25, 0.0);
		float plate = sd_box(q - vec2(0.0, 7.6), vec2(1.20, 4.4), 0.15);
		c = mix(c, vec3(0.035, 0.04, 0.045) * (0.6 + 0.8 * grime), in_it(plate, px));
		float screen = sd_box(q - vec2(0.0, 11.0), vec2(0.95, 0.55), 0.08);
		float dots = step(0.45, h1(floor(q * vec2(9.0, 7.0)) + floor(t * 0.7)));
		shine += lamp.rgb * in_it(screen, px) * (0.10 + 0.55 * dots * step(abs(q.y - 11.0), 0.30));
		vec2 k = (q - vec2(-0.95, 7.2)) / vec2(0.633, 0.70);
		vec2 kid = floor(k);
		if (kid.x >= 0.0 && kid.x < 3.0 && kid.y >= 0.0 && kid.y < 4.0) {
			float key = sd_box((fract(k) - 0.5) * vec2(0.633, 0.70), vec2(0.24, 0.26), 0.06);
			float pressed = step(0.93, h1(kid + floor(t * 1.5)));
			shine += mix(trim.rgb * 0.35, lamp.rgb * 1.1, pressed) * in_it(key, px) * (0.5 + 0.5 * h1(kid));
		}
		vec2 m = q - vec2(0.0, 5.5);
		float hole = length(m) - 0.62;
		c = mix(c, vec3(0.30, 0.32, 0.30), in_it(abs(hole - 0.08) - 0.08, px));
		c = mix(c, vec3(0.0), in_it(hole, px));
		float bite = max(hole, 0.30 + 0.28 * abs(fract(atan(m.y, m.x) * 1.91) - 0.5) - length(m));   // (it has teeth)
		c = mix(c, vec3(0.45, 0.42, 0.30), in_it(bite, px));
		float run = smoothstep(0.42, 0.62, n2(vec2(q.x * 7.0, p.y * 0.25 + side))) * smoothstep(0.65, 0.2, abs(q.x));
		run *= smoothstep(1.2 + 1.5 * n2(vec2(q.x * 5.0, 1.0)), 3.2, p.y) * step(p.y, 5.1);
		c = mix(c, vec3(0.16, 0.006, 0.005), run);
		// where it drops; somebody in there, feeling about
		float flap = sd_box(p - vec2(-1.5, 1.55), vec2(3.6, 0.95), 0.15);
		c = mix(c, trim.rgb * 0.45, in_it(flap - 0.14, px));
		float drop = in_it(flap, px);
		c = mix(c, vec3(0.012, 0.015, 0.015), drop);
		vec2 h = p - vec2(-2.8 + 1.1 * sin(t * 0.5 + side), 0.62);
		vec2 palm = vec2(0.25 * sin(t * 1.7), 0.42);
		float arm = sd_line(h, vec2(0.0, 1.3), palm) - 0.16;
		for (int i = 0; i < 4; i++) {
			vec2 tip = vec2(-0.27 + 0.18 * float(i), -0.40 + 0.05 * sin(t * 6.0 + float(i) * 1.4));
			arm = melt(arm, sd_line(h - palm, vec2(0.0), tip) - 0.055, 0.05);
		}
		c = mix(c, vec3(0.24, 0.42, 0.16) * (0.6 + 0.5 * smoothstep(1.3, 0.0, h.y)), in_it(arm, px) * drop);
		float edge = min(UV2.x * 0.5 - abs(p.x), UV2.y - p.y);
		c = mix(c, trim.rgb * 0.5, in_it(edge - 0.16, px));
		c *= 1.0 - 0.45 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.5, p.y * 0.15) + 14.0)) * in_it(-glass, px);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.12;
	EMISSION = shine;
}
