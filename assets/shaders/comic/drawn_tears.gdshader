shader_type spatial;
// Black tears in the air (CrybabyTears): a thick rope of black water that hangs along the way it was thrown, or (drop) the head of it, pointed behind. Flat black with one cold glint along it.
// The same again, a bit bigger and seen from inside, is the pale edge round it (drawn_tears_edge.gdshader). A see-through one on purpose: so it stays as it is in the comic's picture.
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
#include "res://assets/shaders/comic/tears.gdshaderinc"
uniform vec3 water : source_color = vec3(0.030, 0.034, 0.055);
uniform vec3 glint : source_color = vec3(0.50, 0.60, 0.76);
uniform float glint_wide = 0.065;   // how wide the glint is, 0..1

void vertex() {
	vec3 at, out_way;
	tear_vertex(VERTEX, NORMAL, at, out_way);
	VERTEX = at;
	NORMAL = out_way;
}

void fragment() {
	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz + vec3(-0.45, 0.0, 0.55));
	float g = dot(normalize(NORMAL), up), k = max(fwidth(g), 0.004), edge = 1.0 - glint_wide;
	ALBEDO = mix(water, glint, smoothstep(edge - k, edge + k, g));
	ALPHA *= 1.0;
}
