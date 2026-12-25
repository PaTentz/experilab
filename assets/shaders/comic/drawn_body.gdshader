shader_type spatial;
// A body drawn by hand (tools/comic): its ink and its paint are on one sheet, laid out by UV. The sheet: red = ink (over a half is black, so an edge stays sharp
// however near you are), green = the brush strokes light breaks up into, blue = how light the paint is there.
// COLOR.a says which of its materials a spot is (0 = the first), COLOR.r how much it swells.
render_mode cull_disabled, ambient_light_disabled;
#include "res://assets/shaders/comic/comic.gdshaderinc"
#include "res://assets/shaders/comic/cracks.gdshaderinc"
#include "res://assets/shaders/comic/wounds.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 low[8] : source_color;    // each material's paint in the dark places
uniform vec3 base[8] : source_color;   // its own colour
uniform vec3 high[8] : source_color;   // where it catches the light
uniform float glow[8];                 // how much it shines by itself (eyes). Never on something red
uniform vec3 raw_low : source_color = vec3(0.085, 0.020, 0.040);    // inside a cut that opened on it
uniform vec3 raw_high : source_color = vec3(0.30, 0.070, 0.090);
uniform float cut_size = 0.42;         // metres between two such cuts
uniform bool stone = false;            // it is stone: what opens on it are cracks, not cuts
instance uniform float burn = 0.0;     // 1: it burns red, "only dodge": its paint goes white under the red, only the lines stay black
instance uniform vec4 over : source_color = vec4(0.0);   // a colour laid over its paint (the red of the burn, the flash of a hit): alpha = how much. Both: FighterFeel
instance uniform float st_kind : instance_index(15) = 2.0;   // whose it is (kind.gdshaderinc): an enemy, or what he throws (ComicWorld)
instance uniform float swell = 0.0;    // metres it swells out by, where COLOR.r is 1
instance uniform float cuts = 0.0;     // how many cuts are open on it, 0..1
instance uniform float floor_y = -100000.0;   // nothing of it shows under this height (a dead body that sinks away)
instance uniform float shift = 0.0;
instance uniform float hit = 0.0;      // you hit it: its paint goes white for a moment
instance uniform float shine = 1.0;    // times its glow (its eyes go out)
varying vec3 at;
varying vec3 out_way;
varying float world_y;

void vertex() {
	at = VERTEX;
	out_way = NORMAL;
	st_on = VERTEX;
	st_out = NORMAL;
	VERTEX += NORMAL * swell * COLOR.r;
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	if (world_y < floor_y) { discard; }
	vec4 s = texture(sheet, UV);
	int i = clamp(int(COLOR.a * 10.0 + 0.5), 0, 7);
	vec3 c = comic_tone(low[i], base[i], high[i], s.b);
	float ks = clamp(fwidth(s.r) * 0.7, 0.01, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
	if (cuts > 0.0) {
		float cut = stone ? comic_cracks(at, cut_size, cuts) : comic_cuts(at, normalize(out_way), cut_size, cuts), kc = max(fwidth(cut), 0.0005), rim = cut_size * 0.022;
		c = mix(c, mix(raw_high, raw_low, smoothstep(rim * 2.2 - kc, rim * 2.2 + kc, cut + (s.g - 0.5) * rim * 2.0)), step(0.0, cut));
		left = mix(left, 1.0, step(rim, cut)) * (1.0 - smoothstep(-rim - kc, -rim + kc, cut) * (1.0 - smoothstep(rim - kc, rim + kc, cut)));
	}
	st_wounded(c, left);
	c = mix(c, vec3(1.0), hit);
	c = mix(c, mix(over.rgb, vec3(1.0), burn), max(over.a, burn));
	left = mix(left, 1.0, burn * smoothstep(14.0, 30.0, -VERTEX.z));   // (red from afar: all of it)
	vec3 red = mix(vec3(1.0), over.rgb, burn * step(0.01, over.a));
	st_strokes = s.g;
	vec3 a;
	float r;
	comic_paint(c, left, a, r);
	ALBEDO = a * red * (1.0 - 0.85 * burn);
	ROUGHNESS = r;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	EMISSION = c * red * left * max(max(glow[i] * shine, 0.05), max(burn * 0.75, max(hit, over.a) * 0.70));   // (0.05: enough for its own colour to show where no light falls)
	st_true = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	NORMAL = kind_said(st_kind, st_true);
}
