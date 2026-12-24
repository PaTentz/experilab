shader_type spatial;
// A round wall with one picture all the way round it, from its foot up (the Blade's hall). Under `from` and over `to` it's plain stone.
#include "res://assets/shaders/painted/hall.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tall = 23.0;     // how high the picture is, metres
uniform float from = -1.0;     // the picture is seen from this height...
uniform float to = 22.6;       // ...to this one (metres); over it the wall bends in
uniform float stones = 200.0;  // the plain stone goes round it in this many metres

void fragment() {
	vec3 n = normalize(way);
	vec3 ax = dFdx(at), ay = dFdy(at);
	float r2 = max(dot(at.xz, at.xz), 0.01);
	vec2 uv = vec2(-atan(at.x, at.z) / TAU, 1.0 - at.y / tall);
	vec2 ux = vec2(-(at.z * ax.x - at.x * ax.z) / r2 / TAU, -ax.y / tall), uy = vec2(-(at.z * ay.x - at.x * ay.z) / r2 / TAU, -ay.y / tall);
	vec3 right = normalize(vec3(-at.z, 0.0, at.x)), down = vec3(0.0, -1.0, 0.0);
	float painted = step(at.y, to) * step(from, at.y);
	vec2 many = vec2(stones, 1.0) * a_metre;
	vec2 q = vec2(uv.x, -at.y) * many, qx = vec2(ux.x, -ax.y) * many, qy = vec2(uy.x, -ay.y) * many;
	if (at.y > to && to > from) {
		q = at.xz * a_metre;
		qx = ax.xz * a_metre;
		qy = ay.xz * a_metre;
	}
	float seen = still_seen() * mix(0.2, 1.0, COLOR.r);   // (the baked dark of the corners)
	vec2 size = vec2(textureSize(picture, 0)), rs = vec2(textureSize(stone, 0));
	vec3 c = textureGrad(picture, sharp(uv * size, abs(ux * size) + abs(uy * size)) / size, ux, uy).rgb;
	vec3 bump = textureGrad(relief, uv, ux, uy).xyz * 2.0 - 1.0;
	bump.xy *= bumps * painted;
	c = mix(textureGrad(stone, sharp(q, abs(qx) + abs(qy)) / rs, qx / rs, qy / rs).rgb, c, painted);
	ALBEDO = c * bright * seen;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (rides > 0.5 ? mat3(MODEL_MATRIX) : mat3(1.0)) * normalize(n * max(bump.z, 0.2) + right * bump.x - down * bump.y));
	ROUGHNESS = dry_roughness;
	SPECULAR = 0.3 * seen;
	METALLIC = 0.0;
	AO = mix(1.0, COLOR.r, 0.8);
	AO_LIGHT_AFFECT = 0.35;
}
