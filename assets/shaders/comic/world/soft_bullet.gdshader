// Written by tools/comic/writer from res://assets/shaders/soft_bullet.gdshader: don't change it here. (made from: 2b9e3cb50f797309385b7395d47f844e)
shader_type spatial;
// A soft line of light on the unit box Fx stretches from a shot's tail to its front (-z): bright along
// the middle, fading to nothing at its sides and towards its tail, from any side you look at it. How
// near each pixel's line of sight passes to the middle line decides how bright it is. Fx.soft_line
// makes its materials; the Lab's Soft or sharp flashes sets softness, core and glow.
render_mode unshaded, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform float softness : hint_range(0.0, 1.0) = 0.8; // how much of its thickness is the fade
uniform float core : hint_range(0.0, 1.0) = 0.6;     // how white the middle is
uniform float glow = 1.0;                            // extra brightness (the bloom picks it up)
uniform float tail : hint_range(0.0, 1.0) = 0.5;     // how much it fades towards its back end
uniform vec3 middle : source_color = vec3(1.0);     // the colour of its hot middle (core says how much)
uniform float front_w : hint_range(0.0, 1.0) = 1.0; // how thick its front end is, of its full thickness (the box is as thick as the thicker end)
uniform float back_w : hint_range(0.0, 1.0) = 1.0;  // the same for its back end
// A trail that hangs where the shot went (StreakDef trail_stays / trail_fade_time): each spot fades from when the
// bullet passed it. hang_t: seconds since the shot; the box runs from where it was fired (+z end) forward.
instance uniform float hang_t = 0.0;
instance uniform float hang_speed = 0.0;   // 0 = it doesn't hang
instance uniform float hang_stays = 0.0;
instance uniform float hang_fade = 0.0;

instance uniform float st_left : instance_index(8) = 1.0;
instance uniform float st_line : instance_index(14) = 1.0;   // how thick the black round it is
varying vec3 at;             // this spot and the eye, in metres, along the line's own axes
varying vec3 eye;
varying flat float r_out;    // its radius with the soft part
varying flat float half_len;

void vertex() {
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	r_out = 0.5 * s.x * (1.0 + 1.2 * softness);   // (softer looks thinner: it starts wider)
	half_len = 0.5 * s.z;
	at = sign(VERTEX) * vec3(r_out, r_out, half_len);
	VERTEX = at / max(s, vec3(1e-6));
	eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * s;
}

void fragment() {
	// The nearest the line of sight comes to the middle line (a stretch of the z axis).
	vec3 way = normalize(at - eye);
	float e = max(half_len - r_out, 0.0);
	float flat2 = max(dot(way.xy, way.xy), 1e-6);
	float z = clamp(eye.z - way.z * dot(eye.xy, way.xy) / flat2, -e, e);
	if (pixel_look) {
		float cell = max(r_out * 0.7, 0.02);
		z = e > cell ? clamp((floor(z / cell) + 0.5) * cell, -e, e) : z;
	}
	vec3 to_mid = vec3(0.0, 0.0, z) - eye;
	float d = length(to_mid - way * dot(to_mid, way));
	float front = e > 1e-4 ? 0.5 - 0.5 * z / e : 1.0;   // 1 at its front end, 0 at its back
	float shape = mix(back_w, front_w, front) / max(max(back_w, front_w), 1e-3);
	float x = clamp(1.0 - d / max(r_out * shape, 1e-6), 0.0, 1.0);
	float a = smoothstep(0.0, max(softness, 0.02), x);
	a *= mix(1.0, smoothstep(0.0, 1.0, 0.5 - 0.5 * z / max(e, 1e-4)), tail * step(1e-3, e));
	if (hang_speed > 0.0) {
		float age = hang_t - (half_len - z) / hang_speed;
		a *= hang_fade > 1e-4 ? 1.0 - clamp((age - hang_stays) / hang_fade, 0.0, 1.0) : step(age, hang_stays);
	}
	if (pixel_look) {
		a = floor(a * 3.0 + 0.6) / 3.0;
		x = floor(x * 4.0 + 0.5) / 4.0;
	}
	ALBEDO = mix(color.rgb, middle, core * smoothstep(0.45, 0.95, x)) * (1.0 + glow * smoothstep(0.1, 1.0, x));
	
	{
		float st_f = clamp(st_left * mix(1.0, smoothstep(0.0, 1.0, 0.5 - 0.5 * z / max(e, 1e-4)), tail * step(1e-3, e)), 0.0, 1.0);
		if (hang_speed > 0.0) {
			float age = hang_t - (half_len - z) / hang_speed;
			st_f *= hang_fade > 1e-4 ? 1.0 - clamp((age - hang_stays) / hang_fade, 0.0, 1.0) : step(age, hang_stays);
		}
		float st_top = 0.72 * sqrt(st_f) * mix(0.22, 1.0, smoothstep(0.6, 6.0, length(to_mid)));
		float st_x = x - 1.0 + st_top;   // (thin where it leaves the gun: a white balloon there hid him)
		float st_k = min(clamp(fwidth(x), 0.004, 0.3), st_top * 0.12);   // (a very small one: never black all through)
		vec3 st_mid = mix(vec3(1.0, 0.70, 0.18), color.rgb, 0.35);
		ALBEDO = mix(vec3(0.0016, 0.0012, 0.0022), st_mid, smoothstep(st_k * 2.2, st_k * 3.2, st_x));
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.97, 0.88), smoothstep(0.24 - st_k, 0.24 + st_k, st_x));
		ALPHA = smoothstep(0.0, st_k, st_x + min(st_k * 2.2 * (st_line - 1.0), 0.97 - st_top)) * step(0.02, st_f);   // (thicker: outward, the streak itself stays)
	}

}
