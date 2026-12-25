// Written by tools/comic/writer from res://assets/shaders/player_coat.gdshader: don't change it here. (made from: 4bb3da10b08b0d0dfff74480bca67f22)
shader_type spatial;
render_mode ambient_light_disabled, cull_disabled;
varying vec3 at;
varying vec3 way;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/comic/yours/coat.gdshaderinc"
#include "res://assets/shaders/comic/yours/blood.gdshaderinc"
// In your own view (BodyLegs) it moves; left alone it hangs as it was made. All in his own space, metres, standing.
instance uniform vec3 blow = vec3(0.0);   // the wind on it, as you go: how far it's pushed at its ends (1 = as much as it hangs)
instance uniform vec3 leg = vec3(0.0, -1.0, 0.0);   // the way the thigh under it goes (a front flap lies on it)
instance uniform float ground = -1000.0;   // how high the floor is: it spreads on it
const float WAIST = 1.06;
vec3 turned(vec3 p, vec3 axis, float a) { return p * cos(a) + cross(axis, p) * sin(a) + axis * dot(axis, p) * (1.0 - cos(a)); }
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: what's in your hands, drawn in front of the world (WeaponModel.draw_in_front)

void vertex() {
	st_on = VERTEX;
	Z_CLIP_SCALE = in_front;
	at = VERTEX;
	float hang = max(WAIST - VERTEX.y, 0.0);
	vec3 p = VERTEX, n = NORMAL, axis = cross(vec3(0.0, -1.0, 0.0), leg);
	if (length(axis) > 0.001) {
		float a = atan(length(axis), -leg.y) * smoothstep(0.0, 0.16, hang);
		vec3 hip = vec3(sign(p.x) * 0.066, 0.985, 0.0);
		axis = normalize(axis);
		p = hip + turned(p - hip, axis, a);
		n = turned(n, axis, a);
	}
	float strong = length(blow);
	if (strong > 0.001) {
		vec3 to = normalize(vec3(0.0, -1.0, 0.0) + blow * smoothstep(0.0, 0.7, hang));
		p += (to - vec3(0.0, -1.0, 0.0)) * hang;
		float beat = TIME * 12.0 - hang * 8.0;   // (always as quick: a pace that goes with the wind throws the cloth about whenever the wind changes, more the longer the game runs)
		float far = hang * hang * min(strong, 1.5);
		p += vec3(sin(beat + UV.x * 19.0), 0.6 * sin(beat * 0.8 + UV.x * 31.0), 0.3 * sin(beat * 1.1 + UV.x * 23.0)) * 0.055 * far;
		n = normalize(n + blow * 0.2 * hang);
	}
	if (p.y < ground) {
		p.xz += normalize(p.xz + vec2(0.001)) * (ground - p.y) * 0.7;
		p.y = ground + 0.004 + 0.012 * (0.5 + 0.5 * sin(UV.x * 60.0 + UV.y * 20.0));
	}
	VERTEX = p;
	NORMAL = n;
	way = n;
}

void fragment() {
	if (torn(UV, COLOR.r) > 0.5) { discard; }
	float left, strokes;
	vec3 c = cloth(UV, COLOR, !FRONT_FACING || COLOR.b > 0.5, left, strokes);
	st_bloodied(c);
	st_strokes = strokes;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	put(ALBEDO, ROUGHNESS, c, left, abs(dot(NORMAL, VIEW)));
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
