// Written by tools/comic/writer from res://assets/shaders/burn_flake.gdshader: don't change it here. (made from: b744d2b7091ab8bbdbfd6344116031aa)
shader_type spatial;
// Glowing flakes coming off a burning body (BurntBody; a MultiMesh in the world): each is born where
// the fire just was, drifts up, cools to ash and is gone. Its custom data: when, two randoms, its size.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

#include "res://assets/shaders/comic/kind.gdshaderinc"
uniform float now = 0.0;
uniform float life = 1.0;
uniform float rise = 0.9;
uniform float sway = 0.25;
uniform float glow = 6.0;
uniform vec4 fire : source_color = vec4(1.0, 0.36, 0.06, 1.0);

varying flat float age;

void vertex() {
	float t = now - INSTANCE_CUSTOM.x;
	float mine = life * (0.5 + INSTANCE_CUSTOM.y);
	age = t / mine;
	float size = t < 0.0 || age >= 1.0 ? 0.0 : (INSTANCE_CUSTOM.z > 0.35 ? 0.0 : 2.0) * INSTANCE_CUSTOM.w * (1.0 - age * age);
	float a = INSTANCE_CUSTOM.z * 6.283;
	float turn = a + t * (INSTANCE_CUSTOM.y - 0.5) * 14.0;
	vec3 mid = MODEL_MATRIX[3].xyz;
	mid += vec3(cos(a), 0.0, sin(a)) * t * sway * 1.5;
	mid += vec3(sin(t * 4.0 + a), 0.0, cos(t * 3.3 + a)) * sway * 0.35 * min(t * 2.0, 1.0);
	mid.y += rise * t * (0.5 + INSTANCE_CUSTOM.y);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * (VERTEX.xy * vec2(1.0, 0.45 + 0.5 * abs(cos(turn * 1.7))));
	vec3 p = mid + (INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y) * size;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(p, 1.0));
}

void fragment() {
	float heat = 1.0 - smoothstep(0.15, 0.75, age);
	ALBEDO = heat > 0.72 ? vec3(1.0, 0.82, 0.42) * 1.6 : heat > 0.25 ? vec3(1.0, 0.36, 0.03) : vec3(0.0016, 0.0012, 0.0022);
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_FLIES, vec3(0.0, 0.0, 1.0));
}
