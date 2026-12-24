shader_type spatial;
// Iron, brass, leather, bone that was used for years: what weapons and the things in dark places are made of.
// It stays on the thing as it moves (its own space, not the world's). Vertex colour: red = how worn (its edges), green = light that reaches it.
#include "res://assets/shaders/triplanar.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform vec4 colour : source_color = vec4(0.085, 0.085, 0.095, 1.0);
uniform vec4 colour_b : source_color = vec4(0.05, 0.045, 0.045, 1.0);   // the other one, in blotches (rust, old oil)
uniform vec4 worn : source_color = vec4(0.55, 0.53, 0.50, 1.0);         // where it's rubbed bare
uniform float worn_amount : hint_range(0.0, 1.0) = 0.75;
uniform float metal : hint_range(0.0, 1.0) = 0.9;
uniform float rough : hint_range(0.0, 1.0) = 0.5;
uniform float bump : hint_range(0.0, 2.0) = 0.5;
uniform float size : hint_range(0.02, 4.0) = 0.35;                      // metres one picture covers
uniform vec4 grime : source_color = vec4(0.09, 0.006, 0.006, 1.0);      // what's dried on it
uniform float grime_amount : hint_range(0.0, 1.0) = 0.25;
uniform vec4 inner : source_color = vec4(1.0, 0.10, 0.03, 1.0);         // light from something burning inside it (blue = where it falls)
uniform float red_hot : hint_range(0.0, 12.0) = 0.0;                     // above 0: inner_light (0 to 1) heats the metal itself, dark red, orange, nearly yellow where blue is most; this bright
instance uniform float inner_light = 0.0;
instance uniform vec4 inner_now = vec4(0.0);   // (one mesh's own colour for it now; alpha 0 = Inner)

varying vec3 at;
varying vec3 way;

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	way = NORMAL;
}

// How bare it is there. a, b: the picture, big and small.
float bare_at(vec4 a, vec4 b, float edge) {
	float bare = smoothstep(0.45, 0.75, edge * 0.75 + (a.g - 0.5) * 0.9 + (b.g - 0.5) * 0.4) * worn_amount;
	return max(bare, smoothstep(0.80, 0.90, b.g) * worn_amount * 0.5);   // (scratches on the flat)
}

void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 p = at / size;
	vec4 a;
	vec4 b;
	vec4 bumps;
	float bare;
	float bare_light;   // (the light on it, in every dot of the screen)
	float shade = 1.0;
	if (pixel_look) {   // (no bump finer than a pixel; the colours in pixels)
		float blur = max(log2(float(textureSize(stone_normal, 0).x) / size / 90.0) + 1.0, 0.0);
		bare_light = bare_at(tri_blurred(stone, p, w, blur), tri_blurred(stone, p * 3.1 + 0.4, w, blur), COLOR.r);
		bumps = tri_blurred(stone_normal, p, w, blur);
		float many = pixels_here(dFdx(at), dFdy(at), 90.0);
		blur = 1.5 + log2(90.0 / many);
		vec3 in_pixels = pixel_middle(at, many) / size;
		a = tri_blurred(stone, in_pixels, w, blur);
		b = tri_blurred(stone, in_pixels * 3.1 + 0.4, w, blur);
		bare = bare_at(a, b, COLOR.r);
		shade = pixel_shade(at, many, 0.4);
	} else {
		a = tri(stone, p, w);
		b = tri(stone, p * 3.1 + 0.4, w);
		bumps = tri(stone_normal, p, w);
		bare = bare_at(a, b, COLOR.r);
		bare_light = bare;
	}
	float dried = smoothstep(0.60, 0.72, a.r * 0.7 + b.r * 0.3 + (grime_amount - 0.5) * 0.5) * step(0.01, grime_amount);
	vec3 c = mix(colour.rgb, colour_b.rgb, smoothstep(0.38, 0.62, a.r)) * (0.75 + 0.5 * b.g);
	c = mix(c, worn.rgb, bare);
	c = mix(c, grime.rgb, dried * (1.0 - bare * 0.6));
	if (pixel_look) {
		c = fewer_shades(c, 14.0) * shade;
	}
	vec3 n = (bumps.xyz * 2.0 - 1.0) * bump * (1.0 - bare_light * 0.6);
	vec3 bent = normalize(way) + w.x * vec3(0.0, n.y, n.x) + w.y * vec3(n.x, 0.0, n.y) + w.z * vec3(n.x, n.y, 0.0);
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = c * mix(0.03, 1.0, pow(max(COLOR.g, 0.0), 0.6));   // (smoothed edges read a little past the triangle: below 0 it would be no number at all, and the glow spreads that)
	EMISSION = mix(inner.rgb, inner_now.rgb, inner_now.a) * (c * 5.0 + 0.04) * COLOR.b * inner_light;
	if (red_hot > 0.0) {
		float t = inner_light * (0.22 + 0.95 * COLOR.b) + (b.g - 0.5) * 0.10 * inner_light;
		EMISSION = red_hot * vec3(pow(smoothstep(0.28, 0.95, t), 1.6), 0.42 * pow(smoothstep(0.50, 1.10, t), 1.7), 0.12 * pow(smoothstep(0.80, 1.15, t), 2.0));
	}
	AO = mix(0.35, 1.0, COLOR.g);
	METALLIC = metal * (1.0 - dried * 0.8);
	ROUGHNESS = clamp(mix(rough + (b.g - 0.5) * 0.35, 0.30, bare) - dried * 0.1, 0.05, 1.0);
	SPECULAR = 0.5 * smoothstep(0.0, 0.5, COLOR.g);
}
