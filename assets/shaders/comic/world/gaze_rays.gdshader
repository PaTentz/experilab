// Written by tools/comic/writer from res://assets/shaders/gaze_rays.gdshader: don't change it here. (made from: a7d28098ecc7090f087b36090d093b78)
shader_type spatial;
// A thin ray out of every eye (the Witness), all of them meeting where it looks. The mesh is a strip per eye with
// its points all on the eye: UV.x = its side, UV.y = how far along (tools/bodies/witness.js, ray()).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;

uniform vec4 colour : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.90, 0.66, 1.0);
uniform vec4 cold : source_color = vec4(0.62, 0.05, 0.02, 1.0);
uniform float width : hint_range(0.0, 0.3) = 0.035;
uniform float bunch : hint_range(0.0, 2.0) = 0.22;      // how far apart they still are where they meet, metres

instance uniform vec3 meet = vec3(0.0);                 // where they meet, in the world
instance uniform float power : hint_range(0.0, 4.0) = 0.0;
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;                // 0 = only looking (thin, dull red), 1 = it burns

varying float along;
varying float own;
varying float seen;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }

void vertex() {
	along = UV.y;
	own = COLOR.a;
	vec3 from = VERTEX;
	vec3 to = meet + (vec3(hash(own), hash(own + 3.1), hash(own + 7.7)) - 0.5) * 2.0 * bunch;
	vec3 d = to - from;
	float far = max(length(d), 0.01);
	seen = power * smoothstep(-0.25, 0.30, dot(normalize(NORMAL), d / far));   // (not through the back of its own head)
	vec3 p = from + d * along;
	vec3 look = CAMERA_POSITION_WORLD - p;
	float thick = max(width * (0.6 + 0.8 * hash(own + 1.7)) * mix(0.35, 1.0, heat), length(look) * 0.0012);   // (never thinner than a pixel)
	vec3 side = cross(d / far, look);
	VERTEX = p + side / max(length(side), 0.001) * (UV.x - 0.5) * thick * step(0.004, seen);
}

void fragment() {
	float across = step(abs(UV.x * 2.0 - 1.0), 0.6);
	float flick = 0.75 + 0.25 * sin(TIME * (19.0 + own * 23.0) + own * 60.0 - along * 30.0);
	ALBEDO = mix(cold.rgb, mix(colour.rgb, hot.rgb, smoothstep(0.5, 1.0, along)), heat) * across * flick * seen * mix(0.55, 0.38, along);
}
