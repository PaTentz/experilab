shader_type spatial;
// The office: behind its glass one stair zigzags up every floor, and on it stands the queue. Every few
// seconds everybody moves up one place.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 stone : source_color = vec4(0.15, 0.165, 0.13, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.62, 0.12, 1.0);
uniform vec4 lamp_b : source_color = vec4(0.48, 0.80, 0.08, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 0.95;

const float STOREY = 3.0;
const float HALF = 6.6;       // the glass, half as wide
const float APART = 1.10;     // between two who wait

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grime = fbm(p * 0.7 + side * 4.0);
	vec3 c = stone.rgb * (0.5 + 0.9 * grime);
	vec3 shine = vec3(0.0);
	float rough = 0.8;
	if (side > 3.5) {   // the roof: lanes to queue in, worn by feet
		vec2 slab = abs(fract(p / 2.0) - 0.5) * 2.0;
		c *= 0.75 + 0.35 * smoothstep(0.0, 0.03 + px, 1.0 - max(slab.x, slab.y));
		float way = mod(floor(p.y / 1.8), 2.0) < 0.5 ? 1.0 : -1.0;
		float mark = 0.9 - abs(fract(p.y / 1.8) * 1.8 - 0.9) - 0.06;
		mark = max(max(mark, p.x * way - 5.2), max(abs(p.x) - 6.8, abs(p.y) - 6.4));
		float worn = in_it(mark, px) * smoothstep(0.35, 0.60, fbm(p * 2.0));
		c = mix(c, lamp.rgb * 0.55, worn);
		shine = lamp.rgb * worn * 0.16;
		vec2 s = vec2(p.x / 0.8, p.y / 1.8);
		vec2 q = (fract(s) - 0.5) * vec2(0.8, 1.8) - vec2(0.0, 0.12 * (mod(floor(s.x), 2.0) * 2.0 - 1.0));
		float shoe = min(length(q * vec2(1.0, 2.2)) - 0.13, length((q + vec2(0.18, 0.0)) * vec2(1.4, 2.2)) - 0.09);
		c *= 1.0 - 0.45 * in_it(shoe, px) * step(max(abs(p.x), abs(p.y)), 6.2);
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		shine += lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1;
	} else {
		c *= 0.7 + 0.4 * smoothstep(0.0, 0.03 + px, abs(fract(p.y / 0.75) - 0.5) * 0.75);
		c *= 1.0 - 0.55 * smoothstep(0.5, 0.8, n2(vec2(p.x * 2.4, p.y * 0.14) + 7.0));
		float glass = max(abs(p.x) - HALF, max(0.5 - p.y, p.y - 14.2));
		float g = in_it(glass, px);
		if (glass < px) {
			vec3 look = normalize(-VIEW);
			vec3 into = vec3(dot(look, TANGENT), dot(look, BINORMAL), max(-dot(look, NORMAL), 0.06));
			vec2 back = p + into.xy / into.z * 2.6;
			vec2 w = p + into.xy / into.z * 0.9;
			float soft = px * (1.0 + 0.9 / into.z / max(length(VERTEX), 1.0));
			float storey = floor(back.y / STOREY);
			vec3 bulb = mix(lamp.rgb, lamp_b.rgb, step(0.5, h1(vec2(storey, side + 2.0))) * 0.75);
			// the back wall: drawers of paper up to the ceiling, floor after floor
			vec2 dr = abs(fract(back / vec2(0.9, 0.5)) - 0.5) * vec2(0.9, 0.5);
			float drawer = step(dr.x, 0.40) * step(dr.y, 0.20);
			float hang = length(vec2((fract(back.x / 4.4) - 0.5) * 4.4, (back.y - storey * STOREY - 2.7) * 1.3));
			vec3 room = pow(bulb, vec3(1.25)) * 0.8 * (0.16 + 0.05 * drawer) * (0.25 + 3.4 * exp(-hang * 1.15)) * (0.7 + 0.5 * h1(floor(back / vec2(0.9, 0.5))));
			room += bulb * 1.3 * in_it(hang - 0.16, soft * 1.5);
			// the stair, and who stands on it
			float moved = (floor(TIME / 3.2) + smoothstep(0.80, 1.0, fract(TIME / 3.2))) * APART;
			float slope = STOREY / (2.0 * HALF);
			for (int i = 0; i < 2; i++) {
				float k = floor(w.y / STOREY) - float(i);
				if (k < 0.0 || k > 4.0) {
					continue;
				}
				float way = mod(k, 2.0) < 0.5 ? 1.0 : -1.0;
				float along = w.x * way + HALF;               // from the foot of this flight
				float y = w.y - k * STOREY;
				float steps = floor(along / 0.44) * 0.44 * slope;
				room = mix(room, vec3(0.006), in_it(max(y - steps - 0.02, steps - 0.22 - y), soft));
				float place = (k * 2.0 * HALF + along - moved) / APART;
				float at = (fract(place) - 0.5) * APART;
				float a = h1(vec2(floor(place), side * 3.0 + 1.0));
				float tall = 1.25 + 0.55 * fract(a * 17.0);
				float d = somebody(vec2(at * way, y - (along - at) * slope - 0.06) / tall, a, TIME * 0.22) * tall;
				float there = in_it(d, soft) * step(0.0, along - at) * step(along - at, 2.0 * HALF);
				float bones = step(0.88, fract(a * 5.3));     // (some waited too long)
				room = mix(room, mix(vec3(0.0), vec3(0.42, 0.38, 0.22), bones), there);
				float post = max(abs(fract(along / 1.1) - 0.5) * 1.1 - 0.015, abs(y - along * slope - 0.5) - 0.5);
				float rail = min(abs(y - along * slope - 1.0) - 0.022, post);
				room = mix(room, vec3(0.10, 0.085, 0.03), in_it(rail, soft) * 0.8);
			}
			vec2 m = abs(vec2(fract((p.x + HALF) / 3.3), fract((p.y - 0.5) / STOREY)) - 0.5) * vec2(3.3, STOREY);
			float bar = in_it(min(1.65 - m.x, STOREY * 0.5 - m.y) - 0.06, px);
			shine = room * brightness * g * (1.0 - bar);
			c = mix(c, mix(vec3(0.01), vec3(0.05, 0.05, 0.04), bar), g);
			rough = mix(rough, mix(0.45, 0.6, bar), g);
		}
		c = mix(c, stone.rgb * 1.5 * (0.6 + 0.6 * grime), in_it(abs(glass - 0.22) - 0.20, px));
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.12;
	EMISSION = shine;
}
