// Written by tools/comic/writer from res://assets/shaders/third_person/ghost.gdshader: don't change it here. (made from: ebbd732c26e03925087ff6b996079600)
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, blend_premul_alpha;
// What a dash leaves of him behind (ThirdPersonGhosts): a dark shape with a red outline, that thins out from his feet up.
uniform vec4 hot : source_color = vec4(1.0, 0.05, 0.03, 1.0);
instance uniform float left : instance_index(0) = 1.0;   // 1 = just left behind, 0 = gone
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.2);
	float k = left * left;
	float st_a = 0.62 * k, st_r = clamp(fwidth(rim), 0.01, 0.3);
	ALBEDO = mix(vec3(0.006, 0.005, 0.009), vec3(0.20, 0.18, 0.21), smoothstep(0.42 - st_r, 0.42 + st_r, rim)) * st_a;
	ALPHA = st_a;
}
