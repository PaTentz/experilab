shader_type spatial;
// A sack of cloth with something in it (Potluck; the mesh and its drawing: tools/bodies/potluck_sack.js). UV says where on the cloth a spot is: round it, and down it.
// The sheet is drawn twice, fat above and thin below: red = ink, green = where it's soaked, blue = how light the paint is. On top of that the cloth gives: it is pushed
// in where you hit it, pushed out by what's in it (press), pulled to a point by the knife, torn, sucked in, and pressed flat where it lies. COLOR.a says cloth or rope.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D press : filter_linear_mipmap, repeat_disable;   // a hand, a face, another hand: red = ink, green = inside of it, blue = how far out the cloth is
uniform vec3 low[8] : source_color;    // each material's paint in the dark places: cloth, rope, soaked cloth, the hole's rim
uniform vec3 base[8] : source_color;   // its own colour
uniform vec3 high[8] : source_color;   // where it catches the light
uniform vec3 inside : source_color = vec3(0.045, 0.012, 0.016);   // what you see through a hole
uniform float metres = 3.877;          // the whole sheet is this long down the cloth
uniform float hole_size = 0.115;
instance uniform vec3 cloth = vec3(0.0);   // 1 = fat, 0 = empty; how far it flaps in the air (metres); how far it sucks itself in and stands up (0..1)
instance uniform vec3 sway = vec3(0.0);    // metres its top hangs over to one side; y: how much it's pressed down flat and wide
instance uniform vec4 dent = vec4(0.0, 0.5, 0.0, 0.4);    // where you hit it (round, down), how deep and how wide (metres)
instance uniform vec4 poke = vec4(0.0, 0.5, 0.0, 0.0);    // where the knife pushes, how far out, how far its hole is open
instance uniform vec4 pushes = vec4(0.0);   // where something presses out, how far, and what: which picture + how it's turned
instance uniform vec2 lies = vec2(0.0);    // 1 = it lies on its side; how high the floor is (the world's metres)
instance uniform vec4 holes_a = vec4(-1.0);   // where it's torn: round it (in 200ths) + down it (0..1); -1 = no hole
instance uniform vec4 holes_b = vec4(-1.0);
instance uniform float burn = 0.0;     // (these as in drawn_body.gdshader)
instance uniform vec4 over : source_color = vec4(0.0);
instance uniform float floor_y = -100000.0;
varying vec2 on;
varying float round_it;   // how long once round it is there, metres
varying float world_y;

const float PRESS_WIDE = 1.30;   // metres a picture of `press` is wide on the cloth
const float POINT_WIDE = 0.24;   // how wide the point is that the knife pulls (metres)
const float OPENS = 0.85;        // nearer to your eyes than this (metres) the cloth is open: you run right through it, and see where you're going

// From `to` to the spot p, in metres over the cloth.
vec2 away(vec2 p, vec2 to, float g) { return vec2((fract(p.x - to.x + 0.5) - 0.5) * g, (p.y - to.y) * metres); }

// What presses out at the spot p (nothing: 0).
vec3 pressed(vec2 p, float g) {
	if (pushes.z <= 0.001) { return vec3(0.0); }
	vec2 q = away(p, pushes.xy, g) / PRESS_WIDE;
	float a = (fract(pushes.w) - 0.5) * TAU;
	q = vec2(q.x * cos(a) + q.y * sin(a), q.y * cos(a) - q.x * sin(a)) + 0.5;
	if (q.x < 0.01 || q.y < 0.01 || q.x > 0.99 || q.y > 0.99) { return vec3(0.0); }
	return textureLod(press, vec2((q.x + floor(pushes.w)) / 3.0, q.y), 0.0).rgb;
}

// How far the cloth is pushed out there, metres.
float out_there(vec2 p, float g) {
	vec2 q = away(p, dent.xy, g);
	float r = dot(q, q) / (dent.w * dent.w);
	return dent.z * (0.42 * exp(-r * 0.30) - 1.42 * exp(-r)) + pushes.z * pressed(p, g).b;
}

void vertex() {
	on = UV;
	round_it = TAU * max(length(VERTEX.xz), 0.13);
	if (COLOR.a < 0.05) {
		float g = round_it, h = 0.05;
		vec2 dx = vec2(h / g, 0.0), dy = vec2(0.0, h / metres);
		vec3 n = NORMAL, side = normalize(cross(n, vec3(0.001, 1.0, 0.0))), down = cross(n, side);
		float o = out_there(UV, g);
		VERTEX += n * o;
		NORMAL = normalize(n - side * (out_there(UV + dx, g) - o) / h - down * (out_there(UV + dy, g) - o) / h);
		VERTEX += n * cloth.y * (0.6 * sin(dot(VERTEX, vec3(3.1, 4.3, 2.7)) - TIME * 23.0) + 0.4 * sin(dot(VERTEX, vec3(-5.0, 2.1, 6.3)) + TIME * 31.0));
	}
	VERTEX *= vec3(1.0, 1.0 + 0.24 * cloth.z, 1.0);
	VERTEX.xz *= 1.0 - 0.50 * cloth.z * smoothstep(0.0, 0.7, VERTEX.y);
	if (COLOR.a < 0.05) {
		vec2 q = away(UV, poke.xy, round_it);
		float a = poke.x * TAU, r = length(q), near = exp(-max(r - 0.05, 0.0) / POINT_WIDE);
		vec3 side = normalize(cross(NORMAL, vec3(0.001, 1.0, 0.0))), down = cross(NORMAL, side);
		VERTEX += vec3(sin(a), 0.0, -cos(a)) * poke.z * near;
		NORMAL = normalize(NORMAL + (side * q.x + down * q.y) / max(r, 0.02) * min(poke.z * 4.0, 2.0) * near * step(0.03, r));
	}
	float up = max(VERTEX.y, 0.0) * 0.5;
	VERTEX.xz += sway.xz * up * up;
	VERTEX *= vec3(1.0 + sway.y * 0.55, 1.0 - sway.y, 1.0 + sway.y * 0.55);
	if (lies.x > 0.0) {   // (heavy: flat where it's on the floor, and wider there)
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec2 mid = (MODEL_MATRIX * vec4(0.0, 0.75, 0.0, 1.0)).xz;
		float h = w.y - lies.y, over_it = 0.5 * (h + sqrt(h * h + 0.03));
		w.xz += (w.xz - mid) * lies.x * (0.06 + 0.55 * (over_it - h));
		w.y = lies.y + mix(h, over_it * 0.80, lies.x);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
	st_on = VERTEX;
	st_out = NORMAL;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

// How far in from the edge of a hole this spot is, metres.
float torn(float where, vec2 p, float g, float open) {
	if (where < 0.0) { return -1.0; }
	vec2 q = away(p, vec2(floor(where) / 200.0, fract(where)), g);
	float a = atan(q.y, q.x), s = where * 1.7;
	return hole_size * open * (1.0 + 0.30 * sin(a * 2.0 + s) + 0.20 * sin(a * 5.0 + s * 3.0) + 0.16 * sin(a * 9.0 + s)) - length(q);
}

void fragment() {
	float eye = length(VERTEX) - OPENS - 0.16 * comic_noise(on * vec2(23.0, 17.0));
	if (world_y < floor_y || eye < 0.0 || (!FRONT_FACING && length(VERTEX) < 2.4)) { discard; }
	bool rope = COLOR.a > 0.05;
	vec2 dx = dFdx(UV), dy = dFdy(UV);
	vec4 s = mix(textureGrad(sheet, vec2(on.x, on.y * 0.5 + 0.5), dx * vec2(1.0, 0.5), dy * vec2(1.0, 0.5)), textureGrad(sheet, vec2(on.x, on.y * 0.5), dx * vec2(1.0, 0.5), dy * vec2(1.0, 0.5)), smoothstep(0.15, 0.75, cloth.x));
	int i = rope ? 1 : 0;
	float ink = s.r, tone = s.b, soaked = rope ? 0.0 : s.g;
	float hole = -1.0;
	vec3 n = NORMAL;
	if (!rope) {
		float g = round_it;
		if (pushes.z > 0.001) {   // (the light falls on what's pressed out, and it throws a shadow down on the cloth)
			vec3 p = pressed(on, g);
			float strong = smoothstep(0.03, 0.12, pushes.z), in_it = smoothstep(0.45, 0.55, p.g);
			tone = mix(tone - 0.30 * strong * smoothstep(0.24, 0.40, p.b), mix(tone, 0.52 + 0.30 * smoothstep(0.55, 0.80, p.g), strong), in_it);
			ink = max(ink * (1.0 - in_it * strong), p.r * strong + 0.0001);
		}
		for (int k = 0; k < 4; k++) { hole = max(hole, max(torn(holes_a[k], on, g, 1.0), torn(holes_b[k], on, g, 1.0))); }
		for (int k = 0; k < 8; k++) {   // (blood runs down from each)
			float at = k < 4 ? holes_a[k] : holes_b[k - 4];
			if (at < 0.0) { continue; }
			vec2 d = away(on, vec2(floor(at) / 200.0, fract(at)), g);
			for (int j = 0; j < 3; j++) {
				float x = (float(j) - 1.0) * 0.065 + 0.02 * sin(at * 9.0 + float(j)), l = 0.28 + 0.42 * comic_h(vec2(floor(at), float(j)));
				float t = clamp(d.y / l, 0.0, 1.0), w = mix(0.050, 0.020, smoothstep(0.0, 0.4, t)) + 0.012 * step(0.98, t);
				soaked = max(soaked, 0.5 + (w - length(vec2(d.x - x - 0.012 * sin(d.y * 14.0 + at), d.y - t * l))) / 0.028);
			}
		}
		vec2 q = away(on, poke.xy, g);
		float r = length(q), pulled = smoothstep(0.05, 0.75, poke.z) * (1.0 - poke.w);
		if (pulled > 0.0 && r > 0.001) {   // (tight round the point of the knife: it goes pale there, blood, holes and all, and folds run out from it)
			float a = atan(q.y, q.x) / TAU * 9.0 + 0.25 * sin(atan(q.y, q.x) * 2.0 + poke.x * 40.0), d = abs(fract(a) - 0.5) / 9.0 * TAU * r, far = pulled * (0.55 + 0.45 * comic_h(vec2(floor(a), 3.0)));
			float pale = pulled * (0.28 + 0.34 * abs(fract(a) - 0.5) * 2.0 * (0.6 + 0.8 * comic_h(vec2(floor(a), 5.0)))) - r;
			float in_it = smoothstep(-0.02, 0.05, pale);
			tone = max(tone, 0.5 + pale * 6.0);
			ink = max(ink * (1.0 - in_it), 0.5 + (0.030 * (1.0 - r / far) - d) / 0.028);
			soaked *= 1.0 - in_it;
			hole = mix(hole, -1.0, in_it);
		}
		hole = max(hole, poke.w > 0.01 ? 0.085 * poke.w - r : -1.0);
	}
	float wet = max(fwidth(soaked) * 0.7, 0.01);
	vec3 c = comic_tone(low[i], base[i], high[i], tone);
	c = mix(c, comic_tone(low[2], base[2], high[2], tone * 0.8 + 0.12), smoothstep(0.5 - wet, 0.5 + wet, soaked));
	float ks = clamp(fwidth(ink) * 0.7, 0.01, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, ink);
	float kh = max(fwidth(hole), 0.0008), rim = 0.026;
	if (hole > -rim - kh) {
		c = mix(mix(base[3], low[3], smoothstep(-rim * 0.45 - kh, -rim * 0.45 + kh, hole)), inside, smoothstep(-kh, kh, hole));
		left = mix(1.0, left, smoothstep(-rim + kh, -rim - kh, hole)) * (1.0 - smoothstep(-0.007 - kh, -0.007 + kh, hole) * (1.0 - smoothstep(0.012 - kh, 0.012 + kh, hole)));
	}
	left *= smoothstep(0.0, 0.03, eye);   // (the edge of the opening)
	st_wounded(c, left);
	c = mix(c, mix(over.rgb, vec3(1.0), burn), max(over.a, burn));
	left = mix(left, 1.0, burn * smoothstep(14.0, 30.0, -VERTEX.z));
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	float row = on.y * metres / 0.030 + 0.5 * comic_noise(on * vec2(24.0, 9.0));   // (the strokes the light breaks up in: across the cloth)
	st_strokes = 0.5 + (abs(fract(row) - 0.5) * 2.0 - 0.5) * (0.35 + 0.65 * comic_h(vec2(floor(row), 9.0))) + (comic_h(vec2(floor(row), 7.0)) - 0.5) * 0.45;
	vec3 a;
	float r;
	comic_paint(c, left, a, r);
	ALBEDO = a * red * (1.0 - 0.85 * burn);
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * left * max(0.05, max(burn * 0.75, over.a * 0.70));
	st_true = normalize(FRONT_FACING ? n : -n);
	NORMAL = kind_said(KIND_ENEMY, st_true);   // (whose it is: kind.gdshaderinc)
}
