shader_type spatial;
// A thread between two places: a tube 1 m long along Y, hung and shaken here. It's never thinner than a hair on your
// screen, however far off, so you always see it.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform vec4 colour : source_color = vec4(0.70, 1.0, 0.80, 1.0);
uniform vec4 hot : source_color = vec4(0.95, 1.0, 0.97, 1.0);
uniform float energy : hint_range(0.0, 10.0) = 1.0;
uniform float thin : hint_range(0.0, 0.01) = 0.0016;     // the thinnest it gets, per metre away
instance uniform float radius = 0.03;                     // metres
instance uniform float sag = 0.0;                         // how far it hangs through, metres
instance uniform float shake = 0.0;                       // how far it swings, metres
instance uniform float tight = 0.0;                       // 0 = loose, 1 = it cuts
instance uniform float shown = 1.0;                       // 0 = gone
instance uniform float from_end = 1.0;                    // only this much of it is there, from its start (it's being spat)

varying float along;

void vertex() {
	along = UV.y * 2.0;   // (a cylinder's side has the upper half of its UVs)
	float t = along;
	vec3 mid = (MODEL_MATRIX * vec4(0.0, 0.5 - t, 0.0, 1.0)).xyz;
	vec3 out_way = normalize(VERTEX - mid + vec3(0.00001));
	float hang = 4.0 * t * (1.0 - t);
	vec3 dir = normalize(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(dir, abs(dir.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	mid.y -= sag * hang;
	mid += (side * sin(TIME * 61.0) + cross(side, dir) * cos(TIME * 47.0)) * shake * sin(t * 3.14159 * 3.0) * hang;
	float r = max(radius, distance(mid, CAMERA_POSITION_WORLD) * thin) * mix(3.0, 3.6, tight);   // (and the glow round it)
	VERTEX = mid + out_way * r;
	NORMAL = out_way;
}

void fragment() {
	if (along > from_end) {
		discard;
	}
	float run = 0.75 + 0.25 * sin(along * 40.0 - TIME * mix(6.0, 30.0, tight));
	float middle = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float core = smoothstep(mix(0.88, 0.94, tight), mix(0.94, 0.98, tight), middle);
	vec3 c = mix(colour.rgb * 1.5, mix(colour.rgb, hot.rgb, core) * 2.2, tight);
	ALBEDO = c * energy * run * shown;
	ALPHA = clamp(shown, 0.0, 1.0) * max(core, pow(middle, 5.0) * mix(0.38, 0.45, tight));
}
