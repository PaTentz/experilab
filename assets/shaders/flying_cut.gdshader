shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
// A cut that has left its blade and keeps going (ShotBody "cut"): a box one metre each way, bent into a crescent.
// x = along the cut, -z = where it flies. A bright lip in front, dark behind it, torn into strips at the back.

instance uniform vec4 colour : source_color = vec4(1.0, 0.1, 0.08, 1.0);
instance uniform float drawn = 1.0;    // how much of it is there: it's drawn from its right end (x = 0.5) to its left
instance uniform float ring = 0.0;     // above 0 = it goes round, a wheel: how thick it is, as a part of how wide it is
instance uniform float grain = 1.0;    // its strips this many times finer (a very long one)
uniform float bend : hint_range(0.0, 3.0) = 1.1;      // how far its ends trail behind its middle
uniform float bright : hint_range(0.0, 12.0) = 2.0;

varying vec3 at;

float rand(float x) {
	return fract(sin(x * 127.1) * 43758.5453);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(rand(i), rand(i + 1.0), f * f * (3.0 - 2.0 * f));
}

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
	float back = at.z + 0.5;
	if (0.5 - at.x > drawn) {
		discard;
	}
	float tip = drawn < 1.0 ? 1.0 - smoothstep(0.0, 0.05, drawn - (0.5 - at.x)) : 0.0;   // (where the blade is drawing it now)
	float streak = noise1(at.x * 46.0 * grain + 3.0) * 0.6 + noise1(at.x * 150.0 * grain) * 0.4;
	if (back > 0.22 + streak * 0.8 - 0.06 * sin(TIME * 40.0 + at.x * 30.0 * grain)) {   // (torn into strips behind)
		discard;
	}
	float lip = (1.0 - smoothstep(0.0, 0.14, back)) * (1.0 - smoothstep(0.30, 0.50, abs(at.y)));   // (only its very edge)
	float near_lip = 1.0 - smoothstep(0.0, 0.5, back);
	vec3 body = colour.rgb * (0.02 + 0.30 * near_lip * near_lip * streak * streak);   // (dark, like the slit it leaves)
	ALBEDO = mix(body, mix(colour.rgb, vec3(1.0), 0.6) * bright, max(lip, tip));
}
