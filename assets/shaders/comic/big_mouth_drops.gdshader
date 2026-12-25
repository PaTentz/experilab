shader_type spatial;
// Fat drops in the air (BigMouthDrops), flown by the graphics card. What each needs sits where its place and size would be: [0] = how it left,
// [1] = when it left, how long it flies, how big it is, [2] = its colour, [3] = from where. A dark edge, its own colour, a paler side on top.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform float line = 1.0;   // how thick its black edge is: the drop grows by as much, its colour stays as big
uniform float gravity = 18.0;
varying flat vec3 own;
varying vec3 looks;
float grown() { return 1.0 + 0.0925 * (line - 1.0); }

void vertex() {
	vec3 left = MODEL_MATRIX[0].xyz;
	float t = now - MODEL_MATRIX[1].x, life = MODEL_MATRIX[1].y;
	float there = t >= 0.0 && t < life ? MODEL_MATRIX[1].z * smoothstep(0.0, 0.04, t) : 0.0;
	vec3 v = left - vec3(0.0, gravity * t, 0.0);
	vec3 at = MODEL_MATRIX[3].xyz + left * t - vec3(0.0, 0.5 * gravity * t * t, 0.0);
	float fast = length(v);
	vec3 along = fast > 0.01 ? v / fast : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(along, abs(along.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	mat3 turned = mat3(side, along, cross(side, along));
	vec3 p = VERTEX * vec3(1.0, 1.0 + min(fast * 0.09, 1.6), 1.0);
	p.xz *= 1.0 - 0.6 * smoothstep(0.0, 1.0, -VERTEX.y);   // (thin behind: a drop)
	at += turned * p * there * grown();
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	looks = turned * NORMAL;
	NORMAL = normalize((VIEW_MATRIX * vec4(looks, 0.0)).xyz);
	own = MODEL_MATRIX[2].xyz;
}

void fragment() {
	float edge = dot(normalize(NORMAL), VIEW);
	vec3 c = looks.y > 0.45 ? own * 1.35 + 0.02 : looks.y < -0.35 ? own * 0.4 : own;
	ALBEDO = edge < sqrt(max(1.0 - 0.8236 / (grown() * grown()), 0.0)) ? vec3(0.002, 0.0015, 0.0025) : c;
	ALPHA *= 1.0;
}
