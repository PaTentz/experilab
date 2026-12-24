shader_type spatial;
// Light coming up out of a crack or a hole, dust rising in it: brightest at the foot of its mesh, gone at the top.
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 colour : source_color = vec4(0.6, 0.88, 0.97, 1.0);
uniform float power : hint_range(0.0, 4.0) = 0.6;
uniform float height : hint_range(0.1, 10.0) = 2.4;   // the mesh's own, its foot at y = 0
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;

varying vec3 at;
varying float up;

void vertex() {
	up = VERTEX.y / height + 0.5;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float x = pixel_look ? (floor(UV.x * 110.0) + 0.5) / 110.0 : UV.x;
	float high = pixel_look ? (floor(up * height * 16.0) + 0.5) / (height * 16.0) : up;
	float rays = texture(stone, vec2(x * 1.5, high * 0.05 + TIME * 0.02)).g;
	float dust = texture(stone, vec2(x * 0.8, high * 0.4 - TIME * 0.07)).r;
	float near = smoothstep(0.5, 4.0, -VERTEX.z);
	float light = pow(max(1.0 - high, 0.0), 3.0) * smoothstep(0.3, 0.75, rays * 0.6 + dust * 0.6);
	if (pixel_look) {
		light = floor(light * 8.0 + 0.5) / 8.0;
	}
	ALBEDO = colour.rgb * power * light * pow(face, 2.0) * near;
}
