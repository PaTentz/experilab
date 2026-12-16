shader_type spatial;
// Little flames standing on fingertips (tools/bodies/people.js: flames): each a card that turns to you and
// always burns upward. UV.x = side (-1..1), UV.y = how far up; colour r = its own beat, g = its height (m).
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 core : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform vec4 edge : source_color = vec4(1.0, 0.28, 0.03, 1.0);
uniform float power = 3.0;
instance uniform float strength = 1.0;   // 0 = out, 1 = candles, more = flaring

varying vec2 at;

void vertex() {
	float size = COLOR.g * (0.55 + 0.45 * strength) * step(0.01, strength);
	at = UV;
	float t = TIME * 9.0 + COLOR.r * 40.0;
	float flick = 0.85 + 0.15 * sin(t) * sin(t * 0.37 + 1.0);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - world) + vec3(1e-5));
	world += side * UV.x * size * 0.30 + vec3(0.0, 1.0, 0.0) * (UV.y * 1.15 - 0.10) * size * flick;
	world += side * sin(t * 0.8 + UV.y * 2.0) * 0.06 * size * UV.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float y = at.y;
	float w = 0.85 * sqrt(clamp(y * 3.2, 0.0, 1.0)) * pow(1.0 - y, 0.75);
	float d = abs(at.x) / max(w, 0.001);
	float inner = smoothstep(0.75, 0.0, d) * smoothstep(0.95, 0.25, y);
	ALBEDO = mix(edge.rgb, core.rgb, inner) * power * (0.6 + 0.6 * strength);
	ALPHA = smoothstep(1.0, 0.35, d) * step(0.001, w) * (0.35 + 0.65 * inner);
}
