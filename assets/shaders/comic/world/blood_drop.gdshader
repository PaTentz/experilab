// Written by tools/comic/writer from res://assets/shaders/blood_drop.gdshader: don't change it here. (made from: 41ed39feae70e3ef52342dcebad840d1)
shader_type spatial;
// A drop of blood in the air (Blood): the graphics card flies it. What it needs sits where its place and size would be: [0] = how it
// left, [1] = when it left, how long it flies, how thick it is, [3] = from where. No light on it: dark in every place, never a bright side.
render_mode unshaded, shadows_disabled, skip_vertex_transform, cull_disabled;

#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform float now = 0.0;
uniform float gravity = 18.0;

void vertex() {
	vec3 left = MODEL_MATRIX[0].xyz;
	float t = now - MODEL_MATRIX[1].x;
	vec3 at = MODEL_MATRIX[3].xyz + left * t - vec3(0.0, 0.5 * gravity * t * t, 0.0);
	vec3 v = left - vec3(0.0, gravity * t, 0.0);
	float fast = length(v);
	vec3 along = fast > 0.01 ? v / fast : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(along, abs(along.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	float far = distance(at, CAMERA_POSITION_WORLD);
	float thick = min(MODEL_MATRIX[1].z, 0.007 * far) * smoothstep(0.3, 1.0, far);   // (near your eyes it's a thin streak too, never a fat drop)
	float up = t >= 0.0 && t < MODEL_MATRIX[1].y ? 1.0 : 0.0;
	vec3 p = VERTEX * 2.0 * up;
	at += side * p.x * thick + along * p.y * (thick * 1.3 + min(fast * 0.007, thick * 6.0)) + cross(side, along) * p.z * thick;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
}

void fragment() {
	ALBEDO = st_paint(COLOR.rgb) * 0.89;
	ALPHA = 1.0;
}
