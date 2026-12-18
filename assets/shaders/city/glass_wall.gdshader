shader_type spatial;
// The outer walls' irons: tall pointed windows with round ones between their points, so you see the sky and
// the drop. Only the irons are drawn here; the panes between them are glass_pane.gdshader, on the same faces.
#include "res://assets/shaders/city/city.gdshaderinc"
#include "res://assets/shaders/city/glass_wall.gdshaderinc"

uniform vec4 iron : source_color = vec4(0.050, 0.055, 0.060, 1.0);
uniform vec4 rust : source_color = vec4(0.20, 0.08, 0.03, 1.0);

void fragment() {
	float side = COLOR.g * 10.0;
	vec2 p = UV;
	float px = max(length(dFdx(p)), length(dFdy(p))) * 0.75;
	float d = -1.0;
	vec2 pane;
	if (side < 3.5 && UV2.x > 3.0) {
		d = irons(p + vec2(UV2.x * 0.5, 0.0), UV2, pane);
		if (d > px * 0.5) {
			discard;
		}
	}
	float wear = fbm(p * 1.4);
	vec3 c = iron.rgb * (0.6 + 0.9 * wear);
	c = mix(c, rust.rgb * (0.5 + 0.8 * n2(p * 9.0)), smoothstep(0.55, 0.75, wear) * 0.8);
	c *= 0.55 + 0.45 * smoothstep(0.0, 0.10, -d);
	vec2 u = vec2(dFdx(d), dFdy(d));
	float round_it = smoothstep(0.14, 0.0, -d);
	vec3 slope = normalize(dFdx(VERTEX) * u.x + dFdy(VERTEX) * u.y + vec3(1e-6));
	NORMAL = normalize(NORMAL + slope * round_it * 0.7);
	ALBEDO = c;
	METALLIC = 0.5;
	ROUGHNESS = 0.5 + 0.3 * wear;
}
