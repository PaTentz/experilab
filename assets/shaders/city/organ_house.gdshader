shader_type spatial;
// The organ: the street's breath goes in at the bottom and comes out singing. Every pipe has a mouth.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 brass : source_color = vec4(0.46, 0.25, 0.055, 1.0);
uniform vec4 wood : source_color = vec4(0.085, 0.030, 0.030, 1.0);
uniform vec4 lamp : source_color = vec4(1.0, 0.46, 0.07, 1.0);
uniform vec4 breath : source_color = vec4(0.08, 0.80, 0.75, 1.0);
uniform float brightness : hint_range(0.0, 4.0) = 1.0;

const float PIPE = 1.14;

// how wide the mouth of pipe n is open: they take turns, a wave along the front
float sings(float n, float side) {
	float t = TIME * 0.9 + side * 2.0;
	float a = sin(t + n * 0.55) * 0.5 + 0.5;
	float b = sin(t * 0.43 - n * 1.3) * 0.5 + 0.5;
	return smoothstep(0.35, 0.95, a * 0.65 + b * 0.5);
}

void fragment() {
	vec2 p = UV;
	float side = floor(COLOR.g * 10.0 + 0.5);
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float grain = fbm(p * vec2(5.0, 0.6) + side * 3.0);
	vec3 c = wood.rgb * (0.5 + 1.0 * grain);
	vec3 shine = vec3(0.0);
	vec3 n = NORMAL;
	float rough = 0.6;
	float metal = 0.0;
	if (side > 3.5) {   // the pipes from above: breath comes out
		vec2 cell = vec2(1.7);
		vec2 id = floor(p / cell);
		vec2 q = (fract(p / cell) - 0.5) * cell;
		float a = h1(id + 6.0);
		float r = length(q);
		float big = 0.42 + 0.26 * a;
		float hole = in_it(r - big, px);
		float rim = in_it(abs(r - big) - 0.07, px);
		c *= 0.6 + 0.4 * smoothstep(0.0, 0.05 + px, 0.85 - max(abs(q.x), abs(q.y)));
		float puff = 0.5 + 0.5 * sin(TIME * 0.9 + id.x * 0.55 + id.y * 1.1);
		shine = breath.rgb * hole * (0.10 + 0.55 * puff * smoothstep(big, 0.0, r)) * brightness;
		c = mix(mix(c, vec3(0.01), hole), brass.rgb * 0.8, rim);
		metal = rim * 0.6;
		float edge = min(UV2.x, UV2.y) * 0.5 - max(abs(p.x), abs(p.y));
		float border = in_it(edge - 0.30, px);
		c = mix(c, wood.rgb, border);
		shine = mix(shine, lamp.rgb * in_it(abs(edge - 0.10) - 0.045, px) * 1.1, border);
	} else if (p.y < 2.9) {   // the keys, and nobody at them
		float k = floor(p.x / 0.62);
		float x = (fract(p.x / 0.62) - 0.5) * 0.62;
		float down = step(0.80, h1(vec2(k, floor(TIME * 1.7 + h1(vec2(k, side)) * 1.0)) + side));
		float board = max(abs(p.x) - 7.1, abs(p.y - 1.55) - 0.95);
		float in_board = in_it(board, px);
		vec3 ivory = vec3(0.42, 0.36, 0.22) * (0.7 + 0.5 * grain) * (1.0 - 0.45 * down);
		ivory *= smoothstep(0.0, 0.03 + px, 0.31 - abs(x));
		float x2 = (fract(p.x / 0.62 + 0.5) - 0.5) * 0.62;
		float oct = mod(floor(p.x / 0.62 + 0.5), 7.0);
		float has = oct == 0.0 || oct == 3.0 ? 0.0 : 1.0;
		ivory = mix(ivory, vec3(0.012), in_it(max(abs(x2) - 0.17, 1.35 - p.y), px) * has);
		c = mix(c, ivory, in_board);
		shine = lamp.rgb * (0.10 + 0.35 * down) * in_board * exp(-abs(p.y - 2.5) * 2.5) * brightness;
		float rail = abs(p.y - 2.70) - 0.12;
		c = mix(c, brass.rgb * 0.7, in_it(rail, px));
		metal = in_it(rail, px) * 0.6;
	} else {
		float k = floor(p.x / PIPE + 0.5);
		float x = p.x - k * PIPE;
		float tall = 8.2 + 4.4 * abs(sin(k * 0.45 + 0.8 + side));
		float pipe = max(abs(x) - 0.50, max(3.15 - p.y, p.y - tall));
		float foot = 4.2;   // it narrows to its foot
		pipe = p.y < foot ? max(abs(x) - mix(0.14, 0.50, smoothstep(3.0, foot, p.y)), 3.0 - p.y) : pipe;
		pipe = max(pipe, abs(p.x) - 7.5);
		float on = in_it(pipe, px);
		float open = sings(k, side);
		// behind them: the wood, and the light of whoever pulls the bellows
		float arch = sd_arch(vec2(x * 1.0, p.y - 11.6), 0.36, 1.9 + 0.4 * sin(k));
		vec3 glow = lamp.rgb * (0.35 + 0.35 * n2(vec2(TIME * 0.7, k)));
		shine = glow * in_it(arch, px) * (1.0 - on) * step(abs(p.x), 7.4) * 0.8 * brightness;
		c *= 0.45 + 0.55 * smoothstep(0.0, 0.5, pipe);
		// the pipe, round
		float bend = clamp(x / 0.50, -0.98, 0.98);
		float spec = 0.5 + 0.5 * n2(vec2(x * 8.0, p.y * 0.5) + k * 9.0);
		vec3 pc = brass.rgb * (0.45 + 0.6 * spec) * (1.0 - 0.45 * bend * bend);
		pc = mix(pc, vec3(0.04, 0.20, 0.15), smoothstep(0.55, 0.75, fbm(vec2(x * 2.0, p.y * 0.4) + k * 5.0)) * 0.7);
		pc *= 1.0 - 0.6 * in_it(abs(p.y - tall + 0.35) - 0.03, px);
		c = mix(c, pc, on);
		metal = on * 0.55;
		rough = mix(rough, 0.5, on);
		n = normalize(NORMAL + TANGENT * bend * 0.9 * on);
		// its mouth
		vec2 m = vec2(x, p.y - 5.2);
		float wide = mix(0.36, 0.26, open);
		float high = mix(0.03, 0.42, open);
		float mouth = length(m / vec2(wide, high)) - 1.0;
		mouth *= min(wide, high);
		float lip = in_it(mouth - 0.09, px) * on;
		c = mix(c, vec3(0.30, 0.075, 0.095), lip);
		metal *= 1.0 - lip;
		float gap = in_it(mouth, px) * on;
		float teeth = max(0.0, step(high - 0.12 * open, abs(m.y) + 0.02) * step(0.02, abs(fract(x / 0.11) - 0.5) * 0.11));
		c = mix(c, mix(vec3(0.01), vec3(0.42, 0.36, 0.22), teeth), gap);
		shine += breath.rgb * gap * (1.0 - teeth) * open * 0.75 * brightness;
		// and eyes shut, so moved
		vec2 q = vec2(abs(x) - 0.20, p.y - 6.15 - 0.10 * open);
		float lid = abs(length(q) - 0.11) - 0.022;
		c = mix(c, vec3(0.02), in_it(max(lid, q.y), px) * on);
		shine += lamp.rgb * in_it(abs(UV2.y - p.y - 0.10) - 0.045, px) * 0.9;
	}
	NORMAL = n;
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.15;
	EMISSION = shine;
}
