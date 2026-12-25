// Written by tools/comic/writer from res://assets/shaders/flying_cut.gdshader: don't change it here. (made from: 25ddbd29a1b7eb6a24be5baab03114c4)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
#include "res://assets/shaders/noise1.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// A cut that has left its blade and keeps going (ShotBody "cut"): a box one metre each way, bent into a crescent.
// x = along the cut, -z = where it flies. A bright lip in front, dark behind it, torn into strips at the back.

instance uniform vec4 colour : source_color = vec4(1.0, 0.1, 0.08, 1.0);
instance uniform float drawn = 1.0;    // how much of it is there: it's drawn from its right end (x = 0.5) to its left
instance uniform float ring = 0.0;     // above 0 = it goes round, a wheel: how thick it is, as a part of how wide it is
instance uniform float grain = 1.0;    // its strips this many times finer (a very long one)
uniform float bend : hint_range(0.0, 3.0) = 1.1;      // how far its ends trail behind its middle
uniform float bright : hint_range(0.0, 12.0) = 2.0;

varying vec3 at;

void vertex() {
	at = VERTEX;
	float x = VERTEX.x * 2.0;
	float left = max(1.0 - x * x, 0.0);
	float back = VERTEX.z + 0.5;                       // 0 = its lip, 1 = its torn end
	float wedge = 0.10 + 0.90 * sin(clamp(back * 1.3, 0.0, 1.0) * 3.14159);   // (thin in front)
	if (ring > 0.0) {
		float round_it = x * 3.14159265;               // (its two ends meet at the bottom)
		float away = 0.5 + VERTEX.y * wedge * ring;
		VERTEX = vec3(sin(round_it) * away, cos(round_it) * away, -0.5 + back);
	} else {
		VERTEX.y *= sqrt(left) * wedge;
		VERTEX.z = -0.5 + back * (0.25 + 0.75 * left) + x * x * bend;
	}
}

void fragment() {
	vec3 there = at;
	if (pixel_look) {   // (pixels as big on a long one as on a short one)
		vec3 many = clamp(round(vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) / 0.12), vec3(8.0), vec3(400.0));
		there = (floor((at + 0.5) * many) + 0.5) / many - 0.5;
	}
	float back = there.z + 0.5;
	if (0.5 - there.x > drawn) {
		discard;
	}
	float tip = drawn < 1.0 ? 1.0 - smoothstep(0.0, 0.05, drawn - (0.5 - there.x)) : 0.0;   // (where the blade is drawing it now)
	float streak = noise1(there.x * 46.0 * grain + 3.0) * 0.6 + noise1(there.x * 150.0 * grain) * 0.4;
	float st_by = 1.0 - smoothstep(2.0, 9.0, length(VERTEX));   // (going past you only its front stays, torn short: whole, it hid half the screen)
	if (back > mix(0.22, 0.13, st_by) + streak * mix(0.8, 0.20, st_by) - 0.06 * (1.0 - st_by) * sin(TIME * 40.0 + there.x * 30.0 * grain)) {   // (torn into strips behind)
		discard;
	}
	float lip = (1.0 - smoothstep(0.0, 0.14, back)) * (1.0 - smoothstep(0.30, 0.50, abs(there.y)));   // (only its very edge)
	float near_lip = 1.0 - smoothstep(0.0, 0.5, back);
	vec3 body = colour.rgb * (0.02 + 0.30 * near_lip * near_lip * streak * streak);   // (dark, like the slit it leaves)
	ALBEDO = mix(body, mix(colour.rgb, vec3(1.0), 0.6) * bright, max(lip, tip));
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_FLIES, normalize(NORMAL));
}
