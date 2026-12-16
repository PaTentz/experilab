shader_type spatial;
// A sea of ash and cloud all round a high place: it rolls slowly, thins out where rock stands in it and fades
// into the horizon's own colour far off.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec4 dark : source_color = vec4(0.030, 0.034, 0.044, 1.0);
uniform vec4 light : source_color = vec4(0.36, 0.40, 0.47, 1.0);
uniform vec4 far : source_color = vec4(0.42, 0.46, 0.53, 1.0);
uniform float far_at = 620.0;
uniform float hole = 65.0;   // nothing of it within this many metres of its middle: the place it lies round
uniform float roll : hint_range(0.0, 5.0) = 1.0;

varying vec3 at;
varying vec3 mid;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mid = MODEL_MATRIX[3].xyz;
}

void fragment() {
	if (distance(at.xz, mid.xz) < hole) {
		discard;
	}
	vec2 p = at.xz * 0.006;
	vec2 bend = vec2(texture(stone, p * 0.7 + TIME * 0.0011 * roll).r, texture(stone, p * 0.7 + 0.4 - TIME * 0.0009 * roll).r);
	float n = texture(stone, p + bend * 0.35 + vec2(TIME * 0.0016, 0.0) * roll).r;
	float m = texture(stone, p * 3.1 + bend * 0.6 - vec2(0.0, TIME * 0.003) * roll).r;
	float lit = smoothstep(0.30, 0.80, n * 0.72 + m * 0.30);
	float away = length(at - CAMERA_POSITION_WORLD);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	float behind = length(v.xyz / v.w) - length(VERTEX);
	ALBEDO = mix(mix(dark.rgb, light.rgb, lit * lit), far.rgb, smoothstep(far_at * 0.12, far_at, away));
	ALPHA = clamp(behind / 7.0, 0.0, 1.0);
}
