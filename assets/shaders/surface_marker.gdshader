shader_type spatial;
// A surface rule's mark (docs/level_pieces.md, Surface rules): stripes drawn over a piece's
// own look (its material's next pass), so you can tell from across the room what you can't do
// on it. World-aligned like the grid looks: pieces next to each other line up.
render_mode blend_mix, depth_draw_never, unshaded, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 0.35);
uniform vec3 across = vec3(1.0, 1.0, 0.0);   // the stripes run across this direction
uniform float spacing = 0.5;                  // metres from one stripe to the next
uniform float width : hint_range(0.02, 0.98) = 0.35;   // how much of that each stripe takes

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = fract(dot(world_pos, normalize(across)) / spacing);
	float aa = fwidth(dot(world_pos, normalize(across)) / spacing);
	float on = smoothstep(width + aa, width, t) * smoothstep(0.0, aa, t);
	ALBEDO = color.rgb;
	ALPHA = color.a * on;
}
