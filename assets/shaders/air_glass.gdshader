shader_type spatial;
// A pane of cracked air (AirGlass): each shard shows the world behind it a little shifted, its edges
// glow; the cracks run outward (`front`), then the shards fall (`fall` seconds). The mesh carries, per
// corner: UV.x = metres to the shard's edge, UV.y = how far out (0..1), UV2 = the shard's middle,
// COLOR = the shard's own four random numbers.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 color : source_color = vec4(0.5, 0.95, 1.0, 1.0);
uniform float opacity = 1.0;
uniform float front = 2.0;       // how far out the cracks have run (1 = the edge)
uniform float fall = 0.0;        // seconds the shards have been falling
uniform float fade = 1.0;        // 1 = all there, 0 = gone
uniform float line = 0.004;      // half a crack's width (m)
uniform float glow = 3.0;
uniform float bend = 0.02;       // how far each shard shifts what's behind it (share of the screen)
uniform float tint = 0.12;       // how much of its colour a shard carries
uniform float push = 1.5;        // m/s outward
uniform float away = 1.0;        // m/s away from you
uniform float spin = 4.0;        // rad/s
uniform float gravity = 9.8;

varying flat vec4 own;

vec3 turn(vec3 v, vec3 axis, float a) {
	return v * cos(a) + cross(axis, v) * sin(a) + axis * dot(axis, v) * (1.0 - cos(a));
}

void vertex() {
	own = COLOR;
	vec3 mid = vec3(UV2, 0.0);
	vec3 axis = normalize(own.rgb - 0.5 + vec3(0.001));
	vec3 at = turn(VERTEX - mid, axis, fall * spin * (0.4 + 1.2 * own.a));
	vec3 down = normalize(transpose(mat3(MODEL_MATRIX)) * vec3(0.0, -1.0, 0.0));
	vec3 go = vec3(UV2 * push * (0.5 + own.r), -away * (0.4 + 1.2 * own.g));   // (z points at you)
	VERTEX = mid + at + go * fall + down * 0.5 * gravity * fall * fall;
}

void fragment() {
	float shown = 1.0 - smoothstep(front - 0.12, front, UV.y);
	float wide = max(line, fwidth(UV.x) * 0.75);   // (never thinner than a pixel)
	float edge = 1.0 - smoothstep(wide * 0.5, wide * 1.6, UV.x);
	float halo = exp(-UV.x / max(line * 7.0, 0.001)) * 0.25;
	float tip = (1.0 - smoothstep(0.0, 0.35, front - UV.y)) * step(UV.y, front);   // (hottest where it's still running)
	vec3 behind = textureLod(screen_tex, (pixel_look ? pixel_middle2(SCREEN_UV, vec2(640.0, 360.0)) : SCREEN_UV) + (own.rg - 0.5) * 2.0 * bend * shown, 0.0).rgb;
	vec3 face = mix(behind, behind * 0.85 + color.rgb * 0.35, tint * (0.4 + 1.2 * own.b));
	vec3 hot = mix(color.rgb, vec3(1.0), 0.35 + 0.65 * tip);
	ALBEDO = mix(face, hot * glow, clamp(edge + halo, 0.0, 1.0));
	ALPHA = shown * fade * opacity;
}
