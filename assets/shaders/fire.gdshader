shader_type spatial;
// A fire: a card that turns to you (only round its upright), flames climbing it. UV.y = 0 at its top.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform vec4 core : source_color = vec4(1.0, 0.82, 0.42, 1.0);
uniform vec4 body : source_color = vec4(1.0, 0.30, 0.04, 1.0);
uniform vec4 tips : source_color = vec4(0.45, 0.03, 0.0, 1.0);
uniform float power : hint_range(0.0, 8.0) = 2.6;
uniform float speed : hint_range(0.0, 3.0) = 1.0;

varying float own;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	own = fract(dot(base, vec3(0.37, 0.71, 0.53)));
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - base) + vec3(1e-5));
	vec3 world = base + side * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float t = TIME * speed + own * 37.0;
	vec2 uv = pixel_look ? pixel_middle2(UV, vec2(22.0, 36.0)) : UV;
	float up = 1.0 - uv.y;
	float x = uv.x * 2.0 - 1.0;
	float slow = texture(stone, vec2(x * 0.06 + own, up * 0.05 - t * 0.11)).r - 0.5;
	float fast = texture(stone, vec2(x * 0.10 - own, up * 0.10 - t * 0.26)).g - 0.5;
	x += (slow * 0.9 + fast * 0.35) * up;
	float wide = mix(0.62, 0.05, pow(up, 0.75)) * smoothstep(0.0, 0.10, up);
	float tongue = texture(stone, vec2(x * 0.16 + own * 3.0, up * 0.12 - t * 0.34)).g;
	float heat = (1.0 - abs(x) / max(wide, 0.001)) * 0.9 + (tongue - 0.55) * 1.7 * up + 0.22 - up * 0.35;
	heat = clamp(heat, 0.0, 1.0);
	if (pixel_look) {   // (four colours, no soft rim)
		heat = floor(heat * 4.0 + 0.45) / 4.0;
	}
	vec3 c = mix(tips.rgb, body.rgb, smoothstep(0.05, 0.4, heat));
	c = mix(c, core.rgb, smoothstep(0.45, 0.9, heat));
	ALBEDO = c * power;
	ALPHA = smoothstep(0.02, 0.35, heat) * smoothstep(0.0, 0.05, up);
}
