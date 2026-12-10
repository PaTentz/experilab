shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never;
// Cracks over a breakable body part that's close to breaking (BodyPart.cracks_at): dark
// lines on cell edges, glowing faintly at their hearts. amount 0..1 = how cracked.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 line_color : source_color = vec4(0.05, 0.04, 0.04, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float cells = 3.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

vec3 hash3(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}

// Distance to the nearest cell edge (Voronoi F2 - F1).
float edge(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 g = vec3(float(x), float(y), float(z));
		vec3 o = hash3(i + g);
		float d = length(g + o - f);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return d2 - d1;
}

void fragment() {
	float e = edge(local_pos * cells);
	float width = 0.04 + 0.08 * amount;
	float line = 1.0 - smoothstep(width * 0.5, width, e);
	float heart = 1.0 - smoothstep(0.0, width * 0.35, e);
	ALBEDO = mix(line_color.rgb, glow_color.rgb, heart * amount);
	ALPHA = line * clamp(amount * 1.5, 0.0, 1.0);
}
