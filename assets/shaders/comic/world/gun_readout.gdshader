// Written by tools/comic/writer from res://assets/shaders/gun_readout.gdshader: don't change it here. (made from: 59195924bea017bceb359888c68f4484)
shader_type spatial;
render_mode unshaded;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// The little screen on the hand cannon's back: how many rounds are left, in old glowing digits, with a row of
// marks under them (below 0, when the game has no ammo: its pulse, a line that leaps with each shot, the marks its
// heat). It flickers when a shot leaves and turns over to `low` when there's little left.

uniform vec4 ink : source_color = vec4(1.0, 0.36, 0.12, 1.0);
uniform vec4 low : source_color = vec4(1.0, 0.06, 0.03, 1.0);
uniform vec4 glass : source_color = vec4(0.035, 0.012, 0.010, 1.0);
uniform float glow : hint_range(0.0, 20.0) = 2.6;
instance uniform float number = 12.0;
instance uniform float share = 1.0;   // how much of a full drum that is
instance uniform float heat = 0.0;

float bar(vec2 p, vec2 at, vec2 size) {   // (a stroke with cut ends)
	vec2 q = abs(p - at);
	float along = size.x > size.y ? q.x + q.y * 0.9 - size.x : q.y + q.x * 0.9 - size.y;
	float across = size.x > size.y ? q.y - size.y : q.x - size.x;
	return 1.0 - smoothstep(-0.012, 0.012, max(along, across));
}

float digit(vec2 p, int n) {   // p: -0.5..0.5 across, -1..1 up
	int on[10] = int[](119, 36, 93, 109, 46, 107, 123, 37, 127, 111);   // top 1, left up 2, right up 4, middle 8, left down 16, right down 32, bottom 64
	int s = on[clamp(n, 0, 9)];
	float d = 0.0;
	vec2 h = vec2(0.36, 0.085);
	vec2 v = vec2(0.085, 0.36);
	float b[7] = float[](bar(p, vec2(0.0, 0.82), h), bar(p, vec2(-0.40, 0.42), v), bar(p, vec2(0.40, 0.42), v), bar(p, vec2(0.0, 0.0), h), bar(p, vec2(-0.40, -0.42), v), bar(p, vec2(0.40, -0.42), v), bar(p, vec2(0.0, -0.82), h));
	for (int i = 0; i < 7; i++) {
		d = max(d, b[i] * ((s >> i & 1) == 1 ? 1.0 : 0.05));
	}
	return d;
}

instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	Z_CLIP_SCALE = in_front;
}

void fragment() {
	vec2 uv = pixel_look ? pixel_middle2(UV, vec2(43.0, 36.0)) : UV;
	vec2 p = vec2(uv.x * 2.0 - 1.0, 1.0 - uv.y * 2.0);
	
	int n = int(clamp(number + 0.5, 0.0, 99.0));
	vec2 q = (p - vec2(0.0, 0.16)) / vec2(0.62, 0.66);
	float d = digit((q - vec2(0.62, 0.0)) / vec2(1.02, 1.0), n % 10);
	d = max(d, digit((q + vec2(0.62, 0.0)) / vec2(1.02, 1.0), n / 10));
	bool pulse = number < -0.5;
	if (pulse) {
		float x = p.x * 0.5 + 0.5;
		float at = fract(x - TIME * 0.55);   // (runs across, with a beat in it)
		float beat = smoothstep(0.0, 0.05, at) * smoothstep(0.16, 0.05, at) - 0.6 * smoothstep(0.12, 0.17, at) * smoothstep(0.25, 0.17, at);
		float y = 0.16 + beat * 0.34 + (abs(fract(x * 3.5 - TIME * 3.0) * 2.0 - 1.0) - 0.5) * 1.1 * min(heat, 1.0);
		d = (1.0 - smoothstep(0.045, 0.10, abs(p.y - y) / (1.6 + 2.5 * abs(beat) + 3.0 * min(heat, 1.0)))) * step(abs(p.x), 0.84);
	}
	float tick = floor((p.x + 0.84) / 1.68 * 12.0);
	float in_tick = step(pixel_look ? 0.34 : 0.16, fract((p.x + 0.84) / 1.68 * 12.0)) * step(abs(p.x), 0.84) * step(abs(p.y + 0.78), 0.075);
	d = max(d, in_tick * (tick < share * 12.0 - 0.01 ? 0.8 : 0.07));
	
	vec3 c = mix(low.rgb * (0.75 + 0.25 * sin(TIME * 9.0)), ink.rgb, pulse ? 1.0 : smoothstep(0.17, 0.26, share));
	float edge = smoothstep(1.0, 0.93, max(abs(p.x), abs(p.y)));
	ALBEDO = mix(vec3(0.0012), mix(c, vec3(1.0, 0.42, 0.06), 0.6) * (tick >= 0.0 && p.y < -0.6 ? 0.55 : 1.0), smoothstep(0.35, 0.60, d) * step(0.01, edge));
	ROUGHNESS = KIND_SHINES;
	NORMAL = kind_said(KIND_YOU, normalize(NORMAL));
	
}
