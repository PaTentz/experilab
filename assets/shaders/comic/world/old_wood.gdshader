// Written by tools/comic/writer from res://assets/shaders/old_wood.gdshader: don't change it here. (made from: 34f19131ed26fb6dfe90ba05afe8a11f)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
instance uniform float st_kind : instance_index(15) = 0.0;
varying float st_shine;
// Old boards that were painted once: the paint cracks and peels, worst at the feet and edges. Grain runs up (Y).
// Vertex colour: red = its worn edges, green = light that reaches it.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 paint : source_color = vec4(0.075, 0.105, 0.085, 1.0);
uniform vec4 paint_old : source_color = vec4(0.16, 0.05, 0.035, 1.0);     // the coat under it
uniform vec4 wood : source_color = vec4(0.20, 0.145, 0.10, 1.0);
uniform vec4 wood_dark : source_color = vec4(0.045, 0.030, 0.022, 1.0);
uniform float painted : hint_range(0.0, 1.0) = 0.6;                      // how much of it is left
uniform float foot_rot : hint_range(0.0, 4.0) = 1.2;                     // metres up from its foot that are black with rot
uniform bool lying = false;                                              // its grain runs sideways (X)

varying vec3 at;
varying vec3 way;

void vertex() {
	at = lying ? VERTEX.yxz : VERTEX;
	way = lying ? NORMAL.yxz : NORMAL;
}

vec3 tri(vec3 p, vec3 w) {
	return texture(stone, p.zy).rgb * w.x + texture(stone, p.xz).rgb * w.y + texture(stone, p.xy).rgb * w.z;
}

void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 grain = tri(at * vec3(3.2, 0.22, 3.2), w);
	vec3 fine = vec3(0.5);
	vec3 big = tri(at * 0.55 + 0.17, w);
	vec3 chip = tri(at * vec3(0.9, 0.25, 0.9) + 0.6, w);
	float lines = grain.g * 0.6 + fine.g * 0.4;
	vec3 c = mix(wood_dark.rgb, wood.rgb, smoothstep(0.32, 0.62, lines));
	float height = lying ? 9.0 : at.y;
	float left = painted - COLOR.r * 0.40 - (1.0 - smoothstep(0.0, foot_rot, height)) * 0.35 + (big.r - 0.5) * 1.3 + (chip.g - 0.5) * 1.1 + (fine.r - 0.5) * 0.12;
	float soft = clamp(fwidth(left) * 0.9, 0.015, 0.25);   // (far off its edges go soft instead of turning to specks)
	float coat = smoothstep(0.515 - soft, 0.515 + soft, left);
	float old = smoothstep(0.415 - soft, 0.415 + soft, left) * (1.0 - coat);
	float lip = smoothstep(0.50, 0.53, left) * (1.0 - smoothstep(0.53, 0.62, left));   // (its torn edge catches the light)
	float crack = smoothstep(0.40, 0.34, fine.g) * coat;
	c = mix(c, paint_old.rgb * (0.6 + 0.6 * chip.r), old);
	c = mix(c, paint.rgb * (0.7 + 0.6 * big.g) * (1.0 - 0.7 * crack) + lip * 0.05, coat);
	float rot = (1.0 - smoothstep(0.0, foot_rot, height + (big.g - 0.5) * 1.2)) * 0.8;
	c = mix(c, wood_dark.rgb * 0.5, rot);
	c *= mix(0.25, 1.0, COLOR.g);
	float h = lines * (1.0 - coat) * 0.8 + coat * 0.5 - crack * 0.3;
	vec3 vx = dFdx(VERTEX), vy = dFdy(VERTEX);
	vec3 r1 = cross(vy, NORMAL), r2 = cross(NORMAL, vx);
	float det = dot(vx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * 0.012;
	NORMAL = normalize(abs(det) * NORMAL - g);
	ALBEDO = c;
	AO = mix(0.4, 1.0, COLOR.g);
	ROUGHNESS = mix(0.92, 0.55, coat * (1.0 - crack));
	st_shine = 1.0;
	if (st_kind > 0.5) {   // (somebody's own boards: said so that the last pass hears it, kind.gdshaderinc. A place's keep a hall's paint)
		ROUGHNESS = clamp(sqrt(dot(ALBEDO, vec3(0.3, 0.6, 0.1))), 0.05, 1.0) * 0.48;
		st_shine = 0.0;
	}
	st_true = NORMAL;
	NORMAL = kind_said(st_kind, st_true);
}

void light() {
	float st_l = max(dot(st_true, LIGHT), 0.0), st_v = max(dot(st_true, VIEW), 0.001), st_h = max(dot(st_true, normalize(LIGHT + VIEW)), 0.0);
	float st_r = ROUGHNESS * ROUGHNESS, st_d = st_h * st_h * (st_r * st_r - 1.0) + 1.0;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * st_l / PI;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * SPECULAR_AMOUNT * st_shine * st_l * 0.0196 * st_r * st_r / (PI * st_d * st_d) * 0.5 / max(mix(2.0 * st_l * st_v, st_l + st_v, st_r), 0.001);
}
