// Written by tools/comic/writer from res://assets/shaders/hook_chain.gdshader: don't change it here. (made from: 2badedcbdad408618b9521aeac365a6c)
shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/kind.gdshaderinc"
#include "res://assets/shaders/pixels.gdshaderinc"
// The hook's chain (hook_gear.gd): every link is placed here, on the graphics card, from the launcher to the claw.
// Links are small at your end and bigger further off, so the chain reads from far without hiding the fight. They belong
// to the claw's end: as you're pulled in, they run into the launcher.
// The link's own mesh lies along Z and the next one starts 1 m on; vertex colour red = its worn edges.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 from;                 // the launcher's mouth
uniform vec3 to;                   // the claw's ring
uniform vec3 across = vec3(1.0, 0.0, 0.0);
uniform float near_pitch = 0.05;   // how long a link is at your end, metres
uniform float grow = 0.012;        // ...and how much longer for each metre further off
uniform float whip = 0.0;          // flying out: a loose spiral, metres wide
uniform float twang = 0.0;         // it just snapped tight
uniform float shiver = 0.0;        // under pull
uniform float sag = 0.0;           // slack, metres
uniform float clock = 0.0;
uniform float in_front = 1.0;      // how it's drawn at the launcher (WeaponModel.draw_in_front); from a few metres off it's in the world like anything else
uniform vec4 colour : source_color = vec4(0.3, 0.3, 0.33, 1.0);
uniform vec4 colour_b : source_color = vec4(0.2, 0.145, 0.12, 1.0);
uniform vec4 worn : source_color = vec4(0.72, 0.7, 0.67, 1.0);
uniform float sheen = 0.3;        // a little light of its own on the worn edges, so it shows in the dark

varying vec3 at;
varying flat float st_odd;

vec3 point(float d, float len, vec3 axis, vec3 up) {
	float t = clamp(d / len, 0.0, 1.0);
	float env = sin(PI * t);
	vec3 p = from + axis * d;
	float turn = t * TAU * 3.0 - clock * 34.0;
	p += (across * sin(turn) + up * cos(turn)) * whip * env;
	p += across * twang * env * sin(3.0 * PI * t + clock * 60.0);
	p += up * shiver * env * sin(clock * 95.0 + t * 40.0);
	p.y -= sag * 4.0 * t * (1.0 - t);
	return p;
}

void vertex() {
	vec3 line = to - from;
	float len = max(length(line), 0.001);
	vec3 axis = line / len;
	vec3 up = cross(axis, across);
	float k = near_pitch / grow;
	float far_end = (len + k) * pow(1.0 - grow, float(INSTANCE_ID)) - k;
	float pitch = near_pitch + grow * far_end;
	float near_end = far_end - pitch;
	vec3 a = point(near_end, len, axis, up);
	vec3 b = point(far_end, len, axis, up);
	vec3 z = normalize(b - a);
	vec3 x = normalize(across - z * dot(across, z));
	vec3 y = cross(z, x);
	float roll = float(INSTANCE_ID % 2) * PI * 0.5 + 0.6;
	vec3 x2 = x * cos(roll) + y * sin(roll);
	vec3 y2 = y * cos(roll) - x * sin(roll);
	float s = far_end > pitch * 0.5 ? pitch : 0.0;   // (inside the launcher: gone)
	Z_CLIP_SCALE = mix(in_front, 1.0, smoothstep(0.3, 2.5, far_end));
	st_odd = float(INSTANCE_ID % 2);
	at = VERTEX + vec3(float(INSTANCE_ID) * 0.37, 0.0, 0.0);
	VERTEX = (a + b) * 0.5 + (x2 * VERTEX.x + y2 * VERTEX.y + z * VERTEX.z) * s;
	NORMAL = normalize(x2 * NORMAL.x + y2 * NORMAL.y + z * NORMAL.z);
}

void fragment() {
	float g = texture(stone, at.xz * 0.55).g;
	float h = texture(stone, at.zy * 1.7 + 0.3).g;
	float bare = smoothstep(0.4, 0.75, COLOR.r * 0.8 + (g - 0.5) * 0.9 + (h - 0.5) * 0.4);
	ALBEDO = st_odd > 0.5 ? vec3(0.37, 0.385, 0.42) : vec3(0.165, 0.175, 0.21);
	
	ROUGHNESS = st_odd > 0.5 ? 0.527 : 0.511;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * sheen * 0.8;
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(st_true, LIGHT), 0.0) / PI;
}
