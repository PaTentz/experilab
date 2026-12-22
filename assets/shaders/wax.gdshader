shader_type spatial;
// Old candle wax grown over somebody and over what they wore (the VOW: the groom, the bride). Baked into the mesh as in
// flesh.gdshader: UV = round a shape and along it (metres); colour = bone, light that reaches it, linen (0.45), cloth.
render_mode cull_disabled, specular_schlick_ggx;

group_uniforms Wax;
uniform vec4 wax : source_color = vec4(0.62, 0.55, 0.42, 1.0);
uniform vec4 wax_deep : source_color = vec4(0.30, 0.19, 0.11, 1.0);   // where it's thick, in its creases
uniform vec4 soot : source_color = vec4(0.05, 0.04, 0.035, 1.0);
uniform float gloss : hint_range(0.0, 1.0) = 0.6;
uniform float through : hint_range(0.0, 1.0) = 0.35;                  // light coming through it
group_uniforms Clothes;
uniform vec4 cloth : source_color = vec4(0.030, 0.028, 0.034, 1.0);
uniform vec4 cloth_b : source_color = vec4(0.070, 0.066, 0.064, 1.0); // dust and mould on it
uniform vec4 linen : source_color = vec4(0.40, 0.36, 0.28, 1.0);
uniform vec4 stain : source_color = vec4(0.13, 0.055, 0.030, 1.0);
uniform vec4 bone : source_color = vec4(0.70, 0.62, 0.47, 1.0);
group_uniforms Edge;
uniform float rim : hint_range(0.0, 2.0) = 0.3;                       // light round its edge, so it stands out in the dark
uniform vec3 rim_colour : source_color = vec3(0.75, 0.66, 0.55);
group_uniforms Head;
uniform float watches : hint_range(0.0, 1.0) = 0.0;                   // what's over its neck turns to whoever looks at it (the guests)
uniform float neck = 0.93;                                            // how high its neck is, its own space
instance uniform float shift = 0.0;
instance uniform float lit = 0.0;                                     // light from inside it (the open one: AttackColors does its own)

varying vec3 at;

float hash3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float noise3(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	at = VERTEX;
	if (watches > 0.0) {
		vec3 to = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(0.0, neck, 0.0, 1.0)).xyz);
		float k = watches * smoothstep(neck - 0.05, neck + 0.16, VERTEX.y);
		float y = clamp(atan(-to.x, -to.z), -1.25, 1.25) * k, p = clamp(atan(to.y, length(to.xz)), -0.75, 0.5) * k;
		mat3 turn = mat3(vec3(cos(y), 0.0, -sin(y)), vec3(0.0, 1.0, 0.0), vec3(sin(y), 0.0, cos(y))) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(p), sin(p)), vec3(0.0, -sin(p), cos(p)));
		VERTEX = turn * (VERTEX - vec3(0.0, neck, 0.0)) + vec3(0.0, neck, 0.0);
		NORMAL = turn * NORMAL;
	}
}

void fragment() {
	float is_bone = smoothstep(0.35, 0.65, COLOR.r);
	float open = COLOR.g;
	float is_linen = smoothstep(0.25, 0.40, COLOR.b) * (1.0 - is_bone);
	float is_cloth = smoothstep(0.35, 0.65, COLOR.a) * (1.0 - is_bone);
	float big = noise3(at * 5.0 + 3.0), mid = noise3(at * 17.0 + 11.0), fine = noise3(at * 70.0);
	float runs = noise3(at * vec3(34.0, 3.2, 34.0));                  // (it ran down before it set)
	float runs_fine = noise3(at * vec3(80.0, 9.0, 80.0) + 5.0);

	vec3 c = mix(wax_deep.rgb, wax.rgb, clamp(smoothstep(0.1, 0.9, open) * (0.55 + 0.55 * big) + (runs - 0.5) * 0.35, 0.0, 1.0));
	c = mix(c, soot.rgb, smoothstep(0.60, 0.86, big * 0.55 + mid * 0.45) * 0.45);
	float h_wax = runs * 0.010 + runs_fine * 0.003 + mid * 0.003;

	float weave = 0.5 + 0.25 * sin(UV.x * 900.0) + 0.25 * sin(UV.y * 900.0);
	weave = mix(weave, 0.5, smoothstep(0.3, 0.9, fwidth(UV.x) * 900.0));
	vec3 wool = mix(cloth.rgb, cloth_b.rgb, smoothstep(0.45, 0.8, big * 0.5 + fine * 0.5)) * (0.8 + 0.4 * weave);
	float dropped = smoothstep(0.80, 0.84, runs * 0.7 + big * 0.3);   // (wax that dripped on it)
	wool = mix(wool, wax.rgb * 0.75, dropped);
	float h_wool = weave * 0.0006 + mid * 0.004 + dropped * 0.004;

	vec3 shirt = mix(linen.rgb, stain.rgb, smoothstep(0.42, 0.78, big * 0.6 + mid * 0.4)) * (0.75 + 0.35 * weave);
	vec3 bony = mix(bone.rgb, stain.rgb, smoothstep(0.45, 0.85, noise3(at * vec3(9.0, 9.0, 4.0)) * 0.7 + mid * 0.3) * 0.75);
	bony *= 0.7 + 0.4 * noise3(at * vec3(60.0, 60.0, 9.0));

	c = mix(c, shirt, is_linen);
	c = mix(c, wool, is_cloth);
	c = mix(c, bony, is_bone);
	c *= mix(0.12, 1.0, smoothstep(0.0, 0.7, open));

	float height = mix(mix(mix(h_wax, mid * 0.003 + weave * 0.0005, is_linen), h_wool, is_cloth), fine * 0.002 + mid * 0.002, is_bone);
	vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX), r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2), n = normalize(abs(det) * NORMAL - g);
	NORMAL = mix(NORMAL, n, step(1e-12, abs(det)));
	float skin = (1.0 - is_linen) * (1.0 - is_cloth * (1.0 - dropped)) * (1.0 - is_bone);
	ALBEDO = c;
	AO = clamp(open * 1.1, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.5;
	ROUGHNESS = mix(0.92, mix(0.62, 0.26, gloss) + 0.18 * mid, skin);
	ROUGHNESS = mix(ROUGHNESS, 0.55, is_bone);
	SPECULAR = mix(0.2, 0.5, max(skin, is_bone));
	BACKLIGHT = wax.rgb * vec3(1.0, 0.72, 0.45) * through * skin;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_colour * edge * rim * mix(0.35, 1.0, skin) * smoothstep(0.2, 0.8, open);
	EMISSION += wax.rgb * lit * skin * (0.4 + 0.6 * big);
}
