// Written by tools/comic/writer from res://assets/shaders/soft_glow.gdshader: don't change it here. (made from: fbfcdde6b013f02600088d3c20edd8c7)
shader_type spatial;
// A soft ball of light on a sphere mesh (muzzle flashes, hits, explosions): bright in the middle and
// fading to nothing at its edge, however the sphere is stretched, instead of a ball with a hard rim.
// How far each pixel's line of sight passes from the middle decides how bright it is. Fx.soft makes
// its materials; the Lab's Soft or sharp flashes sets softness, core and glow.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://assets/shaders/ball_moves.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform float radius = 0.5;                       // the mesh's own
uniform float softness : hint_range(0.0, 1.0) = 0.8; // 0 = a hard ball
uniform float core : hint_range(0.0, 1.0) = 0.6;  // how white the middle is
uniform float glow = 1.0;                         // extra brightness (the bloom picks it up)
uniform float spikes : hint_range(0.0, 1.0) = 0.0; // 0 = round, 1 = a star (round its z axis)
uniform float spike_count = 5.0;                  // how many points the star has
uniform vec3 middle : source_color = vec3(1.0);   // the colour of its hot middle (core says how much)
uniform float blend_near = 0.0;                   // fades where it meets a wall, over this share of its size (0 = cut off sharp)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;

instance uniform float st_left : instance_index(8) = 1.0;
instance uniform float st_warm : instance_index(9) = 0.0;
instance uniform float st_line : instance_index(14) = 1.0;   // how thick the black round it is
varying vec3 at;      // this spot and the eye, in the ball's own space
varying vec3 eye;
varying float world_r;
varying flat vec4 shown;   // its colour now, and how much of it is left
varying flat float size;   // how big it is now, as a share of its full size (EffectStage.add_ball)

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
	VERTEX *= 1.0 + 0.6 * softness;   // (softer looks smaller: it starts bigger)
	size = max(ball_size(), 0.0001);
	shown = vec4(color.rgb * tint.rgb, color.a * tint.a * ball_left());
	at = VERTEX * size;
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	world_r = radius * length(MODEL_MATRIX[0].xyz) * size;
	bool inside = length(eye) < radius * (1.0 + 0.6 * softness) * size;
	if (inside) {                         // from outside you see its near side; from inside its far side: turned inside out
		at.x = -at.x;
	}
	VERTEX = at;
	POSITION = PROJECTION_MATRIX * (VIEW_MATRIX * (MODEL_MATRIX * vec4(VERTEX, 1.0)));
	if (inside) {                         // (and walls nearer than its far side don't cut it off)
		POSITION.z = POSITION.w;
		Z_CLIP_SCALE = 1.0;
	}
}

void fragment() {
	float r = radius * (1.0 + 0.6 * softness) * size;
	float deep = length(eye) / r;         // where the eye is: 0 = in the middle, 1 = at the edge
	bool inside = deep < 1.0;
	vec3 way = normalize(at - eye);
	if (pixel_look) {   // (a star's points are thin: smaller pixels, or a shot's flash is two squares)
		way = sight_in_pixels(way, VIEW_MATRIX * MODEL_MATRIX, clamp(world_r / 7.0, 0.012, 0.22) / (1.0 + 2.5 * spikes));
	}
	vec3 q = eye + way * max(-dot(eye, way), 0.0);   // the nearest spot to the middle you see along this line
	if (spikes > 0.0) {
		float a = atan(q.y, q.x);
		float star = 0.6 * pow(abs(cos(a * 0.5 * spike_count)), 6.0) + 0.4 * pow(abs(cos(a * 0.5 * (spike_count + 2.0) + 1.3)), 8.0);
		r *= mix(1.0, 0.45 + 0.55 * star, spikes);
	}
	float x = clamp(1.0 - length(q) / r, 0.0, 1.0);
	float a = softness > 0.01 ? smoothstep(0.0, softness, x) : step(0.0001, x);
	if (blend_near > 0.0 && softness > 0.01) {
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
		float front = inside ? (VIEW_MATRIX * MODEL_MATRIX * vec4(q, 1.0)).z + 0.5 * world_r : VERTEX.z;
		a *= clamp((front - v.z / v.w) / max(blend_near * world_r * softness, 0.001), 0.0, 1.0);
	}
	if (inside) {                         // (right in it, it stays faint: you still see the fight)
		a *= mix(0.2, 1.0, smoothstep(0.3, 1.0, deep));
	}
	if (pixel_look) {
		a = floor(a * 3.0 + (spikes > 0.0 ? 0.85 : 0.6)) / 3.0;
		x = floor(x * 4.0 + 0.5) / 4.0;
	}
	float hot = core * smoothstep(0.35, 0.9, x);
	ALBEDO = mix(shown.rgb, middle, hot) * (1.0 + glow * smoothstep(0.1, 1.0, x));
	
	{
		float st_asp = VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
		vec4 st_m = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0));
		vec2 st_o = (SCREEN_UV - 0.5 - st_m.xy / max(st_m.w, 0.001) * 0.5) * vec2(st_asp, 1.0);
		float st_an = atan(st_o.y, st_o.x) * 11.0 / PI;
		float st_r = abs(fract(st_an) - 0.5) * 2.0 * (0.6 + 0.4 * sin(floor(st_an) * 2.7));
		float st_big = mix(mix(0.42, 1.0, smoothstep(0.8, 4.5, length((VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.0)).xyz))), 1.0, st_warm);   // (one right in front of you stays small: solid, it hid him)
		float st_x = (1.0 - (1.0 - x) / st_big) * min(shown.a * st_left * 1.3, 1.0) + 0.04 - st_r * 0.30;
		float st_top = min(shown.a * st_left * 1.3, 1.0);
		float st_k = min(clamp(fwidth(x) / st_big * 2.6, 0.008, 0.10), st_top * 0.25);
		vec3 st_out = mix(shown.rgb * 0.8, vec3(1.0, 0.30, 0.02), st_warm), st_mid = mix(mix(vec3(1.0, 0.72, 0.16), shown.rgb, 0.4), vec3(1.0, 0.66, 0.10), st_warm);
		ALBEDO = st_x > mix(0.42, 0.34, st_warm) ? vec3(1.0, 0.97, 0.86) : st_x > mix(0.20, 0.17, st_warm) ? st_mid : st_out;
		ALBEDO = st_x < 0.02 + st_k ? vec3(0.0016, 0.0012, 0.0022) : ALBEDO;
		float st_from = 0.02 + st_k * (1.0 - st_line);   // (thicker: outward)
		ALPHA *= max(step(max(st_from, 0.02), st_x), step(0.0001, x) * step(st_from, st_x)) * step(0.08, st_top);
	}

}
