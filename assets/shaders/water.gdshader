shader_type spatial;
// Water's surface (resources/liquids/water.tres uses it through assets/materials/water_surface.tres).
// See-through where it's shallow, darker the deeper the ground under it is; slow rolling
// ripples catch the light. Seen from below (swimming) it's the same surface, darker.
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow : source_color = vec4(0.2, 0.58, 0.64, 0.5);   // colour over shallow ground (alpha: how see-through)
uniform vec4 deep : source_color = vec4(0.03, 0.17, 0.25, 0.93);    // colour over deep water
uniform float clear_depth : hint_range(0.2, 20.0) = 3.0;            // metres of water before it looks fully deep
uniform float ripple_size : hint_range(0.2, 20.0) = 3.5;            // how big the ripples are, in metres
uniform float ripple_speed : hint_range(0.0, 3.0) = 0.3;            // how fast they roll
uniform float ripple_strength : hint_range(0.0, 2.0) = 0.35;        // how much they bend the light
uniform float shine : hint_range(0.0, 1.0) = 0.06;                  // roughness (lower = sharper reflections of the sky and lights)
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float ripples(vec2 p, float t) {
	return noise(p + vec2(t, t * 0.6)) * 0.6 + noise(p * 2.3 - vec2(t * 0.8, -t * 1.1)) * 0.3 + noise(p * 5.1 + vec2(-t * 1.7, t)) * 0.1;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz / ripple_size;
	float t = TIME * ripple_speed;
	float e = 0.04;
	float h0 = ripples(p, t);
	float hx = ripples(p + vec2(e, 0.0), t);
	float hz = ripples(p + vec2(0.0, e), t);
	vec3 n = normalize(vec3((h0 - hx) / e * ripple_strength, 1.0, (h0 - hz) / e * ripple_strength));
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	behind.xyz /= behind.w;
	float thick = clamp((VERTEX.z - behind.z) / clear_depth, 0.0, 1.0);
	vec4 c = mix(shallow, deep, thick);
	if (!FRONT_FACING) {
		c = vec4(deep.rgb * 1.3, 0.7);
	}
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ROUGHNESS = shine;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
