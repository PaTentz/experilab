shader_type spatial;
// A floor with one picture over all of it (the Blade's hall): the picture's middle is the world's, or the floor's own once it falls.
#include "res://assets/shaders/painted/hall.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D water : hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;   // white = wet there
uniform float across = 64.0;   // metres the picture covers

void fragment() {
	vec3 n = normalize(way);
	vec2 uv = at.xz / across + 0.5;
	vec2 ux = dFdx(at).xz / across, uy = dFdy(at).xz / across;
	float seen = still_seen() * (1.0 - smoothstep(0.02, 0.12, at.y)) * mix(0.2, 1.0, COLOR.r);   // (its rough edge climbs up the foot of the wall; the baked dark of the corners)
	vec2 size = vec2(textureSize(picture, 0));
	vec2 p = sharp(uv * size, abs(ux * size) + abs(uy * size)) / size;
	float wet = textureGrad(water, p, ux, uy).r;
	vec3 bump = textureGrad(relief, uv, ux, uy).xyz * 2.0 - 1.0;
	bump.xy *= bumps * (1.0 - wet * 0.5);
	ALBEDO = textureGrad(picture, p, ux, uy).rgb * bright * (1.0 - 0.45 * wet) * seen;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (rides > 0.5 ? mat3(MODEL_MATRIX) : mat3(1.0)) * normalize(n * max(bump.z, 0.2) + vec3(1.0, 0.0, 0.0) * bump.x - vec3(0.0, 0.0, 1.0) * bump.y));
	ROUGHNESS = mix(dry_roughness, 0.5, wet);   // (wide and soft: a small white spot on the floor would look like the white glint that means parry)
	SPECULAR = mix(0.3, 0.2, wet) * seen;
	METALLIC = 0.0;
	AO = mix(1.0, COLOR.r, 0.8);
	AO_LIGHT_AFFECT = 0.35;
}
