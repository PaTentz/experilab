shader_type spatial;
// Long torn strips of a body's hide (HideStrips). The picture has five side by side: above their outside, below their raw inside, see-through where there's
// no hide (tools/painted/strips.js). Each is bent along its own cord of eight points.
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/shaders/painted/painted.gdshaderinc"
#include "res://assets/shaders/painted/burning_red.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 points[40];         // eight a strip, from the middle of the mesh
uniform vec3 kinds[5];           // each strip: how wide it is (metres), which one of the picture, and if it hangs on its body (1) or came off (0)
uniform vec3 aside = vec3(1.0, 0.0, 0.0);   // to its body's side: their flat side looks back
uniform float red = 0.0;         // it burns red with its body...
uniform vec3 red_colour = vec3(1.0, 0.0, 0.0);   // ... in this colour
uniform vec4 glow : source_color = vec4(0.0);   // any other light that lies over its body (a hit's flash, light blue: open)
varying flat float column;
varying flat float hangs;

void vertex() {
	int s = int(UV2.x + 0.5);
	column = kinds[s].y;
	hangs = kinds[s].z;
	float f = UV.y * 7.0;
	int i = min(int(f), 6);
	float t = f - float(i);
	vec3 b = points[s * 8 + i], c = points[s * 8 + i + 1];
	vec3 a = i > 0 ? points[s * 8 + i - 1] : 2.0 * b - c;
	vec3 d = i < 6 ? points[s * 8 + i + 2] : 2.0 * c - b;
	vec3 at = 0.5 * (2.0 * b + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t);
	vec3 way = 0.5 * ((c - a) + 2.0 * (2.0 * a - 5.0 * b + 4.0 * c - d) * t + 3.0 * (3.0 * b - a - 3.0 * c + d) * t * t);
	way = length(way) > 0.0001 ? normalize(way) : vec3(0.0, -1.0, 0.0);
	vec3 side = aside - way * dot(aside, way);
	side = length(side) > 0.05 ? normalize(side) : normalize(cross(way, vec3(0.31, 0.2, 0.93)));
	float turn = (float(s) * 1.3 - 2.0) * 0.35 + UV.y * (s % 2 == 0 ? 1.1 : -1.1);   // (it twists along its length: never a line from every side)
	side = side * cos(turn) + cross(way, side) * sin(turn);
	vec3 up = cross(side, way);
	float x = UV.x * 2.0 - 1.0, w = kinds[s].x * 0.5;
	VERTEX = at + side * x * w + up * x * x * w * 0.45;   // (its edges curl)
	NORMAL = normalize(up - side * x * 0.9);
}

void fragment() {
	vec2 size = vec2(textureSize(picture, 0)), one = size / vec2(5.0, 2.0);   // (one strip, one side of it)
	vec2 from = vec2(column * one.x, FRONT_FACING ? one.y : 0.0);
	vec2 dx = dFdx(UV) * one, dy = dFdy(UV) * one;
	vec2 dot_ = clamp(vec2(FRONT_FACING ? 1.0 - UV.x : UV.x, UV.y) * one, vec2(0.5), one - 0.5);
	vec4 c = textureGrad(picture, sharp(from + dot_, abs(dx) + abs(dy)) / size, dx / size, dy / size);
	if (c.a < 0.45) {
		discard;
	}
	ALBEDO = c.rgb * (FRONT_FACING ? vec3(0.62, 0.72, 0.72) : vec3(0.6));   // (its raw inside is a dark brown red that never glows: bright red means dodge)
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
	BACKLIGHT = c.rgb * 0.25;
	if (red * hangs > 0.0) {
		burn_red(c.rgb, red, red_colour, ALBEDO, SPECULAR, METALLIC, EMISSION);
	}
	ALBEDO *= 1.0 - glow.a * hangs;
	EMISSION = mix(EMISSION, glow.rgb, glow.a * hangs);
}
