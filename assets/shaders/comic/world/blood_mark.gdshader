// Written by tools/comic/writer from res://assets/shaders/blood_mark.gdshader: don't change it here. (made from: fca5df1566dcb7d838f365336dbfb3bc)
shader_type spatial;
// Where a drop of blood landed (Blood): a flat piece laid on the floor or the wall. [0], [1] = its sides (m), [2] = when it came, how long it
// stays, which one it is; INSTANCE_CUSTOM = how big the drop was, how long its tail is, 1 = it runs down a wall. It never shines.
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, specular_disabled, unshaded, shadows_disabled;
#include "res://assets/shaders/noise2.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"

#include "res://assets/shaders/comic/blood_paint.gdshaderinc"
uniform float now = 0.0;
uniform float fade = 2.0;      // seconds it takes to go
uniform bool whole_try_ones = true;      // those that stay till the try is over: seen or not (Blood.show_whole_try)
uniform vec4 sinking_from = vec4(0.0);   // a whole floor goes down with those on it (Blood.floor_goes): where the middle of its top was, how far round it goes...
uniform float sunk = 0.0;                // ...and how far down it is (m)
const float WHOLE_TRY = 3600.0;          // (seconds: one that stays longer is one of those)
const float PIXELS = 12.0;     // (the pixel look: that many a metre, as on the floors and walls painted for it, and in line with them)

varying vec2 at;               // metres from where it landed; y: the way it was going
varying flat vec4 is;          // its size, its tail, runs down, which one
varying flat float age;
varying flat float left_;
varying vec2 on_grid;          // (the pixel look: where this is on what it lies on, in pixels, the same count for all of it)
varying flat vec2 own_pixel;   // the one it landed in
varying flat mat2 to_own;      // from there to `at`

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec2 size = vec2(length(a), length(b));
	is = vec4(INSTANCE_CUSTOM.xyz, MODEL_MATRIX[2].z);
	if (pixel_look) {   // (a small one fills a pixel too, so it needs more room)
		is.x *= is.z < 0.5 ? 1.85 : 1.0;
		size += 2.0 * (is.z < 0.5 ? is.x * 0.5 + 0.09 : 0.09);
	}
	vec3 mid = MODEL_MATRIX[3].xyz + a * VERTEX.x + b * VERTEX.y;
	if (pixel_look && length(a) * length(b) > 0.0) {   // (none: a mark that's gone)
		mid = MODEL_MATRIX[3].xyz + normalize(a) * VERTEX.x * size.x + normalize(b) * VERTEX.y * size.y;
		vec3 n = normalize(cross(a, b));
		vec3 across = abs(n.y) > 0.6 ? vec3(1.0, 0.0, 0.0) : normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 along = abs(n.y) > 0.6 ? vec3(0.0, 0.0, 1.0) : normalize(cross(n, across));
		on_grid = vec2(dot(mid, across), dot(mid, along)) * PIXELS;
		vec3 middle = MODEL_MATRIX[3].xyz + normalize(b) * (is.z < 0.5 ? -is.y * 0.5 : length(b) * 0.5);
		own_pixel = floor(vec2(dot(middle, across), dot(middle, along)) * PIXELS);
		to_own = mat2(vec2(dot(across, normalize(a)), dot(across, normalize(b))), vec2(dot(along, normalize(a)), dot(along, normalize(b)))) / PIXELS;
	}
	vec3 lies = MODEL_MATRIX[3].xyz - sinking_from.xyz;
	if (sunk > 0.0 && length(lies.xz) < sinking_from.w && abs(lies.y) < 0.3 && abs(cross(a, b).y) > 0.6 * length(cross(a, b))) {
		mid.y -= sunk;
	}
	vec3 to_eye = CAMERA_POSITION_WORLD - mid;
	mid += to_eye * 0.002;     // (never into what it lies on, however far)
	at = VERTEX.xy * size;
	if (is.z < 0.5) {
		at.y += is.y * 0.5;    // (0 = the drop's own middle, not the middle of drop and tail)
	} else {
		at.y = 0.5 * length(b) - at.y;   // (0 = where it starts running, then down)
	}
	age = now - MODEL_MATRIX[2].x;
	left_ = MODEL_MATRIX[2].y - age;
	if (left_ <= 0.0 || age < 0.0 || (!whole_try_ones && MODEL_MATRIX[2].y > WHOLE_TRY)) {
		mid = vec3(0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(mid, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(cross(a, b), 0.0)).xyz);
}

void fragment() {
	float r = is.x;
	float d;
	vec2 spot_at = at;
	if (pixel_look) {   // (the middle of its pixel)
		vec2 off = to_own * (floor(on_grid) + 0.5 - on_grid);
		spot_at += is.z < 0.5 ? off : vec2(off.x, -off.y);
	}
	if (is.z < 0.5) {
		float t = is.y > 0.001 ? clamp(spot_at.y / is.y, 0.0, 1.0) : 0.0;
		d = length(spot_at - vec2(0.0, t * is.y)) - r * mix(1.0, 0.22, t);
		for (int i = 0; i < 4; i++) {   // (what it threw off as it landed)
			vec2 o = vec2(hash(vec2(is.w, float(i))), hash(vec2(float(i) + 3.0, is.w)));
			vec2 spot = vec2(cos(o.x * 6.283), sin(o.x * 6.283)) * r * (1.15 + 0.4 * o.y);
			spot.y = abs(spot.y) * sign(is.y - 0.001) * 1.0 + (is.y > 0.001 ? is.y * o.y : spot.y);
			d = min(d, length(spot_at - spot) - r * (0.10 + 0.16 * o.y));
		}
		d += (noise(spot_at / r * 1.7 + is.w * 17.0) - 0.5) * r * 0.75 + (noise(spot_at / r * 5.0 + is.w * 9.0) - 0.5) * r * 0.22;
	} else {
		float run = is.y * smoothstep(0.0, 1.0, 1.0 - exp(-age * 1.6));   // (down it runs, slower and slower)
		float x = spot_at.x + (noise(vec2(spot_at.y * 9.0, is.w * 7.0)) - 0.5) * r * 1.6;
		float wide = r * mix(0.45, 0.22, clamp(spot_at.y / max(is.y, 0.01), 0.0, 1.0));
		d = max(abs(x) - wide, spot_at.y - run);
		d = min(d, length(vec2(x, spot_at.y - run)) - r * 0.42);   // (the drop at its end)
		if (pixel_look) {   // (one pixel wide)
			d = floor(on_grid.x) == own_pixel.x && spot_at.y > -0.5 / PIXELS && spot_at.y < run ? -1.0 : 1.0;
		}
	}
	float edge = max(fwidth(d), 0.0005);
	float cover = 1.0 - smoothstep(-edge, edge, d);
	if (cover <= 0.003 && !pixel_look) {
		discard;
	}
	float thick = smoothstep(0.0, r * 0.45, -d);
	if (pixel_look) {   // (two shades, no soft edge; what's smaller than a pixel fills one)
		if (d > 0.35 / PIXELS && floor(on_grid) != own_pixel) {
			discard;
		}
		cover = 1.0;
		thick = step(d, -0.35 / PIXELS);
	}
	ALBEDO = st_paint(COLOR.rgb) * mix(0.15, 0.82, smoothstep(0.10, 0.16, thick)) * (thick > 0.72 ? 0.62 : 1.0);   // (thin: dark red; thick: nearly black)
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = cover * 1.0 * clamp(left_ / fade, 0.0, 1.0);
}
