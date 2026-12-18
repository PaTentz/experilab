shader_type spatial;
// Arrivals' floor: tiles, a yellow line to follow, a hand of water on it with the gates' light in it and somebody's
// goldfish looking for the way out.
#include "res://assets/shaders/city/arrivals.gdshaderinc"

uniform vec4 tile : source_color = vec4(0.070, 0.085, 0.078, 1.0);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float soft = max(px, 0.012);
	float grime = fbm(p * 0.9);
	vec3 c = tiles(p, vec2(0.5), tile.rgb, px) * (0.5 + 0.9 * grime);
	float mid = 0.5 * (LANE.x + LANE.y);
	// follow the line. in the room it goes to the door
	bool in_room = p.y > LANE.y && abs(p.x) < ROOM + 0.5;
	float line = in_room ? abs(abs(p.x) - 0.9) - 0.05 : abs(p.y - mid) - 0.07;
	float dash = in_room ? 0.0 : abs(fract(p.x / 2.5) - 0.5) * 2.5 - 0.85;
	c = mix(c, vec3(0.46, 0.25, 0.025) * (0.5 + 0.7 * grime), in_it(max(line, dash), soft) * smoothstep(0.25, 0.45, n2(p * 6.0) + 0.2));
	// the water
	float pool = smoothstep(0.40, 0.48, fbm(p * 0.35 + 5.0) + 0.04 * n2(p * 4.0));
	vec2 ripple = (vec2(n2(p * vec2(3.0, 5.0) + vec2(TIME * 0.9, 0.0)), n2(p * vec2(3.0, 5.0) + vec2(TIME * 0.7, 30.0))) - 0.5);
	c = mix(c, c * 0.5 + vec3(0.003, 0.016, 0.015), pool);
	vec3 shine = vec3(0.0);
	float g = floor(p.x / GATE + 0.5);
	float x = p.x - g * GATE + ripple.x * 0.8 * pool;
	float off = p.y - LANE.x + ripple.y * 1.2 * pool;
	float glow = exp(-x * x * 0.8) * exp(-max(off, 0.0) * 0.8);
	shine += gate_light(g) * glow * mix(0.05, 0.20, pool) * step(p.y, LANE.y);
	shine += vec3(0.62, 0.43, 0.17) * 0.10 * pool * exp(-max(LANE.y - p.y + ripple.y, 0.0) * 1.1) * step(p.y, LANE.y) * step(ROOM, abs(p.x));
	// one fish to every few metres, along the tunnel and back
	float i = floor(p.x / 6.0);
	float a = h1(vec2(i, 77.0));
	float t = TIME * (0.35 + 0.3 * a) + a * 40.0;
	vec2 f = p - vec2((i + 0.5) * 6.0 + 2.1 * sin(t), mid + (a - 0.5) * 1.6 + 0.5 * sin(t * 2.0));
	f.x *= cos(t) > 0.0 ? 1.0 : -1.0;
	float wag = 0.06 * sin(TIME * 11.0 + a * 9.0);
	float fish = min(length(f * vec2(0.55, 1.7)) - 0.12, max(abs(f.y - wag) + f.x * 0.8 + 0.07, -f.x - 0.32));
	float is_fish = in_it(fish, max(soft, 0.02)) * step(0.3, a) * step(p.y, LANE.y);
	c = mix(c, vec3(0.60, 0.22, 0.02), is_fish * 0.85);
	shine += vec3(0.60, 0.20, 0.02) * is_fish * 0.22;
	vec3 up = normalize(vec3(ripple.x * 0.10 * pool, 1.0, ripple.y * 0.10 * pool));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz);
	ALBEDO = c;
	ROUGHNESS = mix(0.75, 0.25, pool);
	SPECULAR = 0.2;
	EMISSION = shine + c * 0.10;
}
