shader_type spatial;
// Black oil over something living: wet, running down it all the time, with the colours oil has on water where you see
// it from the side. Baked into the mesh: colour g = light that reaches it.
render_mode cull_back, specular_schlick_ggx;

uniform vec4 black : source_color = vec4(0.004, 0.004, 0.006, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.93;       // how wet
uniform float film : hint_range(0.0, 3.0) = 1.0;         // how strong the colours on it are
uniform float film_size : hint_range(0.1, 6.0) = 1.6;    // how fast they change along it
uniform float runs : hint_range(0.0, 2.0) = 0.35;        // how fast it runs down
uniform float rim : hint_range(0.0, 2.0) = 0.5;          // light round its edge, so it stands out in the dark
instance uniform float shift = 0.0;

varying vec3 at;

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX + shift * 7.3;
}

void fragment() {
	float ao = COLOR.g;
	vec3 p = at * 5.0 + vec3(0.0, TIME * runs, 0.0);
	float e = 0.06;
	float n = noise3(p);
	vec3 slope = vec3(noise3(p + vec3(e, 0, 0)) - n, noise3(p + vec3(0, e, 0)) - n, noise3(p + vec3(0, 0, e)) - n) / e;
	vec3 bent = normalize(NORMAL - (VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * slope, 0.0)).xyz * 0.10);
	NORMAL = bent;
	float side = 1.0 - clamp(dot(bent, VIEW), 0.0, 1.0);
	float thick = side * 1.5 + noise3(at * film_size + vec3(0.0, TIME * runs * 0.25, 0.0)) * 1.8;
	vec3 colours = 0.5 + 0.5 * cos(6.2832 * (thick + vec3(0.00, 0.30, 0.62)));
	float f = pow(side, 2.5);
	ALBEDO = black.rgb;
	ROUGHNESS = 1.0 - gloss;
	SPECULAR = 1.0;
	METALLIC = 0.0;
	AO = ao;
	AO_LIGHT_AFFECT = 0.6;
	EMISSION = (mix(vec3(0.30, 0.32, 0.40), colours, 0.75) * f * rim * 0.16 * film + vec3(0.02, 0.022, 0.03) * rim * side) * ao;
}
