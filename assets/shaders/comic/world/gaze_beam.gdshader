// Written by tools/comic/writer from res://assets/shaders/gaze_beam.gdshader: don't change it here. (made from: 759ce50bfd1e8a330b157fe3dd8f562e)
shader_type spatial;
// A gaze you can see in the air: a tube of light from an eye to where it looks (a cylinder, 1 m long, 1 m round it).
// Looking for you: wide, dim, dust in it. Burning: narrow and white inside.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

uniform vec4 colour : source_color = vec4(1.0, 0.62, 0.22, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.93, 0.74, 1.0);
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;

instance uniform float power : hint_range(0.0, 8.0) = 0.0;
instance uniform float heat : hint_range(0.0, 1.0) = 0.0;      // 0 = it looks for you, 1 = it burns
instance uniform float narrow : hint_range(0.0, 1.0) = 0.3;    // how wide it is at the eye, as a share of its end

varying vec3 at;
varying float along;

void vertex() {
	along = VERTEX.y + 0.5;   // (0 at the eye, 1 where it looks)
	VERTEX.xz *= mix(narrow, 1.0, along);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float dust = texture(stone, vec2(at.x + at.z * 0.7, at.y - at.z * 0.4) * 0.09 + vec2(TIME * 0.015, TIME * 0.02)).r;
	float rush = texture(stone, vec2(along * 1.6 - TIME * 1.9, atan(NORMAL.x, NORMAL.y) * 0.16)).g;
	float body = (step(0.30, face) * 0.40 + step(0.66, face) * 0.60) * mix(0.55, 0.42, heat);
	float core = step(0.82, face) * heat * 1.5;
	float near = smoothstep(0.3, mix(4.0, 1.5, heat), -VERTEX.z);   // (not a wall of light in your face)
	vec3 c = colour.rgb * body * mix(0.10 + step(0.55, dust) * 0.6, 0.55 + step(0.52, rush) * 0.6, heat) + hot.rgb * core * 0.55;
	ALBEDO = c * power * near * mix(mix(1.0, 0.45, along) * (1.0 - smoothstep(0.70, 1.0, along) * 0.9), 1.0, heat);
}
