// Written by tools/comic/writer from res://assets/shaders/flesh.gdshader: don't change it here. (made from: 53c68bd884cc30e2572396a6ef65b1ee)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
instance uniform float st_kind : instance_index(15) = 2.0;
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

// Skinned meat: muscle with its fibres, tendons where a muscle ends, bare bone, blood in the creases.
// Baked into the mesh: UV = round the muscle and along it (metres); colour = bone, light that reaches
// it, tendon, dark (inside, torn hide).
render_mode cull_disabled, blend_mix;
#include "res://assets/shaders/noise3.gdshaderinc"
#include "res://assets/shaders/noise2.gdshaderinc"

group_uniforms Colours;
uniform vec4 meat : source_color = vec4(0.40, 0.026, 0.022, 1.0);         // muscle
uniform vec4 deep_meat : source_color = vec4(0.13, 0.006, 0.008, 1.0);    // between its fibres, in the creases
uniform vec4 tendon : source_color = vec4(0.78, 0.55, 0.44, 1.0);
uniform vec4 bone : source_color = vec4(0.66, 0.53, 0.35, 1.0);
uniform vec4 blood : source_color = vec4(0.20, 0.004, 0.006, 1.0);
uniform vec4 hide : source_color = vec4(0.035, 0.018, 0.016, 1.0);        // the inside of it, torn skin
group_uniforms Wet;
uniform float wet : hint_range(0.0, 1.0) = 0.8;
uniform float fibre : hint_range(0.0, 2.0) = 1.0;       // how deep its fibres are
uniform float rim : hint_range(0.0, 2.0) = 0.35;        // light round its edge, so it stands out in the dark
uniform vec3 rim_colour : source_color = vec3(0.55, 0.06, 0.04);   // ...its colour (where it's bone: pale)
instance uniform float shift = 0.0;                      // (so no two look the same)
instance uniform float floor_y = -100000.0;              // what's lower than this in the world isn't drawn (it comes out of the floor)
instance uniform float lit = 0.0;                        // light from inside it (a heart)

varying vec3 at;
varying float world_y;

void vertex() {
	at = VERTEX + shift;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;

	{ // where on the thing (metres, its own space or the world's)
		vec3 st_big = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		st_at = VERTEX * st_big;
		st_way = NORMAL;
	}
}

void fragment() {
	vec3 st_n = NORMAL;

	if (world_y < floor_y) {
		discard;
	}
	float is_bone = smoothstep(0.35, 0.65, COLOR.r);
	float open = COLOR.g;
	float dark = smoothstep(0.2, 0.8, COLOR.a);
	vec2 uv = UV + vec2(shift * 0.37, shift);

	// fibres: thick bundles and the threads in them, running along the muscle
	float wave = noise(vec2(uv.x * 9.0, uv.y * 4.0)) * 0.9;
	float fine_fade = 1.0 - smoothstep(0.25, 0.7, fwidth(uv.x) * 170.0);
	float big_fade = 1.0 - smoothstep(0.25, 0.8, fwidth(uv.x) * 55.0);
	float bundles = noise(vec2(uv.x * 55.0 + wave * 2.0, uv.y * 3.0));
	float threads = noise(vec2(uv.x * 170.0 + wave * 5.0, uv.y * 7.0));
	float f = mix(0.5, bundles, big_fade) * 0.62 + mix(0.5, threads, fine_fade) * 0.38;

	float spots = noise3(at * 6.0) * 0.65 + noise3(at * 14.0 + 7.3) * 0.35;
	float small_spots = noise3(at * 29.0 + 3.1) * 0.6 + noise3(at * 63.0) * 0.4;

	vec3 muscle = mix(deep_meat.rgb, meat.rgb, smoothstep(0.18, 0.72, f) * (0.35 + 1.0 * spots));
	float t = smoothstep(0.35, 1.0, COLOR.b + (f - 0.5) * 0.7);
	float film = smoothstep(0.56, 0.78, spots + (f - 0.5) * 0.22) * (0.5 + 0.5 * small_spots) * 0.30;   // (pale skin still stuck to it)
	muscle = mix(muscle, tendon.rgb * (0.65 + 0.35 * f), max(t * 0.72, film));

	float crack = smoothstep(0.055, 0.0, abs(noise3(at * vec3(26.0, 26.0, 11.0)) - 0.5)) * smoothstep(0.45, 0.6, noise3(at * 9.0 + 4.0));
	vec3 bony = bone.rgb * (0.50 + 0.35 * noise3(at * vec3(60.0, 22.0, 60.0)) + 0.35 * spots) * (1.0 - 0.75 * crack);
	float stain = clamp(smoothstep(0.97, 0.45, open) + smoothstep(0.46, 0.70, spots) * 0.8 + smoothstep(0.55, 0.75, small_spots) * 0.35, 0.0, 1.0);
	bony = mix(bony, blood.rgb * 1.25, stain * 0.82);

	vec3 c = mix(muscle, bony, is_bone);
	c = mix(c, mix(hide.rgb, blood.rgb * 0.6, smoothstep(0.45, 0.8, small_spots)), dark * (1.0 - is_bone) * 0.88);
	c = mix(deep_meat.rgb * 0.35, c, smoothstep(0.0, 0.75, open));

	float height = (f * 0.010 * (1.0 - is_bone) * (1.0 - dark * 0.5) + small_spots * 0.0035) * fibre;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	vec3 n = normalize(abs(det) * NORMAL - g);
	NORMAL = mix(NORMAL, n, step(1e-12, abs(det)));
	if (!FRONT_FACING) {
		c = blood.rgb * 0.5;
	}

	ALBEDO = c;
	AO = clamp(open * 1.1, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.55;
	float pools = smoothstep(0.42, 0.7, spots);
	ROUGHNESS = mix(mix(0.62, 0.24, wet), mix(0.78, 0.45, wet), is_bone * 0.8 + dark * 0.1) - 0.12 * wet * pools;
	SPECULAR = mix(0.55, 0.4, is_bone);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5);
	EMISSION = mix(rim_colour, vec3(0.45, 0.30, 0.2), is_bone) * edge * rim * smoothstep(0.2, 0.8, open);
	EMISSION += mix(meat.rgb, vec3(1.0, 0.25, 0.08), f * f) * lit * (0.25 + f);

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
