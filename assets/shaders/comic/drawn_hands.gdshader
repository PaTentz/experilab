shader_type spatial;
// The cut-off hands of the SHOW OF HANDS, drawn as every body of the comic (drawn_body.gdshader), hundreds in one go (MultiMesh). Their fingers feel about by themselves:
// COLOR.r says how far along a finger a spot is. Each hand's own numbers (INSTANCE_CUSTOM): x = when its fingers move, y = how much, z = how much lighter or darker it is.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 low[8] : source_color;    // each material's paint in the dark places
uniform vec3 base[8] : source_color;   // its own colour
uniform vec3 high[8] : source_color;   // where it catches the light
uniform float reach = 0.10;            // metres a fingertip moves
uniform float pace = 7.0;              // how fast they feel about
instance uniform float held = 0.0;     // 1: they hold on to each other, so what's under them is in the dark (palms, fingertips): many hands look like one body
instance uniform float burn = 0.0;     // 1: it burns red, "only dodge": its paint goes white under the red, only the lines stay black
instance uniform vec4 over : source_color = vec4(0.0);   // a colour laid over its paint (the red of the burn, the flash of a hit): alpha = how much
instance uniform float floor_y = -100000.0;   // nothing of it shows under this height (a dead one that sinks away)
instance uniform float shift = 0.0;
instance uniform float alive = 0.0;    // a dead one by itself: how much its fingers still move
varying float world_y;
varying float lighter;

void vertex() {
	float t = TIME * pace * (0.7 + 0.6 * fract(INSTANCE_CUSTOM.x * 7.0)) + INSTANCE_CUSTOM.x * 40.0 + shift + VERTEX.x * 17.0;
	float bent = COLOR.r * COLOR.r * max(INSTANCE_CUSTOM.y, alive) * reach;
	VERTEX += vec3(0.0, -sin(t) - 0.25, 0.35 * sin(t) + 0.2) * bent;
	lighter = (1.0 + INSTANCE_CUSTOM.z) * mix(1.0, mix(0.66, 1.0, smoothstep(-0.26, -0.01, VERTEX.y)) * mix(0.58, 1.0, smoothstep(-0.5, 0.15, NORMAL.y)), held);
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < floor_y) { discard; }
	vec4 s = texture(sheet, UV);
	int i = clamp(int(COLOR.a * 10.0 + 0.5), 0, 7);
	vec3 c = comic_tone(low[i], base[i], high[i], s.b) * lighter;
	float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
	c = mix(c, mix(over.rgb, vec3(1.0), burn), max(over.a, burn));
	left = mix(left, 1.0, burn * smoothstep(14.0, 30.0, -VERTEX.z));   // (red from afar: all of it)
	vec3 red = mix(vec3(1.0), over.rgb, burn);
	st_strokes = s.g;
	vec3 a;
	float r;
	comic_paint(c, left, a, r);
	ALBEDO = a * red * (1.0 - 0.85 * burn);
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * left * max(0.05, max(burn * 0.75, over.a * 0.70));   // (0.05: enough for its own colour to show where no light falls)
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(KIND_ENEMY, st_true);
}
