shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The third lemon's cigarette: a thin thread of smoke that winds up and comes apart. It always faces you.
#include "res://assets/shaders/city/city.gdshaderinc"

uniform vec4 smoke : source_color = vec4(0.62, 0.64, 0.72, 0.45);

void vertex() {
	vec3 to = INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz;
	float a = atan(to.x, to.z);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(cos(a), 0.0, -sin(a), 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(sin(a), 0.0, cos(a), 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * 0.35;
	float mid = 0.5 + (n2(vec2(up * 3.0 - t * 2.0, 3.0)) - 0.5) * 0.75 * up + sin(up * 9.0 - TIME * 1.4) * 0.05 * up;
	float wide = mix(0.018, 0.20, up * up);
	float d = abs(UV.x - mid) / wide;
	float thread = exp(-d * d) * (0.45 + 0.55 * fbm(vec2(UV.x * 5.0, up * 5.0 - t * 3.0)));
	ALBEDO = smoke.rgb;
	ALPHA = smoke.a * thread * smoothstep(1.0, 0.45, up) * smoothstep(0.0, 0.03, up);
}
