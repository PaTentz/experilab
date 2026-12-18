shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_always;
// A cut that has left its blade and keeps going (ShotBody "cut"): a box one metre each way, bent into a crescent.
// x = along the cut, -z = where it flies. A white-hot lip in front, the colour behind it, torn off at the back.

instance uniform vec4 colour : source_color = vec4(1.0, 0.1, 0.08, 1.0);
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
	VERTEX.y *= sqrt(left) * (0.15 + 0.85 * sin(clamp(back * 1.6 + 0.12, 0.0, 1.0) * 3.14159)) ;
	VERTEX.z = -0.5 + back * (0.25 + 0.75 * left) + x * x * bend;
}

void fragment() {
	float back = at.z + 0.5;
	float streak = noise1(at.x * 60.0 + 3.0) * 0.6 + noise1(at.x * 170.0) * 0.4;
	if (back > 0.45 + streak * 0.75 - 0.1 * sin(TIME * 40.0 + at.x * 30.0)) {
		discard;
	}
	float lip = (1.0 - smoothstep(0.0, 0.22, back)) * (1.0 - smoothstep(0.04, 0.30, abs(at.y)));   // (only its very edge)
	ALBEDO = mix(colour.rgb * mix(0.9, 0.12, smoothstep(0.1, 0.9, back)), mix(colour.rgb, vec3(1.0), 0.75), lip) * mix(1.0, bright, lip);
}
