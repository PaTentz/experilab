// Written by tools/comic/writer from res://assets/shaders/torn_skin.gdshader: don't change it here. (made from: ec71d071df433c5ea8368909317ac5d6)
shader_type spatial;
#include "res://assets/shaders/comic/kind.gdshaderinc"
// Skin stretched over a hole (TornSkin): strips from the rim to the middle, tight against each other while it's
// whole. Torn, each one bends back round the rim and hangs. UV = across a strip (-1..1) and from the middle (0) to
// the rim (1); colour = red: a number of its own for each strip.
render_mode unshaded, cull_disabled;
#include "res://assets/shaders/pixels.gdshaderinc"

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 meat : source_color = vec4(0.44, 0.045, 0.036, 1.0);
uniform vec4 deep : source_color = vec4(0.12, 0.004, 0.008, 1.0);
uniform vec4 pale : source_color = vec4(0.62, 0.40, 0.34, 1.0);      // where it's stretched thin
uniform vec4 glow : source_color = vec4(1.0, 0.09, 0.04, 1.0);       // what shines through it from behind
uniform float power : hint_range(0.0, 8.0) = 0.9;
instance uniform float torn = 0.0;      // 0 = whole, 1 = torn open
instance uniform float radius = 3.4;    // metres
instance uniform float bulge = 0.8;     // how far it hangs in the middle while it's whole, metres

varying vec3 at;
varying vec3 facing;
varying float own;

void vertex() {
	own = COLOR.r;
	float angle = atan(VERTEX.x, VERTEX.z);
	vec3 out_way = vec3(NORMAL.x, 0.0, NORMAL.z);   // (the middle of its strip)
	vec3 side_way = vec3(out_way.z, 0.0, -out_way.x);
	float r = UV.y;
	float l = (1.0 - r) * radius * (1.0 + torn * (0.25 + own * 0.6));   // (it's pulled longer as it tears)
	// whole: a disc that sags and breathes
	float breath = 1.0 + 0.10 * sin(TIME * 1.7) + 0.035 * sin(TIME * 5.1 + own * 3.0);
	vec3 whole = vec3(VERTEX.x * radius, -bulge * (1.0 - r * r) * breath, VERTEX.z * radius);
	vec3 whole_n = normalize(vec3(-VERTEX.x * bulge * 2.0 / radius, -1.0, -VERTEX.z * bulge * 2.0 / radius));
	// torn: bent round the rim, all the way along it, and it flaps in the draught
	float bend = max(torn, 0.001) * (1.5 + own * 0.7) + torn * 0.12 * sin(TIME * (5.0 + own * 4.0) + own * 20.0 - l * 1.4);
	float k = bend / radius;
	float a = k * l;
	float in_by = sin(a) / k;
	float down = (1.0 - cos(a)) / k;
	float across = dot(vec3(VERTEX.x, 0.0, VERTEX.z), side_way) * radius;
	float edge_r = dot(vec3(VERTEX.x, 0.0, VERTEX.z), out_way) / max(r, 0.001) * radius;
	across += torn * 0.22 * sin(l * 2.1 + own * 30.0 + TIME * 2.0) * (1.0 - r);
	vec3 open = out_way * (edge_r - in_by) + side_way * across + vec3(0.0, -down, 0.0);
	vec3 open_n = normalize(vec3(0.0, -1.0, 0.0) * cos(a) + out_way * sin(a));
	float t = smoothstep(0.0, 0.25, torn);
	VERTEX = mix(whole, open, t);
	NORMAL = normalize(mix(whole_n, open_n, t));
	facing = NORMAL;
	at = vec3(out_way * (r * radius) + side_way * across) + vec3(own * 5.0, 0.0, 0.0);
}

void fragment() {
	float l = 1.0 - UV.y;
	vec2 here = pixel_look ? pixel_middle2(at.xz, vec2(14.0)) : at.xz;
	float rough = texture(stone, here * 0.35 + own).g;
	float fine = texture(stone, here * 1.1 + own * 3.0).r;
	float side = abs(UV.x);
	// its sides are ragged, and it runs out in threads
	if (torn > 0.02 && side > 1.0 - min(torn * 2.0, 1.0) * (0.06 + l * l * 0.55 + (rough - 0.4) * 0.5 * smoothstep(0.0, 0.3, l)))
		discard;
	float along = texture(stone, vec2((pixel_look ? (floor(UV.x * 8.0) + 0.5) / 8.0 : UV.x) * 0.5 + own * 7.0, l * 0.12 + own)).r;
	vec3 c = mix(deep.rgb, meat.rgb, smoothstep(0.25, 0.75, along * 0.6 + fine * 0.5));
	c = mix(c, pale.rgb * (0.65 + 0.5 * fine), mix(0.85, smoothstep(0.55, 0.9, rough * 0.6 + along * 0.4) * 0.35, smoothstep(0.0, 0.3, torn)));
	float seam = smoothstep(0.86, 1.0, side) * smoothstep(0.02, 0.2, l);
	c = mix(c, deep.rgb, seam * 0.8 * (1.0 - torn));
	float veins = 1.0 - smoothstep(0.0, 0.16, abs(texture(stone, here * 0.17 + 0.3).r - 0.5));
	c = mix(c, deep.rgb, veins * 0.6);
	if (pixel_look) {
		c = fewer_shades(c, 9.0);
	}
	if (!FRONT_FACING)
		NORMAL = -NORMAL;
	float beat = 0.65 + 0.35 * pow(max(sin(TIME * 1.7), 0.0), 2.0);
	float st_k = textureLod(stone, at.xz * 0.17 + 0.3, 4.0).r - 0.5, st_t = texture(stone, at.xz * 0.05 + 0.1).g;
	ALBEDO = abs(st_k) < 0.014 + 0.05 * st_t * st_t || seam > 0.55 ? vec3(0.0) : vec3(0.050, 0.021, 0.013);
	ROUGHNESS = 0.16 + 0.35 * fine;
	NORMAL = kind_said(KIND_PLACE, normalize(NORMAL));
	vec3 st_no = glow.rgb * power * beat * (1.0 - torn * 0.85) * (seam * 0.9 + (0.02 + 0.05 * rough) * smoothstep(0.0, 0.6, l) * (1.0 - veins));
}
