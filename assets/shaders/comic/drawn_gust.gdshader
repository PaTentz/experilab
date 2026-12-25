shader_type spatial;
// Dust that streams into a mouth (WindbagAir): many streaks, each on its own way round and in, thin where it begins and where it ends. One flat colour, a little see-through: so the last pass draws no black edge round it (thin as it is, that would be all you see).
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.86, 0.80, 0.66);
uniform float from = 7.0;      // metres away where the furthest ones begin
uniform float thick = 0.040;   // half their width, metres (wider far off, or you don't see them)
instance uniform vec3 mouth = vec3(0.0);
instance uniform vec3 out_way = vec3(0.0, 0.0, -1.0);
instance uniform float phase = 0.0;
instance uniform float much = 0.0;

vec3 place(vec4 seed, float t) {
	vec3 side = normalize(cross(out_way, vec3(0.02, 1.0, 0.03))), up = cross(side, out_way);
	float r = from * (0.45 + 0.55 * seed.y) * pow(1.0 - t, 1.5), a = seed.x * 6.2832 + t * 2.6, wide = mix(0.35, 1.35, seed.z);
	vec3 p = mouth + (out_way * cos(wide) + (side * cos(a) + up * sin(a)) * sin(wide)) * r;
	p.y = max(p.y, 0.12 + 0.3 * seed.w);
	return p;
}

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float t = fract(seed.w + phase * (0.75 + 0.5 * seed.z));
	vec3 at = place(seed, t), to = place(seed, min(t + 0.02, 1.0)), way = to - at;
	way = length(way) > 0.0001 ? normalize(way) : -out_way;
	vec3 x = normalize(cross(way, vec3(0.03, 1.0, 0.05))), y = cross(way, x);
	float off = distance(at, CAMERA_POSITION_WORLD), there = much * smoothstep(0.0, 0.25, t) * smoothstep(0.88, 0.74, t) * smoothstep(1.0, 5.0, off);   // (never big right before your eyes)
	VERTEX = at + (x * VERTEX.x + y * VERTEX.y) * max(thick, off * 0.0065) * pow(there, 0.4) + way * VERTEX.z * (0.8 + 1.2 * t) * there;
	NORMAL = x * NORMAL.x + y * NORMAL.y;
}

void fragment() {
	vec3 a;
	float r;
	comic_paint(paint, 1.0, a, r);
	st_strokes = 0.5;
	st_true = normalize(NORMAL);
	ALBEDO = a;
	ROUGHNESS = r;
	SPECULAR = 0.0;
	ALPHA *= 0.92;
	EMISSION = paint * 0.55;
}
