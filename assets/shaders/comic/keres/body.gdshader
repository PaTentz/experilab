shader_type spatial;
// Keres's body, drawn as a comic (tools/bodies/keres). Her ink and paint are on one sheet: red = ink (over a half is black), green = the brush strokes light breaks up into,
// blue = how light the paint is there, alpha = pale shell drawn on her dark skin (over a half: pale). COLOR.a says what a part is made of (see `low`).
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/keres/paint.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 low[8] : source_color;    // the paint in the dark places of: her dark skin, black armour, steel, small lights, mask, eyes, the skull under her hair, pale shell
uniform vec3 base[8] : source_color;   // their own colour
uniform vec3 plane[8] : source_color;  // ...of what looks up: the flat sides of her armour
uniform vec3 high[8] : source_color;   // where they catch the light: thin pale edges
uniform float glow[8];                 // how much each shines by itself
uniform vec3 inside : source_color = vec3(0.25, 0.05, 0.03);         // the inside of her armour plates, seen from under them
uniform vec3 inside_deep : source_color = vec3(0.07, 0.012, 0.02);   // ...and its dark places
instance uniform float fading : instance_index(5) = 0.0;   // how see-through she is (the camera is too near): then the inside of her plates is left out
instance uniform float in_front : instance_index(4) = 1.0;   // below 1: her arms as you see them yourself, drawn in front of the world (WeaponModel.draw_in_front)
uniform float sides = 0.0;             // your own arms, right before your eyes: how much lighter what looks up is painted, and darker what looks aside, so each finger has its own flat sides
uniform float inside_glow = 0.35;      // how much that shines by itself

void vertex() {
	Z_CLIP_SCALE = in_front;
}

// Four flat paints, with edges as sharp as the screen can show. small = how many dots of the sheet one dot of the screen covers, over the first: thin lines fade evenly then, they never break up.
vec3 painted(int i, float tone, float small) {
	float k = clamp(max(fwidth(tone), small * 0.03), 0.004, 0.2);
	return mix(mix(mix(low[i], base[i], smoothstep(0.36 - k, 0.36 + k, tone)), plane[i], smoothstep(0.56 - k, 0.56 + k, tone)), high[i], smoothstep(0.68 - k, 0.68 + k, tone));
}
float drawn(float d, float small) { float k = clamp(max(fwidth(d) * 0.7, small * 0.05), 0.01, 0.45); return smoothstep(0.5 - k, 0.5 + k, d); }

void fragment() {
	if (fading > 0.0 && !FRONT_FACING) {
		discard;
	}
	vec4 s = texture(sheet, UV);
	int i = clamp(int(COLOR.a * 10.0 + 0.5), 0, 7);
	float small = max(length(fwidth(UV * vec2(textureSize(sheet, 0)))) - 1.0, 0.0);
	if (sides > 0.0 && i < 2) {
		s.b = clamp(s.b + sides * (dot(NORMAL, vec3(-0.40, 0.75, 0.53)) - 0.55), min(s.b, 0.20), max(s.b, 0.62));   // (never as pale as the streaks drawn on it)
	}
	vec3 c = painted(i, s.b, small);
	float left = 1.0 - drawn(s.r, small), shines = max(glow[i], 0.05);
	if (i == 0) {
		float pale = drawn(s.a, small);
		c = mix(c, painted(7, s.b, small), pale);
		shines = mix(shines, glow[7], pale);
		s.g = mix(s.g, 0.5, pale);   // (light ends on the pale shell in one clean line)
	}
	if (!FRONT_FACING && i != 0) {
		c = mix(inside_deep, inside, step(0.0, NORMAL.y));
		left = 1.0;
		shines = inside_glow;
		NORMAL = -NORMAL;
	}
	float side = abs(dot(NORMAL, VIEW));
	if (i == 0 || i == 4) { left *= smoothstep(0.10, 0.20, side); }   // (where soft shapes turn away they end in a line)
	st_strokes = i == 0 ? s.g : (i == 7 ? 0.5 : 1.9);   // (flat plates: no brush at the edge of the light, and light that only grazes them leaves them dark)
	paint(c, left, ALBEDO, ROUGHNESS);
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * left * shines;   // (0.05: enough for its own colour to show where no light falls)
	st_true = normalize(NORMAL);
	NORMAL = kind_said(KIND_YOU, st_true);
}
