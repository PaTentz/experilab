shader_type spatial;
// Screen-space cartoon outline: a full-screen quad on the camera finds edges in the
// depth buffer (silhouettes, object vs. background) and the normal buffer (creases,
// box corners) and draws them as ink lines. Tuned from the Lab's Look tab.
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;
uniform vec4 line_color : source_color = vec4(0.13, 0.07, 0.2, 1.0);
uniform float thickness = 2.0;          // pixels (at 1080p; scales with the screen)
uniform float depth_sensitivity = 0.25; // lower = more silhouette lines
uniform float normal_sensitivity = 0.5; // lower = more crease lines
uniform float fade_start = 40.0;        // metres: lines thin out past this...
uniform float fade_end = 110.0;         // ...and are gone here

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float inv_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.w / max(-v.z, 1e-4);   // 1/z is linear across a flat surface on screen
}

vec3 nrm(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 px = vec2(thickness * VIEWPORT_SIZE.y / 1080.0) / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	float c = inv_depth(uv, INV_PROJECTION_MATRIX);
	float l = inv_depth(uv - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float r = inv_depth(uv + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float u = inv_depth(uv - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = inv_depth(uv + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	// Second difference of 1/z: zero on any flat surface (no grazing-angle lines on
	// the floor), large where a surface ends in front of another.
	float lap = max(abs(l + r - 2.0 * c), abs(u + d - 2.0 * c)) / max(c, 1e-4);
	float depth_edge = smoothstep(depth_sensitivity, depth_sensitivity * 1.5, lap);
	vec3 n = nrm(uv);
	float nd = 0.0;
	nd = max(nd, 1.0 - dot(n, nrm(uv + vec2(px.x, 0.0))));
	nd = max(nd, 1.0 - dot(n, nrm(uv + vec2(0.0, px.y))));
	nd = max(nd, 1.0 - dot(n, nrm(uv - vec2(px.x, 0.0))));
	nd = max(nd, 1.0 - dot(n, nrm(uv - vec2(0.0, px.y))));
	float normal_edge = smoothstep(normal_sensitivity, normal_sensitivity * 1.4, nd);
	float dist = 1.0 / max(c, 1e-4);
	float fade = 1.0 - smoothstep(fade_start, fade_end, dist);
	float edge = max(depth_edge, normal_edge * fade);
	// No frame around the screen: samples past the border aren't real edges.
	vec2 inside = step(px * 1.5, uv) * step(uv, 1.0 - px * 1.5);
	edge *= inside.x * inside.y;
	ALBEDO = line_color.rgb;
	ALPHA = edge * line_color.a;
}
