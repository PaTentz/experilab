shader_type spatial;
// Light you can see in the air: a cone or a tube under a hole, dust drifting in it. Brightest at its top.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 colour : source_color = vec4(0.7, 0.8, 1.0, 1.0);
uniform float power : hint_range(0.0, 2.0) = 0.12;
uniform float dust : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float drift = texture(stone, vec2(at.x + at.z, at.y) * 0.05 + vec2(TIME * 0.006, TIME * 0.010)).r;
	float near = smoothstep(0.5, 5.0, -VERTEX.z);   // (not in your face when you walk through it)
	ALBEDO = colour.rgb * power * mix(1.0, drift * 1.6, dust) * pow(1.0 - UV.y, 1.2) * pow(face, 2.5) * near;
}
