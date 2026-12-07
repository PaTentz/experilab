shader_type spatial;
// Lava that reads as "this hurts" at a glance, drawn in world space (patches line up, any
// size works, no textures). One material for every lava in the game; each surface sets
// its own `heat`:
//   0 .. <1  WARNING: a dark crust whose cracks glow and widen as heat rises, pulsing
//            faster near the end (MOLTO's tiles count up to 1 before they burn)
//   1        MOLTEN: bright, slowly churning lava with dark crust plates drifting on it
// Unshaded (it gives off its own light); colours over 1 bloom where glow is on.
// Tuned from the Lab's Look tab (Lava).
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

instance uniform float heat : hint_range(0.0, 1.0) = 1.0;
instance uniform float rim = 0.0;               // 1 = glow along the edge of this patch (MOLTO's tiles)

uniform float plate_size = 2.4;                 // metres across one crust plate
uniform float flow_speed = 0.35;                // how fast the molten lava churns
uniform float glow = 1.0;                       // overall brightness
uniform vec3 crust_color : source_color = vec3(0.13, 0.05, 0.07);
uniform vec3 hot_color : source_color = vec3(1.0, 0.32, 0.04);
uniform vec3 core_color : source_color = vec3(1.0, 0.82, 0.32);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash2(i).x;
	float b = hash2(i + vec2(1.0, 0.0)).x;
	float c = hash2(i + vec2(0.0, 1.0)).x;
	float d = hash2(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

// Distance to the nearest crack (the border between two crust plates), in plate units.
float crack_dist(vec2 x) {
	vec2 n = floor(x);
	vec2 f = fract(x);
	vec2 mg;
	vec2 mr;
	float md = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) * 0.8 + 0.1 - f;
			float d = dot(r, r);
			if (d < md) {
				md = d;
				mr = r;
				mg = g;
			}
		}
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) {
		for (int i = -2; i <= 2; i++) {
			vec2 g = mg + vec2(float(i), float(j));
			vec2 r = g + hash2(n + g) * 0.8 + 0.1 - f;
			if (dot(mr - r, mr - r) > 0.00001) {
				md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
			}
		}
	}
	return md;
}

void fragment() {
	vec2 p = wpos.xz / max(plate_size, 0.1);
	float far_fade = smoothstep(45.0, 110.0, length(wpos - CAMERA_POSITION_WORLD));   // fine detail fades with distance (no shimmer)
	float aa = fwidth(p.x) * 1.5;
	float t = TIME * flow_speed;
	vec3 col;
	if (heat < 0.999) {
		// Warning: crust, cracks opening. Pulse speeds up as it gets close.
		float h = clamp(heat, 0.0, 1.0);
		float pulse = 0.5 + 0.5 * sin(TIME * mix(5.0, 16.0, h));
		float w = mix(0.025, 0.2, h);
		float d = crack_dist(p);
		float crack = 1.0 - smoothstep(w, w + aa + 0.02, d);
		float grain = vnoise(p * 3.0);
		vec3 crust = crust_color * (0.75 + 0.5 * grain) + hot_color * 0.18 * h;
		vec3 seam = mix(hot_color, core_color, h * 0.6) * (0.9 + 0.9 * pulse) * glow * (1.0 + h);
		col = mix(crust, seam, crack);
		col += hot_color * glow * 0.35 * h * pulse;   // the whole patch warms up
	} else {
		// Molten: churning lava, crust plates riding on it.
		vec2 q = p * 0.55;
		float n = fbm(q + vec2(fbm(q + vec2(t, t * 0.6)), fbm(q - vec2(t * 0.7, t))) * 1.6);
		vec3 molten = mix(hot_color, core_color, smoothstep(0.45, 0.85, n)) * glow * mix(1.0, 1.7, n);
		vec2 drift = vec2(sin(t * 0.9 + p.y * 0.2), cos(t * 0.7 + p.x * 0.2)) * 0.12;
		float d = crack_dist(p * 0.8 + drift);
		float plate = smoothstep(0.16, 0.26 + aa, d + (n - 0.5) * 0.18);
		plate *= 1.0 - far_fade * 0.6;
		vec3 crust = crust_color * (1.1 + 0.6 * n) + hot_color * 0.1;
		col = mix(molten, crust, plate * 0.9);
	}
	// A glowing rim round the patch (each tile on its own; UV is 0..1 across a plane).
	if (rim > 0.0) {
		float e = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
		col += hot_color * glow * rim * (1.0 - smoothstep(0.0, 0.06, e)) * 1.5;
	}
	ALBEDO = col;
}
