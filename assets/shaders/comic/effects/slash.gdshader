shader_type spatial;
// A slash: three flat shapes, black round them, the brightest at the edge that cuts.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
instance uniform float in_front : instance_index(4) = 1.0;   // (yours is drawn in front of the world: WeaponModel.draw_in_front)
uniform float his = 0.0;   // (1: not yours. Where it goes past your face only its bright edge stays: solid, it hid half the screen)
uniform float line = 1.0;   // how thick the black round it is
void vertex() { Z_CLIP_SCALE = in_front; }
void fragment() {
	float a = COLOR.a;
	bool red = COLOR.r > COLOR.g * 1.25;
	vec3 deep = red ? vec3(0.42, 0.0, 0.02) : vec3(0.22, 0.32, 0.46), mid = red ? vec3(1.0, 0.10, 0.05) : vec3(0.66, 0.78, 0.90), lip = red ? vec3(1.0, 0.86, 0.62) : vec3(1.0);
	float s = sqrt(a), k = max(fwidth(s), 0.0001);
	vec3 c = mix(deep, mid, smoothstep(0.48 - k, 0.48 + k, s));
	c = mix(c, lip, smoothstep(0.68 - k, 0.68 + k, s));
	c *= 1.0 - smoothstep(0.035, 0.02, abs(s - 0.35)) * 0.85;      // (one drawn line along the swing)
	float near = his * (1.0 - smoothstep(1.0, 3.5, length(VERTEX))), ends = mix(0.20, red ? 0.57 : 0.61, near), ink = min(0.07, mix(1.0, k * 5.0, near)), out_ = max(ends + ink * (1.0 - line), 0.02);   // (thicker: outward, the slash itself stays)
	ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), c, smoothstep(ends + ink - k, ends + ink + k, s));
	ALPHA = smoothstep(out_ - k, out_ + k, s);
}
