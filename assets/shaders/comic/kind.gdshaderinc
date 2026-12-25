// Whose is it: yours, an enemy's or somebody else's, something that flies, or the place's. The last pass (screen.gdshaderinc) draws the black line round each as thick as its own
// setting says (Lab > World > Comic look).
// Everything solid the comic draws says so here, in the one thing the last pass can read that has room for it: the direction its side looks. Of the three numbers of that, the biggest
// stays, and each of the other two moves to the nearest place that means its mark: the side turns by less than 3 degrees, so shadows and pools of blood lie on it as before.
// In a shader, last in fragment(), and its light() reads st_true (the light would show the little turn as steps):
//     st_true = normalize(NORMAL);
//     NORMAL = kind_said(KIND_ENEMY, st_true);
// (every name here starts with kind_, kn_ or st_true: a shader that includes this has names of its own)
const float KIND_YOU = 1.0;
const float KIND_ENEMY = 2.0;     // enemies, and everybody else
const float KIND_FLIES = 3.0;     // shots, sparks, drops, spent shells
const float KIND_PLACE = 4.0;     // (0 is the same)
const float KIND_SOMEBODY = 5.0;  // the park's people: with how much is drawn inside them (far off, only the line round them)
const float KIND_GROWS = 6.0;     // its trees and benches: the same
const float KIND_GRASS = 7.0;     // its grass: no line at all
const float KIND_SHINES = 0.9921;   // the ROUGHNESS of something that says so and shines by itself (1 = it shines and says nothing: the sky, a sign)
const float KIND_CELLS = 16.0;    // in how many places a mark can lie (from the middle to one end)...
const float KIND_MARKS = 6.0;     // ...and how many different ones there are in each: enough room between them for how exactly the engine keeps a direction
varying vec3 st_true;             // which way its side really looks

float kind_nearest(float kn_v, float kn_mark) {
	float kn_in = (kn_mark + 0.5) / KIND_MARKS;
	return (clamp(floor((kn_v + 1.0) * KIND_CELLS - kn_in + 0.5), 0.0, 2.0 * KIND_CELLS - 1.0) + kn_in) / KIND_CELLS - 1.0;
}

// NORMAL for something of this kind whose side looks along `kn_n` (one metre long).
vec3 kind_said(float kn_kind, vec3 kn_n) {
	float kn_a = kn_kind < 0.5 ? KIND_PLACE : floor(kn_kind + 0.5), kn_b = mod(kn_a + 2.0, KIND_MARKS);
	vec3 kn_big = abs(kn_n);
	if (kn_big.x >= kn_big.y && kn_big.x >= kn_big.z) { return normalize(vec3(sign(kn_n.x), kind_nearest(kn_n.y / kn_big.x, kn_a), kind_nearest(kn_n.z / kn_big.x, kn_b))); }
	if (kn_big.y >= kn_big.z) { return normalize(vec3(kind_nearest(kn_n.x / kn_big.y, kn_b), sign(kn_n.y), kind_nearest(kn_n.z / kn_big.y, kn_a))); }
	return normalize(vec3(kind_nearest(kn_n.x / kn_big.z, kn_a), kind_nearest(kn_n.y / kn_big.z, kn_b), sign(kn_n.z)));
}

// The way you look at a spot of the screen, and right and up across it.
mat3 kind_axes(vec2 kn_uv, mat4 kn_inv_projection) {
	vec4 kn_v = kn_inv_projection * vec4(kn_uv * 2.0 - 1.0, 1.0, 1.0);
	vec3 kn_to = normalize(kn_v.xyz / kn_v.w), kn_right = normalize(vec3(-kn_to.z, 0.0, kn_to.x));
	return mat3(kn_right, cross(kn_right, kn_to), kn_to);
}

// ...for the park's, which only say how much is drawn inside (0 to 1): with a normal that looks away from you. No side you can see ever does.
vec3 kind_said_only(float kn_kind, float kn_inside, vec2 kn_uv, mat4 kn_inv_projection) {
	vec2 kn_at = kn_kind > KIND_GRASS - 0.5 ? vec2(-0.10, 0.0) : vec2(0.02 + 0.08 * kn_inside, kn_kind > KIND_GROWS - 0.5 ? -0.05 : 0.05);
	return kind_axes(kn_uv, kn_inv_projection) * vec3(kn_at, sqrt(1.0 - dot(kn_at, kn_at)));
}

// What the picture of the normals says at a spot (0: nothing). `kn_n`: as it is in there (0 to 1). kn_rough: its roughness there. kn_park: it's VERTIGO, where the park is.
// `kn_inside`: how much is drawn inside it.
float kind_heard(inout vec3 kn_n, float kn_rough, mat3 kn_ax, bool kn_park, out float kn_inside) {
	kn_inside = 1.0;
	if (kn_rough > 0.996 || (kn_rough > 0.77 && kn_rough < 0.99)) { return 0.0; }
	vec3 kn_v = kn_n * 2.0 - 1.0;
	if (kn_park) {
		vec3 kn_m = kn_v * kn_ax;
		if (kn_m.z > 0.6 && dot(kn_m.xy, kn_m.xy) < 0.024) {
			kn_n = vec3(0.5, 0.5, 0.0);
			kn_inside = clamp((kn_m.x - 0.02) / 0.08, 0.0, 1.0);
			return kn_m.x < -0.03 ? KIND_GRASS : kn_m.y > 0.0 ? KIND_SOMEBODY : KIND_GROWS;
		}
	}
	vec3 kn_big = abs(kn_v);
	vec2 kn_at = kn_big.x >= kn_big.y && kn_big.x >= kn_big.z ? kn_v.yz / kn_big.x : kn_big.y >= kn_big.z ? kn_v.zx / kn_big.y : kn_v.xy / max(kn_big.z, 0.001);
	kn_at = floor(fract((kn_at + 1.0) * KIND_CELLS) * KIND_MARKS);
	return kn_at.x > 0.5 && kn_at.x < 4.5 && abs(mod(kn_at.x + 2.0, KIND_MARKS) - kn_at.y) < 0.5 ? kn_at.x : 0.0;
}
