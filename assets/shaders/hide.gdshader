shader_type spatial;
// An empty skin (tools/bodies/hide.js): it waves as it flies, folds shut round what it catches, lies
// crumpled on the floor. Baked in: UV = where on the skin (metres, x across, y from head to tail);
// colour r = how far inside its torn edge (0.5 = the edge), g and b = blotches.
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 skin : source_color = vec4(0.46, 0.33, 0.25, 1.0);
uniform vec4 old_skin : source_color = vec4(0.17, 0.10, 0.075, 1.0);   // its blotches, its edges
uniform vec4 raw : source_color = vec4(0.36, 0.028, 0.025, 1.0);       // the inside of it
uniform vec4 blood : source_color = vec4(0.12, 0.004, 0.006, 1.0);
uniform float rim : hint_range(0.0, 2.0) = 0.4;
uniform bool whole = false;                  // claws and teeth: no torn edge, bone
instance uniform float shift = 0.0;
instance uniform float wave = 1.0;           // how much it waves
instance uniform float wrap = 0.0;           // 0 = spread, 1 = folded shut toward its inside
instance uniform float flop = 0.0;           // 1 = lying crumpled

varying vec3 at;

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

vec3 bend(vec3 p, float t) {
	float side = abs(p.x);
	float out_ = smoothstep(0.1, 1.5, side);
	float tail = smoothstep(-0.9, 1.6, p.z);
	float fly = wave * (1.0 - wrap * 0.8) * (1.0 - flop);
	fly *= mix(0.3, 1.0, smoothstep(-1.1, -0.4, p.z));   // (its face keeps still)
	p.y += fly * (sin(p.z * 2.6 - t * 7.0) * mix(0.05, 0.24, tail) + sin(t * 6.0 - side * 2.2) * 0.34 * out_ + sin(p.z * 8.0 - t * 13.0 + side * 5.0) * 0.035);
	p.y += flop * ((noise(p.xz * 2.3 + shift) - 0.35) * 0.34 + (noise(p.xz * 6.0 + shift) - 0.5) * 0.10 + sin(t * 17.0 + side * 6.0) * 0.015);
	p.xz *= 1.0 - flop * 0.16;
	float k = wrap * 1.5 + 0.0001;
	float a = p.x * k;
	p = vec3(sin(a) / k + sin(a) * p.y, (cos(a) - 1.0) / k + cos(a) * p.y, p.z);
	float kz = wrap * 0.55 + 0.0001;
	float b = p.z * kz;
	return vec3(p.x, (cos(b) - 1.0) / kz + cos(b) * p.y, sin(b) / kz + sin(b) * p.y);
}

void vertex() {
	float t = TIME + shift;
	at = VERTEX + shift;
	vec3 n = NORMAL;
	vec3 x = normalize(cross(vec3(0.0, 0.0, 1.0), n) + vec3(1e-5));
	vec3 z = cross(n, x);
	vec3 p = bend(VERTEX, t);
	vec3 dx = bend(VERTEX + x * 0.03, t) - p;
	vec3 dz = bend(VERTEX + z * 0.03, t) - p;
	vec3 m = normalize(cross(dz, dx));
	NORMAL = dot(m, n) < -0.9 && wrap < 0.1 ? -m : m;
	VERTEX = p;
}

void fragment() {
	float big = noise(UV * 7.0 + shift);
	float small = noise(UV * 31.0 + shift);
	float fine = noise(UV * 120.0);
	if (!whole && COLOR.r < 0.5 + (small - 0.5) * 0.30) {
		discard;
	}
	float edge = whole ? 0.0 : smoothstep(0.95, 0.5, COLOR.r);
	bool in_side = !FRONT_FACING;
	vec3 c;
	float height;
	if (whole) {
		c = mix(vec3(0.62, 0.52, 0.36), blood.rgb, smoothstep(0.5, 0.8, small) * 0.7);
		height = small * 0.002;
	} else if (in_side) {   // raw, with veins
		float vein = smoothstep(0.07, 0.0, abs(noise(UV * 5.0 + noise(UV * 11.0) * 0.8 + 3.0) - 0.5));
		float vein2 = smoothstep(0.05, 0.0, abs(noise(UV * 13.0 + 7.0) - 0.5));
		c = mix(raw.rgb * 0.45, raw.rgb * 1.15, big * 0.6 + small * 0.4);
		c = mix(c, vec3(0.55, 0.34, 0.27), smoothstep(0.45, 0.95, noise(UV * 9.0 + 20.0)) * 0.30);
		c = mix(c, blood.rgb, max(vein, vein2 * 0.6) * 0.85);
		height = big * 0.006 + small * 0.004 + vein * 0.004;
	} else {   // outside: old skin, bristles
		float hair = noise(vec2(UV.x * 150.0 + small * 4.0, UV.y * 22.0));
		c = mix(skin.rgb, old_skin.rgb, clamp(smoothstep(0.35, 0.75, big * 0.6 + COLOR.g * 0.4) + edge, 0.0, 1.0));
		c *= 0.65 + 0.5 * hair;
		c = mix(c, blood.rgb * 1.6, smoothstep(0.66, 0.95, noise(UV * 4.0 + 12.0)) * 0.6);
		height = hair * 0.005 + small * 0.004;
	}
	c = mix(c, blood.rgb, edge * 0.75);
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 g = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	vec3 n = normalize(abs(det) * NORMAL - g);
	NORMAL = mix(NORMAL, n, step(1e-12, abs(det)));
	ALBEDO = c;
	ROUGHNESS = in_side ? 0.28 : 0.72;
	SPECULAR = 0.5;
	BACKLIGHT = raw.rgb * 0.35;   // (light comes through it, red)
	float e = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = vec3(0.5, 0.08, 0.05) * e * rim * 0.5;
}
