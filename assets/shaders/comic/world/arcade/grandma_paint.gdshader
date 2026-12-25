// Written by tools/comic/writer from res://assets/shaders/arcade/grandma_paint.gdshader: don't change it here. (made from: bfb90c499d94f071e78464bbbcf31f49)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
const float st_kind = KIND_PLACE;
varying vec3 st_at;
varying vec3 st_way;
varying vec3 st_look;

varying float st_shine;
float st_h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float st_noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(st_h(i), st_h(i + vec2(1.0, 0.0)), f.x), mix(st_h(i + vec2(0.0, 1.0)), st_h(i + vec2(1.0, 1.0)), f.x), f.y); }
float st_vein(vec2 p) { vec2 q = p + (vec2(st_noise(p * 2.1), st_noise(p * 2.1 + 17.3)) - 0.5) * 0.9 + (vec2(st_noise(p * 7.0), st_noise(p * 7.0 + 5.1)) - 0.5) * 0.16; return st_noise(q) - 0.5; }
// a crack in stone: where a slow noise crosses its middle; `often` a metre; it swells and dies out
float st_crack(vec2 at, float often, float seed) {
	vec2 p = at * often + seed;
	float px = max(length(fwidth(at)), 0.0005), v = st_vein(p), h = 0.03;
	float slope = length(vec2(st_vein(p + vec2(h, 0.0)) - v, st_vein(p + vec2(0.0, h)) - v)) / h * often;
	float away = abs(v) / max(slope, 0.45 * often);
	float wide = (smoothstep(0.46, 0.86, st_noise(p * 0.9 + 40.0)) * (0.30 + 0.9 * st_noise(p * 5.0 + 9.0))) * 0.024 / sqrt(often / 0.42);
	return (1.0 - smoothstep(wide - px * 0.6, wide + px * 0.6, away)) * clamp(wide / px * 1.4, 0.0, 1.0);
}

// The slot machine's Grandma: carved wood under old paint (the paint's color comes with the shape). The paint has
// fine cracks, is darker in what's carved, and has come off here and there down to the wood.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 wood : source_color = vec4(0.30, 0.17, 0.09, 1.0);
uniform float chips : hint_range(0.0, 1.0) = 0.35;      // how much paint has come off
uniform float cracks : hint_range(0.0, 1.0) = 0.75;     // how dark the fine cracks are
uniform float own_light : hint_range(0.0, 1.0) = 0.08;

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

float three(vec3 p, vec3 w, float s) {
	return fbm(p.zy * s) * w.x + fbm(p.xz * s + 7.0) * w.y + fbm(p.xy * s + 13.0) * w.z;
}

float web(vec2 p) {   // thin lines where two noises meet their middle
	vec2 q = p + vec2(n2(p * 0.7), n2(p * 0.7 + 9.0)) * 0.6;
	float a = abs(n2(q) - 0.5);
	float b = abs(n2(q * 1.7 + 31.0) - 0.5);
	return min(a, b * 1.3);
}

void fragment() {
	vec3 st_n = NORMAL;

	vec3 w = pow(abs(way), vec3(4.0));
	w /= w.x + w.y + w.z;
	float f = three(at, w, 9.0);
	float fine = three(at, w, 42.0);
	float line = web(at.zy * 26.0) * w.x + web(at.xz * 26.0) * w.y + web(at.xy * 26.0) * w.z;
	vec3 c = COLOR.rgb * (0.74 + 0.42 * f + 0.12 * fine);
	float dirt = min(COLOR.a / 0.9, 1.0);   // (how deep in a cut; over 0.9: inside her mouth)
	c *= mix(vec3(1.0), vec3(0.42, 0.26, 0.17), dirt);
	float throat = step(0.95, COLOR.a);
	float seam = 1.0 - smoothstep(0.006, 0.045, line);
	c *= 1.0 - seam * cracks * smoothstep(0.35, 0.62, f);
	float grain = 0.6 + 0.4 * sin((at.x + 0.22 * n2(at.yz * vec2(3.0, 9.0))) * 190.0);
	// (little chips in patches, never whole areas)
	float patchy = smoothstep(0.52, 0.80, three(at + 3.7, w, 5.0));
	float off = smoothstep(0.0, 0.03, three(at, w, 30.0) * 0.8 + fine * 0.2 - 0.93 + chips * (0.35 + 0.95 * patchy) + dirt * 0.04) * (1.0 - throat);
	c = mix(c, wood.rgb * (0.55 + 0.6 * grain * fine + 0.25 * fine), off);
	c = mix(c, vec3(0.030, 0.004, 0.006), throat);
	ALBEDO = c;
	ROUGHNESS = mix(0.42 + 0.25 * fine, 0.85, off);
	SPECULAR = mix(0.4, 0.15, off);
	EMISSION = c * own_light;

	{
		vec3 c = ALBEDO;
		float st_l = max(dot(c, vec3(0.3, 0.6, 0.1)), 0.0001);
		vec3 st_hue = max(mix(vec3(1.0), c / st_l, false ? 0.15 + 1.4 * smoothstep(0.03, 0.12, st_l) : 1.5), 0.0);
		if (!false) { st_hue *= mix(vec3(1.12, 1.0, 0.76), vec3(1.0), smoothstep(0.2, 0.6, length(c / st_l - 1.0))); }   // (what lives is warm)
		else { st_hue *= mix(vec3(0.86, 0.97, 1.05), vec3(1.0), smoothstep(0.35, 0.9, length(c / st_l - 1.0))); }
		float st_v = floor(pow(st_l, 0.5) * 5.0 + 0.5) / 5.0;
		if (!false) { st_v = mix(st_v, pow(st_l, 0.5), 0.65) * 1.12; }
		else { st_v = mix(st_v, pow(st_l, 0.5), 0.35) * 1.15 + 0.10; }
		float st_cut = smoothstep(false ? 0.86 : 0.66, false ? 0.92 : 0.74, dot(normalize(NORMAL), st_n));   // (its dents and scratches: drawn in black)
		if (false) {   // (the big rough stone of the rooms: its thousand little dents are noise. A few long cracks instead, thick and thin, as a pen does them)
			st_cut = smoothstep(0.50, 0.60, dot(normalize(NORMAL), st_n));
			vec3 st_w = abs(st_way);
			vec2 st_p = st_w.y > 0.62 ? st_at.xz : st_w.x > st_w.z ? st_at.zy : st_at.xy;
			st_cut *= 1.0 - st_crack(st_p, 0.42, 3.0) * 1.0;
			st_cut *= 1.0 - st_crack(st_p + 31.7, 1.10, 11.0) * 0.9;
		}
		float st_raw = false ? 0.0 : smoothstep(0.35, 0.75, (c.r - max(c.g, c.b)) / max(c.r, 0.001));   // (raw meat, blood: dark, never the red that says dodge)
		st_v *= mix(1.0, 0.62, st_raw);
		st_hue = mix(st_hue, vec3(1.0), st_raw * 0.30);
		st_v = max(st_v * mix(0.25, 1.0, st_cut), 0.07);
		st_shine = clamp(METALLIC, 0.0, 1.0) * (1.0 - smoothstep(0.25, 0.7, length(fwidth(st_n))));   // (not on what is only a few dots big, a chain's links: there it is a row of white specks)
		ALBEDO = st_hue * st_v * st_v;
		ROUGHNESS = clamp(st_v, 0.05, 1.0) * 0.48;      // (how light its own colour is: the screen's pass takes it out again; over a half = drawn by hand)
		NORMAL = normalize(mix(st_n, NORMAL, false ? 0.10 : 0.45));
		st_true = NORMAL;
		NORMAL = kind_said(st_kind, st_true);
		METALLIC = 0.0;
		SPECULAR = 0.0;
	}
}


void light() {
	float st_s = pow(max(dot(st_true, normalize(LIGHT + VIEW)), 0.0), 30.0) * st_shine;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (max(dot(st_true, LIGHT), 0.0) + st_s * 2.0) / PI;
}
