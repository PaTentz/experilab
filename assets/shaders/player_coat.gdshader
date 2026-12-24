shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/triplanar.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// Old black leather outside, dark red inside; in rags where red (vertex) says its end is near. blue = red on both sides.
uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;
uniform vec4 outer : source_color = vec4(0.050, 0.044, 0.046, 1.0);
uniform vec4 outer_b : source_color = vec4(0.024, 0.020, 0.023, 1.0);
uniform vec4 rubbed : source_color = vec4(0.115, 0.112, 0.118, 1.0);
uniform vec4 lining : source_color = vec4(0.215, 0.009, 0.009, 1.0);
uniform vec4 lining_b : source_color = vec4(0.050, 0.004, 0.005, 1.0);
uniform vec4 light : source_color = vec4(0.0);   // a friend's colour (WholeBody): the inside gives light of its own...
uniform float inside_light = 0.0;   // ...this much (0: none, your own coat)
uniform float edge_light = 0.0;   // ...and it shows at the torn ends and round him, from outside too
varying vec3 at;
varying vec3 way;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
// In your own view (BodyLegs) it moves; left alone it hangs as it was made. All in his own space, metres, standing.
instance uniform vec3 blow = vec3(0.0);   // the wind on it, as you go: how far it's pushed at its ends (1 = as much as it hangs)
instance uniform vec3 leg = vec3(0.0, -1.0, 0.0);   // the way the thigh under it goes (a front flap lies on it)
instance uniform float ground = -1000.0;   // how high the floor is: it spreads on it
const float WAIST = 1.06;
vec3 turned(vec3 p, vec3 axis, float a) { return p * cos(a) + cross(axis, p) * sin(a) + axis * dot(axis, p) * (1.0 - cos(a)); }
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	float hang = max(WAIST - VERTEX.y, 0.0);
	vec3 p = VERTEX, n = NORMAL, axis = cross(vec3(0.0, -1.0, 0.0), leg);
	if (length(axis) > 0.001) {
		float a = atan(length(axis), -leg.y) * smoothstep(0.0, 0.16, hang);
		vec3 hip = vec3(sign(p.x) * 0.066, 0.985, 0.0);
		axis = normalize(axis);
		p = hip + turned(p - hip, axis, a);
		n = turned(n, axis, a);
	}
	float strong = length(blow);
	if (strong > 0.001) {
		vec3 to = normalize(vec3(0.0, -1.0, 0.0) + blow * smoothstep(0.0, 0.7, hang));
		p += (to - vec3(0.0, -1.0, 0.0)) * hang;
		float beat = TIME * 12.0 - hang * 8.0;   // (always as quick: a pace that goes with the wind throws the cloth about whenever the wind changes, more the longer the game runs)
		float far = hang * hang * min(strong, 1.5);
		p += vec3(sin(beat + UV.x * 19.0), 0.6 * sin(beat * 0.8 + UV.x * 31.0), 0.3 * sin(beat * 1.1 + UV.x * 23.0)) * 0.055 * far;
		n = normalize(n + blow * 0.2 * hang);
	}
	if (p.y < ground) {
		p.xz += normalize(p.xz + vec2(0.001)) * (ground - p.y) * 0.7;
		p.y = ground + 0.004 + 0.012 * (0.5 + 0.5 * sin(UV.x * 60.0 + UV.y * 20.0));
	}
	VERTEX = p;
	NORMAL = n;
	way = n;
}
void fragment() {
	float strips = abs(n2(vec2(UV.x * 13.0, UV.y * 1.6)) * 2.0 - 1.0) * 0.55 + n2(vec2(UV.x * 34.0, UV.y * 3.5 + 9.0)) * 0.30 + n2(UV * vec2(120.0, 60.0)) * 0.15;
	float r = COLOR.r, end = r * 1.22 - strips * smoothstep(0.0, 0.55, r) * 0.95;
	float holes = smoothstep(0.80, 0.83, n2(UV * vec2(15.0, 7.0) + 4.0)) * smoothstep(0.22, 0.5, r);
	if (end > 0.50 || holes > 0.5) { discard; }
	float fray = max(smoothstep(0.40, 0.50, end), smoothstep(0.1, 0.5, holes));
	vec3 nn = normalize(way), w = pow(abs(nn), vec3(5.0)); w /= w.x + w.y + w.z;
	vec4 a = tri(stone, at / 0.42, w), b = tri(stone, at / 0.11 + 0.4, w);
	float roughness = b.g, shade = 1.0;
	if (pixel_look) {   // (its colours in pixels)
		float many = pixels_here(dFdx(at), dFdy(at), 90.0), blur = 1.5 + log2(90.0 / many);
		vec3 in_pixels = pixel_middle(at, many);
		a = tri_blurred(stone, in_pixels / 0.42, w, blur);
		b = tri_blurred(stone, in_pixels / 0.11 + 0.4, w, blur);
		shade = pixel_shade(at, many, 0.4);
	}
	bool in_side = !FRONT_FACING || COLOR.b > 0.5;
	vec3 c;
	if (in_side) { c = mix(lining_b.rgb, lining.rgb, smoothstep(0.36, 0.70, a.r * 0.6 + b.g * 0.4)) * (1.0 - fray * 0.7); }
	else { c = mix(outer_b.rgb, outer.rgb, smoothstep(0.35, 0.65, a.r)) * (0.85 + 0.3 * b.g); c = mix(c, rubbed.rgb, max(fray * 0.75, smoothstep(0.62, 0.78, a.g * 0.6 + b.g * 0.4) * 0.3)); }
	if (pixel_look) { c = fewer_shades(c, 14.0) * shade; }
	vec3 n = (tri(stone_normal, at / 0.16, w).xyz * 2.0 - 1.0) * 0.35;
	vec3 bent = normalize(nn + w.x * vec3(0.0, n.y, n.x) + w.y * vec3(n.x, 0.0, n.y) + w.z * vec3(n.x, n.y, 0.0));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(FRONT_FACING ? bent : -bent, 0.0)).xyz);
	float g = mix(1.0, clamp(COLOR.g, 0.0, 1.0), FRONT_FACING ? 1.0 : 0.35);
	ALBEDO = c * mix(0.15, 1.0, g);
	AO = mix(0.45, 1.0, g);
	ROUGHNESS = in_side ? 0.92 : clamp(0.88 + (roughness - 0.5) * 0.4 + fray * 0.2, 0.35, 1.0);
	SPECULAR = in_side ? 0.10 : 0.10;
	if (in_side) { BACKLIGHT = c * 0.55; }
	if (inside_light + edge_light > 0.0) {
		float weave = 0.25 + 0.75 * smoothstep(0.36, 0.70, a.r * 0.6 + b.g * 0.4);
		float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
		EMISSION = light.rgb * (in_side ? inside_light * weave : edge_light * max(smoothstep(0.30, 0.50, end), rim * 0.35));
	}
}
