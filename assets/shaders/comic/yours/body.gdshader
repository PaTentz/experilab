shader_type spatial;
// All of you, drawn by hand: plates, boots and suit on one sheet, cables, laces and lights by themselves.
render_mode ambient_light_disabled, cull_disabled;
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/yours/coat.gdshaderinc"
#include "res://assets/shaders/comic/yours/blood.gdshaderinc"
void vertex() { st_on = VERTEX; }
void fragment() {
	int i = clamp(int(COLOR.a * 15.0 + 0.5), 0, 13);
	vec3 c;
	float left = 1.0, strokes;
	st_strokes = 0.5;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	if (i == 9) {
		if (torn(UV, COLOR.r) > 0.5) { discard; }
		c = cloth(UV, COLOR, !FRONT_FACING || COLOR.b > 0.5, left, strokes);
		st_strokes = strokes;
	} else {
		if (!FRONT_FACING) { discard; }
		if (i < 9) {
			vec4 s = texture(sheet, UV2);
			st_strokes = s.g;
			left = 1.0 - inked(s.r);
			c = painted(i, s.b);
		} else if (i < 12) {   // cables and laces: a dark side, a middle, a pale line along the top
			vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
			c = painted(i, 0.5 + 0.32 * dot(NORMAL, normalize(up + vec3(-0.3, 0.0, 0.4))) - 0.06);
		} else {   // his lights
			float small = smoothstep(0.0012, 0.0035, length(fwidth(VERTEX)));   // (from further away they would only be specks that come and go: dull there)
			c = mix(base[i], low[i] * 0.6, small);
			EMISSION = c * 0.9 * (1.0 - small);
		}
	}
	if (i < 12) { st_bloodied(c); }
	put(ALBEDO, ROUGHNESS, c, left, abs(dot(NORMAL, VIEW)));
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
