shader_type spatial;
// His hall, drawn: arches, swords, the sewn ones, his face in the floor. Laid by where it is in the world.
render_mode ambient_light_disabled, specular_disabled;
uniform sampler2D ink_floor : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paint_floor : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D ink_wall : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_wall : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ink_brick : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paint_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D strokes : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool shaft = false;   // the hole he takes you down: plain blocks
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
	float s;
	vec4 p;
	if (way.y > 0.6) {
		vec2 uv = at.xz / 64.0 + 0.5;
		s = textureGrad(ink_floor, uv, dx.xz / 64.0, dy.xz / 64.0).r;
		p = textureGrad(paint_floor, uv, dx.xz / 64.0, dy.xz / 64.0);
		st_strokes = textureGrad(strokes, at.xz / 7.0, dx.xz / 7.0, dy.xz / 7.0).r;
	} else {
		float r2 = max(dot(at.xz, at.xz), 0.01), round_ = -atan(at.x, at.z) / TAU;
		vec2 gx = vec2(-(at.z * dx.x - at.x * dx.z) / r2 / TAU, -dx.y), gy = vec2(-(at.z * dy.x - at.x * dy.z) / r2 / TAU, -dy.y);
		if (!shaft && at.y > -1.0) {
			vec2 uv = vec2(round_, 1.0 - at.y / 23.0), k = vec2(1.0, 1.0 / 23.0);
			s = at.y > 22.4 || way.y < -0.35 ? 1.0 : textureGrad(ink_wall, uv, gx * k, gy * k).r;
			p = textureGrad(paint_wall, uv, gx * k, gy * k);
		} else {
			vec2 uv = vec2(round_ * 12.0, -at.y / 16.0), k = vec2(12.0, 1.0 / 16.0);
			s = way.y < -0.35 ? 1.0 : textureGrad(ink_brick, uv, gx * k, gy * k).r;
			p = textureGrad(paint_brick, uv, gx * k, gy * k);
		}
		vec2 k = vec2(29.0, 1.0 / 7.0);
		st_strokes = textureGrad(strokes, vec2(round_, -at.y) * k, gx * k, gy * k).r;
	}
	float hard = max(fwidth(p.a), 0.004);
	vec3 c = p.rgb * mix(mix(0.48, 1.0, smoothstep(0.36 - hard, 0.36 + hard, p.a)), 1.85, smoothstep(0.66 - hard, 0.66 + hard, p.a));
	if (dark_up.y > dark_up.x) { s = max(s, 0.5 + 4.0 * (smoothstep(dark_up.x, dark_up.y, high) - 0.25 - 0.5 * st_strokes)); }
	float st_v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004));
	float ks = clamp(fwidth(s) * 0.8, 0.004, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s);
	ALBEDO = c * max(left * left, 0.0001);
	ROUGHNESS = 0.78 + 0.20 * min(st_v, 0.95) * left;
	METALLIC = 0.0;
}
void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI * mix(0.68, 1.32, st_strokes);
}
