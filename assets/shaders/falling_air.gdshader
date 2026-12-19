shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The air rushing up past you as you fall (FallingFloor): thin lines in a box round the camera. Each has its own place in it (COLOR); they go up
// with how far you've fallen, and come in again from below.

uniform float gone = 0.0;        // metres fallen
uniform float bright = 0.4;
uniform float wide = 26.0;       // half the box, metres
uniform float high = 22.0;
varying float shown;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 own = COLOR.rgb;
	float faster = 1.5 + own.y * own.x;
	vec3 at = own * vec3(wide, high, wide) * 2.0;
	at.y += gone * faster;
	vec3 rel = mod(at - eye, vec3(wide, high, wide) * 2.0) - vec3(wide, high, wide);   // (they stay where they are as you move through them)
	float tall = 0.9 + own.z * 1.8;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), rel + vec3(0.001, 0.0, 0.0)));
	float d = length(rel.xz);
	VERTEX = rel + eye + vec3(0.0, (UV.y - 0.5) * tall, 0.0) + side * UV.x * (0.003 + d * 0.0005);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(VERTEX, 1.0)).xyz;
	shown = smoothstep(2.5, 6.0, d) * (1.0 - smoothstep(wide * 0.6, wide, d)) * (1.0 - smoothstep(high * 0.6, high, abs(rel.y)));
}

void fragment() {
	float along = UV.y * (1.0 - UV.y) * 4.0;
	ALBEDO = vec3(0.55, 0.65, 0.8) * shown * along * bright;
}
