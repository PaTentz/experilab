shader_type spatial;
// Skinned meat: muscle with its fibres, tendons where a muscle ends, bare bone, blood in the creases.
// Baked into the mesh: UV = round the muscle and along it (metres); colour = bone, light that reaches
// it, tendon, dark (inside, torn hide).
render_mode cull_disabled, specular_schlick_ggx;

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

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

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
	at = VERTEX + shift;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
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
}
