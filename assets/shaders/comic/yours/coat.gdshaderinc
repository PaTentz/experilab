// The paint of all of you (your body and your coat), as you are seen from behind and as friends see you.
uniform vec3 low[15] : source_color;
uniform vec3 base[15] : source_color;
uniform vec3 high[15] : source_color;
uniform sampler2D folds : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 folds_size = vec2(1.0);   // how much of the sheet of folds this cloth takes
varying float st_strokes;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec3 painted(int i, float tone) {
	float k = clamp(fwidth(tone), 0.004, 0.2);
	return mix(mix(low[i], base[i], smoothstep(0.36 - k, 0.36 + k, tone)), high[i], smoothstep(0.66 - k, 0.66 + k, tone));
}
float inked(float d) { float k = clamp(fwidth(d) * 0.7, 0.01, 0.45); return smoothstep(0.5 - k, 0.5 + k, d); }
// How far this spot is into the torn end (over a half: gone). As player_coat.gdshader has it.
float torn(vec2 uv, float r) {
	if (r < 0.01) { return 0.0; }
	float strips = abs(n2(vec2(uv.x * 13.0, uv.y * 1.6)) * 2.0 - 1.0) * 0.55 + n2(vec2(uv.x * 34.0, uv.y * 3.5 + 9.0)) * 0.30 + 0.075;
	return r * 1.22 - strips * smoothstep(0.0, 0.55, r) * 0.95;
}
vec3 cloth(vec2 uv, vec4 c, bool in_side, out float left, out float strokes) {
	vec4 f = texture(folds, uv * folds_size);
	strokes = f.g;
	left = 1.0 - max(inked(f.r), inked(0.5 + (0.60 - c.g + (f.g - 0.5) * 0.16) * 2.2));   // (black where its real folds are deep, too)
	return painted(in_side ? 14 : 9, f.b);
}
void put(inout vec3 albedo, inout float roughness, vec3 c, float left, float side) {   // (side: how much it faces you. Where it turns away it is ink, in one unbroken line all round him)
	left *= smoothstep(0.16, 0.28, side);
	albedo = c * max(left * left, 0.0001);
	roughness = 0.54 + 0.22 * sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)) * left;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI * mix(0.62, 1.38, st_strokes);
}
