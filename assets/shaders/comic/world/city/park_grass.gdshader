shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// assets/shaders/city/park_grass.gdshader, drawn (by hand, like park.gdshader here): two flat tones, no line round it (the last pass knows it by its normal).
#include "res://assets/shaders/comic/kind.gdshaderinc"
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
varying vec3 lit;
void fragment() {
	const vec3 LUM = vec3(0.3, 0.6, 0.1);
	vec3 c = texture(lawn, on_lawn).rgb;
	c *= mix(1.0, 0.30, smoothstep(0.05, 0.60, dot(c, LUM)));   // (as the lawn's own paint does)
	float k = (1.0 - away) * mix(1.0, 0.35, smoothstep(5.0, 20.0, far_off)), l = max(dot(c, LUM), 0.0002), s = log2(max(sqrt(l), 0.03)) / 0.34, f = floor(s), ks = clamp(fwidth(s) * 0.7, 0.02, 0.5);
	float t = exp2((f + smoothstep(0.5 - ks, 0.5 + ks, s - f)) * 0.34) * 1.12 + 0.09;
	vec3 hue = max(mix(vec3(1.0), c / l, 1.0), 0.0);
	float high = step(own.z > 0.2 ? 0.5 : 0.25, up_it), tone = own.z > 0.7 ? mix(0.62, 0.78, high) : own.z > 0.2 ? mix(0.56, 0.80, high) : mix(0.82, own.y > 0.62 ? 1.16 : own.y > 0.3 ? 0.98 : 0.80, high);
	tone *= mix(1.0, 1.15, high * smoothstep(0.40, 0.44, gusty));   // (the gusts roll over it, a tone lighter)
	t *= mix(1.0, tone, k);
	hue *= mix(vec3(1.0), own.z > 0.2 ? vec3(0.70, 1.04, 0.90) : own.y > 0.93 ? vec3(1.55, 0.92, 0.70) : vec3(1.0), k * high);
	if (petal > 0.3) {
		vec3 b = petal > 0.6 ? bloom * mix(0.55, 1.0, step(0.82, petal)) : vec3(0.80, 0.42, 0.04);
		t = 0.85 * sqrt(max(dot(b, LUM), 0.02));
		hue = b / max(dot(b, LUM), 0.02);
	}
	ALBEDO = hue * t * t;
	ROUGHNESS = clamp(t, 0.05, 1.0) * 0.48;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	lit = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0));
	NORMAL = kind_said_only(KIND_GRASS, 0.0, SCREEN_UV, INV_PROJECTION_MATRIX);   // (round each blade a line was only a black tangle)
}
void light() { DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(lit, LIGHT), 0.0) / PI; }
