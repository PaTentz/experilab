shader_type spatial;
// The angry cube from the tower's cover: its face in front, its dark side all round. It shakes with rage,
// in fits, and hangs in the air as if it never came down.
uniform sampler2D faces : source_color, filter_linear_mipmap, repeat_disable;
uniform float own_light : hint_range(0.0, 1.0) = 0.60;
uniform float rage : hint_range(0.0, 0.05) = 0.008;   // how far it shakes, metres
uniform float bob : hint_range(0.0, 0.2) = 0.025;      // how far it floats up and down, metres

varying vec3 at;
varying vec3 way;

void vertex() {
	at = VERTEX;
	way = NORMAL;
	float fit = smoothstep(0.45, 0.8, sin(TIME * 1.1) * sin(TIME * 0.47 + 1.0));
	VERTEX += vec3(sin(TIME * 71.0), sin(TIME * 83.0 + 1.0), sin(TIME * 64.0 + 2.0)) * rage * fit;
	VERTEX.y += sin(TIME * 1.3) * bob;
}

uniform float size = 0.5;   // the cube's, metres

void fragment() {
	vec3 p = at / size;
	vec3 a = abs(way);
	vec2 q = a.z > 0.5 ? vec2(p.x * sign(way.z), -p.y) : (a.x > 0.5 ? vec2(-p.z * sign(way.x), -p.y) : p.xz);
	q = clamp(q + 0.5, 0.004, 0.996);
	bool front = way.z > 0.5;
	vec3 c = texture(faces, vec2(q.x * 0.5 + (front ? 0.0 : 0.5), q.y)).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.6;
	SPECULAR = 0.2;
	EMISSION = c * own_light;
}
