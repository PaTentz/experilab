shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// The park's grass, clover, ferns and flowers (ParkGrass), lit like the lawn they stand on.
#include "res://assets/shaders/city/park_wind.gdshaderinc"
uniform sampler2D lawn : source_color, filter_linear_mipmap, repeat_enable;   // (the lawn's own colours: at its foot, and all of it from afar, the grass is the lawn)
varying float up_it;
varying flat vec3 own;    // a number of its own for the tuft and the blade, what it is (0 grass, 0.5 fern, 1 clover)
varying float away;       // 0 near, 1 where it ends
varying vec2 on_lawn;
varying flat float far_off;
varying float gusty;       // how hard the wind blows there
varying flat vec3 bloom;   // a flower's colour
varying float petal;       // 0: none; to 0.5: its heart; 0.7 to 1: from the middle of a petal to its edge
const vec3 BLOOMS[5] = { vec3(0.93, 0.20, 0.40), vec3(0.98, 0.72, 0.08), vec3(0.42, 0.18, 0.92), vec3(0.88, 0.88, 0.82), vec3(0.95, 0.36, 0.06) };
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float d = distance(root, CAMERA_POSITION_WORLD), ends = INSTANCE_CUSTOM.y * 40.0;
	away = smoothstep(ends * 0.55, ends * 0.97, d);
	far_off = d;
	own = vec3(INSTANCE_CUSTOM.x, COLOR.r, COLOR.g);
	bloom = BLOOMS[clamp(int(INSTANCE_CUSTOM.w + 0.5) - 2, 0, 4)];
	petal = COLOR.b;
	up_it = UV.y;
	float px = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y), wide = length(MODEL_MATRIX[0].xyz);
	VERTEX += NORMAL * max(px * 0.62 - UV.x * wide, 0.0) / max(wide, 0.01) * step(UV.y, 2.0);   // (no blade thinner than a pixel, or it comes and goes)
	VERTEX.y *= 1.0 - away;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// the wind lays it over, more toward its tip; ferns and clover give less
	gusty = blow(root.xz);
	float lies = (min(gusty * (0.85 + 0.3 * own.x), 1.2) + (0.05 + 0.10 * min(gusty, 1.0)) * sin(TIME * 3.1 + root.x * 1.7 + root.z * 1.1 + own.y * 5.0) + 0.05 * min(gusty, 1.0) * sin(TIME * 9.0 + own.y * 40.0 + root.x * 3.0)) * UV.y * (own.z > 0.7 ? 0.25 : own.z > 0.2 ? 0.45 : 1.0);
	float tall = w.y - root.y;
	w.xz += park_wind.xz * sin(lies) * tall;
	w.y = root.y + tall * cos(lies);
	on_lawn = root.xz * 0.1;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_MATRIX[1].xyz, 0.0)).xyz);   // (the light the ground has there: the hill leans)
}
void fragment() {
	vec3 c = texture(lawn, on_lawn).rgb;
	float k = (1.0 - away * 0.85) * mix(1.0, 0.30, smoothstep(5.0, 20.0, far_off));   // (farther: calmer, or it shimmers as you run)
	vec3 tip = own.z > 0.7 ? c * vec3(0.50, 0.86, 0.62) : own.z > 0.2 ? c * vec3(0.62, 0.86, 0.50) : mix(c * vec3(1.45, 1.30, 0.92), c * vec3(2.20, 1.45, 0.85), step(0.90, own.y) * 0.7);
	tip *= 0.84 + 0.16 * own.x + 0.22 * fract(own.y * 7.0);
	ALBEDO = mix(c, mix(c * vec3(0.58, 0.68, 0.56), tip, smoothstep(0.0, 0.62, up_it)), k);
	ALBEDO *= 1.0 + 0.38 * smoothstep(0.12, 0.8, gusty) * up_it * (1.0 - away);   // (laid over it shows its pale side: you see the gusts roll)
	if (petal > 0.6) { ALBEDO = bloom * mix(0.45, 1.0, (petal - 0.7) / 0.3) * (0.85 + 0.25 * own.y); }
	else if (petal > 0.3) { ALBEDO = vec3(0.80, 0.42, 0.04); }
	ROUGHNESS = 0.9;
	SPECULAR = 0.15 * k;
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));   // (both sides of a blade in the light the lawn has)
}
