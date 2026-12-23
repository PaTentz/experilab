shader_type spatial;
// Where a drop of blood landed (Blood): a flat piece laid on the floor or the wall. [0], [1] = its sides (m), [2] = when it came, how long it
// stays, which one it is; INSTANCE_CUSTOM = how big the drop was, how long its tail is, 1 = it runs down a wall. It never shines.
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;
#include "res://assets/shaders/noise2.gdshaderinc"

uniform float now = 0.0;
uniform float fade = 2.0;      // seconds it takes to go

varying vec2 at;               // metres from where it landed; y: the way it was going
varying flat vec4 is;          // its size, its tail, runs down, which one
varying flat float age;
varying flat float left_;

void vertex() {
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 mid = MODEL_MATRIX[3].xyz + a * VERTEX.x + b * VERTEX.y;
	vec3 to_eye = CAMERA_POSITION_WORLD - mid;
	mid += to_eye * 0.002;     // (never into what it lies on, however far)
	is = vec4(INSTANCE_CUSTOM.xyz, MODEL_MATRIX[2].z);
	at = vec2(VERTEX.x * length(a), VERTEX.y * length(b));
	if (is.z < 0.5) {
		at.y += is.y * 0.5;    // (0 = the drop's own middle, not the middle of drop and tail)
	} else {
		at.y = (0.5 - VERTEX.y) * length(b);   // (0 = where it starts running, then down)
	}
	age = now - MODEL_MATRIX[2].x;
	left_ = MODEL_MATRIX[2].y - age;
	if (left_ <= 0.0 || age < 0.0) {
		mid = vec3(0.0);
	}
	VERTEX = (VIEW_MATRIX * vec4(mid, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(cross(a, b), 0.0)).xyz);
}

void fragment() {
	float r = is.x;
	float d;
	if (is.z < 0.5) {
		float t = is.y > 0.001 ? clamp(at.y / is.y, 0.0, 1.0) : 0.0;
		d = length(at - vec2(0.0, t * is.y)) - r * mix(1.0, 0.22, t);
		for (int i = 0; i < 4; i++) {   // (what it threw off as it landed)
			vec2 o = vec2(hash(vec2(is.w, float(i))), hash(vec2(float(i) + 3.0, is.w)));
			vec2 spot = vec2(cos(o.x * 6.283), sin(o.x * 6.283)) * r * (1.15 + 0.4 * o.y);
			spot.y = abs(spot.y) * sign(is.y - 0.001) * 1.0 + (is.y > 0.001 ? is.y * o.y : spot.y);
			d = min(d, length(at - spot) - r * (0.10 + 0.16 * o.y));
		}
		d += (noise(at / r * 1.7 + is.w * 17.0) - 0.5) * r * 0.75 + (noise(at / r * 5.0 + is.w * 9.0) - 0.5) * r * 0.22;
	} else {
		float run = is.y * smoothstep(0.0, 1.0, 1.0 - exp(-age * 1.6));   // (down it runs, slower and slower)
		float x = at.x + (noise(vec2(at.y * 9.0, is.w * 7.0)) - 0.5) * r * 1.6;
		float wide = r * mix(0.45, 0.22, clamp(at.y / max(is.y, 0.01), 0.0, 1.0));
		d = max(abs(x) - wide, at.y - run);
		d = min(d, length(vec2(x, at.y - run)) - r * 0.42);   // (the drop at its end)
	}
	float edge = max(fwidth(d), 0.0005);
	float cover = 1.0 - smoothstep(-edge, edge, d);
	if (cover <= 0.003) {
		discard;
	}
	float thick = smoothstep(0.0, r * 0.45, -d);
	ALBEDO = COLOR.rgb * mix(0.62, 0.20, thick);   // (thin: dark red; thick: nearly black)
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = cover * mix(0.86, 0.97, thick) * clamp(left_ / fade, 0.0, 1.0);
}
