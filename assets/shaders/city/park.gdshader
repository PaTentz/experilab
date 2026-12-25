shader_type spatial;
render_mode cull_disabled;
// What the park's things, its people and the Consultant are made of (ParkLook, WildMan, ConsultantBody; assets/models/park/). COLOR: its paint (as you see it), how much light reaches it. UV2.x: 0 skin, 1 cloth, 2 leather, 3 hair, 4 wet or hard, 5 wood, 6 bark, 7 leaf, 8 iron or gold, 9 a shiny suit with a stripe, 10 stone. UV2.y: how deep in a fold.
#include "res://assets/shaders/city/park_wind.gdshaderinc"
varying vec3 at;
varying flat float kind;
varying float seam;
uniform float size = 1.0;   // (how many metres its strokes span: only the drawn look reads it)
uniform float grows = 0.0;   // (it grows: the wind moves it, this much)
instance uniform float shade = 1.0;   // (this one a little lighter or darker)
uniform vec3 hair = vec3(-1.0);   // (its hair's own colour: from afar each lock is no dot of its own)
uniform vec4 dye = vec4(1.0, 1.0, 1.0, 0.0);   // (the same head on somebody else: his hair's colour; w: 1 / how light it was carved, 0: as carved)
uniform vec3 tan_of = vec3(1.0);   // (and his skin's)
varying float fold;
float h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }
void vertex() {
	at = VERTEX; kind = UV2.x; seam = UV2.y; fold = UV2.y;
	if (kind > 3.1 && kind < 3.4 && length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) * tan(0.5 * 1.3) > 1.0) { VERTEX = vec3(0.0); }   // (single hairs, thinner than a pixel from there)
	if (grows > 0.0) {   // (a tree, a hedge: the wind moves its boughs, and every leaf about its own stalk. Farther off it has fewer leaves, each bigger)
		vec3 foot_at = MODEL_MATRIX[3].xyz, w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float up = (w.y - foot_at.y) / 5.0, b = blow(foot_at.xz + (w.xz - foot_at.xz) * 0.7), hard = min(b, 1.3);
		vec3 off = vec3(park_wind.x, 0.0, park_wind.z) * up * up * grows * (0.10 * hard + 0.36 * hard * hard + (0.05 + 0.13 * hard) * hard * sin(TIME * (1.5 + 0.5 * fract(foot_at.x * 0.37)) + foot_at.x));
		off += vec3(sin(TIME * 2.3 + w.x * 1.1 + w.y * 0.9), 0.6 * sin(TIME * 2.9 + w.z * 1.3), cos(TIME * 2.1 + w.z * 1.2 - w.y * 0.7)) * (0.04 + 0.05 * hard) * hard * smoothstep(0.35, 0.9, up) * grows;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
		if (kind > 6.5 && kind < 7.5 && CUSTOM0.w > 0.0) {
			vec3 stalk = CUSTOM0.xyz + inverse(mat3(MODEL_MATRIX)) * off;
			float d = distance(foot_at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz), thin = smoothstep(13.0, 23.0, d), more = smoothstep(30.0, 42.0, d), id = CUSTOM0.w;
			vec3 leaf = (VERTEX - stalk) * (id > 0.36 ? 1.0 - thin : id > 0.12 ? (1.0 + 0.60 * thin) * (1.0 - more) : 1.0 + 0.60 * thin + 1.0 * more);
			float shakes = (0.10 + 0.75 * hard) * sin(TIME * (5.0 + 3.0 * fract(id * 17.0)) + id * 80.0) + 0.7 * hard * sin(TIME * 1.9 + id * 30.0 + w.x);
			VERTEX = stalk + leaf + NORMAL * length(leaf) * 0.55 * shakes + inverse(mat3(MODEL_MATRIX)) * vec3(park_wind.x, 0.12, park_wind.z) * length(leaf) * 0.75 * smoothstep(0.25, 1.1, hard);   // (hard: they stream with it)
		}
	}
}
void fragment() {
	vec3 v = COLOR.rgb;
	vec3 c = mix(pow((v + 0.055) / 1.055, vec3(2.4)), v / 12.92, lessThan(v, vec3(0.04045)));
	int k = int(kind + 0.5);
	float foot = length(fwidth(at)), fine = 1.0;
	if (k == 9) { float w = max(fwidth(UV.x), 0.0001), s = 1.0 - smoothstep(0.0012, 0.0012 + w, abs(fract(UV.x / 0.036) - 0.5) * 0.036); fine = (0.88 + 0.24 * n2(vec2(UV.x * 900.0, UV.y * 260.0))) * mix(1.0 + 0.9 * s, 1.08, smoothstep(0.004, 0.012, w)); }
	else if (k == 1) { fine = 0.80 + 0.40 * n2(UV * 900.0); fine = mix(fine, 1.0, smoothstep(0.0006, 0.002, foot)); }
	else if (k == 3) { fine = 0.72 + 0.56 * n2(vec2(UV.x * 1500.0, UV.y * 60.0)); fine = mix(fine, 1.0, smoothstep(0.0005, 0.0016, foot)); }
	else if (k == 0 || k == 2) { fine = 0.90 + 0.20 * n2(at.xy * 700.0 + at.z * 500.0); fine = mix(fine, 1.0, smoothstep(0.0008, 0.002, foot)); }
	else if (k == 10) { fine = 0.84 + 0.32 * n2(at.xz * 95.0 + at.y * 70.0); fine = mix(fine, 1.0, smoothstep(0.003, 0.010, foot)); }
	else if (k == 5 || k == 6) { fine = 0.80 + 0.40 * n2(vec2(UV.x * 160.0, UV.y * 9.0)); fine = mix(fine, 1.0, smoothstep(0.003, 0.012, foot)); }
	float ao = COLOR.a, afar = k == 3 && hair.x >= 0.0 ? smoothstep(0.0008, 0.0022, foot) : 0.0;
	if (k == 3 && dye.w > 0.0) { c = mix(c, dye.rgb * dot(c, vec3(0.30, 0.59, 0.11)) * dye.w, step(2.9, kind)); }
	if (k == 0) { c *= tan_of; }
	if (kind > 5.1 && kind < 5.3) { c *= mix(1.0, mix(0.90, 0.04, 1.0 - smoothstep(0.005, 0.011, foot)), seam); c *= mix(1.0, 0.93, smoothstep(0.005, 0.011, foot)); }   // (boards: the seams between them)
	c = mix(c, hair, 0.75 * afar * step(2.9, kind));
	ao = mix(ao, 0.80, 0.75 * afar);
	ALBEDO = c * fine * mix(0.42, 1.0, ao) * shade;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	ROUGHNESS = k == 4 ? 0.18 : k == 0 ? 0.52 : k == 2 ? 0.45 : k == 8 ? 0.42 : k == 3 ? 0.6 : k == 9 ? 0.46 : 0.88;
	METALLIC = k == 8 ? 0.6 : 0.0;
	SPECULAR = k == 1 || k == 6 || k == 7 ? 0.2 : 0.45;
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	NORMAL = normalize(mix(NORMAL, normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(at.x, max(at.y * 0.7, -0.01), at.z, 0.0)).xyz), 0.8 * afar));
	SPECULAR *= 1.0 - afar;
}
