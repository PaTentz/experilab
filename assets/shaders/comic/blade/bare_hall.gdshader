shader_type spatial;
// His hall as bare rock (Lab > World > Comic look > Drawn Arena off): one sheet for the floor, one that goes round the wall and on over the roof. Laid by where it is in the world.
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D floor_ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D floor_tone : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D floor_strokes : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wall_ink : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool shaft = false;   // the hole he takes you down: another side of the same rock; while you fall it goes on and on (the middle of the sheet, up and down again)
uniform vec3 floor_high : source_color = vec3(0.47, 0.47, 0.52);
uniform vec3 floor_base : source_color = vec3(0.35, 0.36, 0.43);
uniform vec3 floor_low : source_color = vec3(0.24, 0.25, 0.33);
uniform vec3 wall_high : source_color = vec3(0.38, 0.41, 0.48);
uniform vec3 wall_base : source_color = vec3(0.27, 0.31, 0.39);
uniform vec3 wall_low : source_color = vec3(0.18, 0.21, 0.29);
instance uniform float rides = 0.0;
instance uniform vec2 dark_up = vec2(0.0);
varying vec3 at;
varying float high;
varying vec3 way;
varying float st_strokes;
void vertex() {
	high = VERTEX.y;
	at = rides > 0.5 ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = rides > 0.5 ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 dx = dFdx(at), dy = dFdy(at);
	float s, t, hard;
	vec3 c;
	if (way.y > 0.6) {
		vec2 uv = at.xz / 65.0 + 0.5;
		s = textureGrad(floor_ink, uv, dx.xz / 65.0, dy.xz / 65.0).r;
		t = textureGrad(floor_tone, uv, dx.xz / 65.0, dy.xz / 65.0).r;
		hard = max(fwidth(t), 0.004);
		c = mix(mix(floor_low, floor_base, smoothstep(0.36 - hard, 0.36 + hard, t)), floor_high, smoothstep(0.66 - hard, 0.66 + hard, t));
		st_strokes = textureGrad(floor_strokes, uv, dx.xz / 65.0, dy.xz / 65.0).r;
	} else {
		float r = max(length(at.xz), 0.01), up = at.y;
		vec2 round_ = vec2(at.z, -at.x) / (r * r * TAU);
		float over = way.y < -0.35 ? 1.0 : 0.0;
		bool falls = shaft && dark_up.y <= dark_up.x;
		if (falls) { up = 2.5 + abs(mod(up, 24.0) - 12.0); }
		else if (over > 0.5) { up = max(23.8, 23.8 + 31.0 - r); }
		float up_dx = over > 0.5 ? -dot(at.xz, dx.xz) / r : dx.y, up_dy = over > 0.5 ? -dot(at.xz, dy.xz) / r : dy.y;
		vec2 uv = vec2(atan(at.x, at.z) / TAU + (shaft ? 0.87 : 0.5), up / 33.51);
		vec2 gx = vec2(dot(round_, dx.xz), up_dx / 33.51), gy = vec2(dot(round_, dy.xz), up_dy / 33.51);
		s = up > 33.0 || (shaft && over > 0.5) ? 1.0 : textureGrad(wall_ink, uv, gx, gy).r;
		t = textureGrad(wall_tone, uv, gx, gy).r;
		hard = max(fwidth(t), 0.004);
		c = mix(mix(wall_low, wall_base, smoothstep(0.36 - hard, 0.36 + hard, t)), wall_high, smoothstep(0.66 - hard, 0.66 + hard, t));
		st_strokes = textureGrad(strokes, uv * vec2(29.0, 4.8), gx * vec2(29.0, 4.8), gy * vec2(29.0, 4.8)).r;
	}
	if (dark_up.y > dark_up.x) { s = max(s, 0.5 + 4.0 * (smoothstep(dark_up.x, dark_up.y, high) - 0.25 - 0.5 * st_strokes)); }
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	float ks = clamp(fwidth(s) * 0.8, 0.004, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s);   // (a line thinner than a pixel gets paler, it doesn't break up: nothing crawls as you run)
	ALBEDO = c * max(left * left, 0.0001);
	ROUGHNESS = 0.78 + 0.20 * st_v * left;                 // (0.78: ink)
	METALLIC = 0.0;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI * mix(0.68, 1.32, st_strokes);
}
