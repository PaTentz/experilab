shader_type spatial;
// The tallest building in town, from outside: gold, columns, a ball in every window. They saved on the inside: from
// in there it's planks, and the people who hold the lamps and the paper dancers behind the windows.
#include "res://assets/shaders/city/towers.gdshaderinc"

uniform vec4 gold : source_color = vec4(0.44, 0.27, 0.065, 1.0);
uniform vec4 plaster : source_color = vec4(0.30, 0.26, 0.19, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.56, 0.17, 1.0);
uniform vec2 middle = vec2(74.0, -74.0);           // of the whole tower: where "inside" is
uniform float tall = 27.0;
uniform vec4 way_in = vec4(-1.0, 0.0, 1.5, 1.1);   // the gap you slide in through: which side (x, z), half as wide, how high

const vec2 ROOM = vec2(2.0, 3.0);   // one window every so many metres

varying vec3 at;
varying vec3 out_of;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_of = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// (in the level's own metres: one side is three blocks, round the gap)
	vec2 from = at.xz - middle;
	vec3 along = cross(vec3(0.0, 1.0, 0.0), out_of);
	vec2 p = vec2(dot(vec3(from.x, 0.0, from.y), along), at.y);
	float px = max(length(dFdx(at)), length(dFdy(at))) * 0.75;
	float soft = max(px, 0.012);
	vec3 c;
	vec3 shine = vec3(0.0);
	float line = 0.0;
	if (abs(out_of.y) > 0.5) {
		c = gold.rgb * (0.5 + 0.5 * fbm(at.xz * 1.5));
		if (out_of.y > 0.0 && at.y > tall - 0.5) {
			line = in_it(abs(6.0 - max(abs(from.x), abs(from.y)) - 0.10) - 0.045, px);
		}
	} else {
		bool outside = dot(from, out_of.xz) > 0.0;
		float wear = fbm(p * 0.9 + out_of.xz * 7.0);
		float x = outside ? p.x : -p.x;   // (the same windows from both sides)
		vec2 id = vec2(floor(x / ROOM.x + 0.5), floor(p.y / ROOM.y));
		vec2 q = vec2(p.x - (outside ? id.x : -id.x) * ROOM.x, p.y - id.y * ROOM.y - 0.45);
		float a = h1(id + abs(out_of.xz) * 9.0 + (from.x + from.y > 0.0 ? 4.0 : 0.0));
		float win = sd_arch(q, 0.52, 2.0);
		bool is_room = id.y > 0.5 && id.y < 8.0 && abs(id.x) < 2.5;
		float flick = 0.85 + 0.2 * n2(vec2(TIME * 2.5, a * 50.0));
		float y = p.y - id.y * ROOM.y;
		float from_floor = min(y, ROOM.y - y);
		if (outside) {
			c = plaster.rgb * (0.45 + 0.6 * wear);
			float col = abs(abs(q.x) - 1.0);   // half a column at each edge of the room
			float flutes = 0.75 + 0.25 * cos(col * 40.0) * clamp(1.0 - px * 12.0, 0.0, 1.0);
			c = mix(c, gold.rgb * (0.45 + 0.6 * wear) * flutes * smoothstep(0.35, 0.05, col), in_it(col - 0.22, soft));
			float beam = from_floor - 0.14;
			c = mix(c, gold.rgb * (0.5 + 0.6 * wear) * (0.7 + 0.5 * smoothstep(0.14, -0.14, beam)), in_it(beam, soft));
			float leaf = abs(length(vec2(mod(p.x, 0.5) - 0.25, from_floor * 1.4)) - 0.15) - 0.03;
			c *= 1.0 - 0.45 * in_it(leaf, soft) * in_it(beam, soft);
			if (is_room) {
				c = mix(c, gold.rgb * 1.15 * (0.6 + 0.5 * wear), in_it(abs(win - 0.11) - 0.07, soft));
				float shell = max(length(q - vec2(0.0, 2.15)) - 0.30, 2.1 - q.y);
				c = mix(c, gold.rgb * (0.8 + 0.4 * sin(atan(q.x, q.y - 2.1) * 16.0)), in_it(shell, soft));
				float is_in = in_it(win, soft);
				float walk = 0.22 * sin(TIME * 0.5 + a * 40.0);
				float who = somebody((q - vec2(walk, 0.12)) / 1.35, fract(a * 2.0) * 0.28, TIME * 0.7) * 1.35;   // (all dancers: they only cut out two)
				who = min(who, sd_line(q, vec2(walk, 0.7), vec2(walk * 0.6, -0.1)) - 0.016);                    // the stick
				vec3 seen = lamp.rgb * flick * (0.30 + 0.60 * exp(-dot(q - vec2(0.15, 1.1), q - vec2(0.15, 1.1)) * 1.4));
				seen *= 1.0 - 0.92 * in_it(who, max(soft, 0.015));
				seen *= 1.0 - 0.85 * in_it(min(abs(q.x), abs(q.y - 1.25)) - 0.018, soft);
				shine = seen * is_in * 0.95;
				c = mix(c, vec3(0.008), is_in);
			} else if (id.y < 0.5) {   // the foot: plain big stones
				vec2 b = vec2(p.x / 1.5 + 0.5 * mod(floor(p.y / 0.75), 2.0), p.y / 0.75);
				vec2 f = (0.5 - abs(fract(b) - 0.5)) * vec2(1.5, 0.75);
				c = plaster.rgb * (0.35 + 0.35 * h1(floor(b)) + 0.3 * wear) * (0.3 + 0.7 * smoothstep(0.0, 0.07, min(f.x, f.y)));
			} else {   // under the roof: the owner, again and again
				vec2 m = q - vec2(0.0, 0.95);
				float coin = length(m) - 0.80;
				c = mix(c, gold.rgb * (0.55 + 0.5 * smoothstep(0.0, -0.1, coin)), in_it(coin, soft));
				float head = min(length(m - vec2(0.0, 0.10)) - 0.33, sd_box(m - vec2(0.0, -0.45), vec2(0.42, 0.17), 0.15));
				head = min(head, sd_box(m - vec2(0.0, 0.50), vec2(0.20, 0.17), 0.02));
				c = mix(c, gold.rgb * 1.7, in_it(head, soft) * in_it(coin + 0.06, soft));
				c *= 1.0 - 0.8 * in_it(length(vec2(abs(m.x) - 0.12, m.y - 0.15)) - 0.05, soft);
			}
		} else {
			c = boards(p, 0.42, vec3(0.105, 0.062, 0.032), px);   // the back
			if (is_room) {
				float is_in = in_it(win, soft);
				vec3 paper = lamp.rgb * flick * 0.30 * (0.6 + 0.5 * n2(q * 3.0 + a * 9.0));
				paper *= 1.0 - 0.6 * in_it(min(abs(q.x), abs(q.y - 1.25)) - 0.02, soft);
				// a ladder; on it somebody with a lamp in one hand and a dancer in the other
				float stand = a < 0.5 ? 0.30 : -0.30;
				vec2 m = q - vec2(stand, 0.0);
				float ladder = min(abs(abs(m.x) - 0.17) - 0.022, max(abs(fract(q.y / 0.32) - 0.5) * 0.32 - 0.02, abs(m.x) - 0.17));
				ladder = max(ladder, q.y - 1.0);
				float bob = 0.05 * sin(TIME * 1.3 + a * 30.0);
				float body = melt(sd_box(m - vec2(0.0, 0.95), vec2(0.15, 0.32), 0.12), length(m - vec2(0.0, 1.42 + bob)) - 0.13, 0.04);
				body = melt(body, min(sd_line(m, vec2(0.0, 0.7), vec2(-0.10, 0.42)), sd_line(m, vec2(0.0, 0.7), vec2(0.12, 0.28))) - 0.05, 0.04);
				vec2 up = vec2(-stand * 1.9, 1.60 + bob * 2.0);
				vec2 low = vec2(-stand * 1.5, 0.75 - bob);
				body = melt(body, min(sd_line(m, vec2(0.0, 1.15), up), sd_line(m, vec2(0.0, 1.10), low)) - 0.035, 0.04);
				float bulb = length(m - up) - 0.09;
				shine = paper * is_in + lamp.rgb * flick * (0.30 * exp(-max(bulb, 0.0) * 5.0));
				c = mix(c, vec3(0.02, 0.013, 0.008), is_in);
				float dark = in_it(min(body, ladder), soft);
				vec3 lit = vec3(0.16, 0.085, 0.035) * (0.4 + 0.9 * exp(-max(bulb, 0.0) * 2.0));
				c = mix(c, lit, dark);
				shine = mix(shine, lit * 0.35, dark);
				shine += lamp.rgb * in_it(bulb, soft) * 1.1;
			} else {
				float brace = abs(q.x * (a < 0.5 ? 0.83 : -0.83) - (q.y - 1.1) * 0.56) - 0.07;
				c = mix(c, vec3(0.15, 0.092, 0.048) * (0.6 + 0.5 * wear), in_it(brace, soft));
			}
			float frame = min(abs(abs(q.x) - 1.0) - 0.09, from_floor - 0.10);
			c = mix(c, vec3(0.17, 0.105, 0.055) * (0.55 + 0.6 * wear), in_it(frame, soft));
			shine *= 1.0 - in_it(frame, soft);
		}
		line = in_it(abs(tall - p.y - 0.10) - 0.045, px);
		if (dot(from, way_in.xy) > 0.0 && abs(dot(out_of.xz, way_in.xy)) > 0.5) {   // round the gap
			float gap = sd_box(p - vec2(0.0, way_in.w * 0.5 - 1.0), vec2(way_in.z, way_in.w * 0.5 + 1.0), 0.0);
			line = max(line, in_it(abs(gap - 0.10) - 0.045, px));
		}
	}
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.12;
	EMISSION = shine + c * 0.10 + EDGE * line;
}
