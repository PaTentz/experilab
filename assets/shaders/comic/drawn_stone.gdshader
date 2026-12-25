shader_type spatial;
// Stone drawn by hand (tools/comic/stone.js): one sheet for floors, one for walls, laid by where it is in the world, so neighbours fit together. As on a body: red = ink, green = the
// strokes light breaks up into, blue = how light the paint is. A roughness of 0.78 to 0.98 tells the comic's last pass it's a place, not a body.
render_mode specular_disabled;
uniform sampler2D floor_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_sheet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 16.0;   // metres one sheet covers
uniform vec3 low : source_color = vec3(0.20, 0.21, 0.28);
uniform vec3 base : source_color = vec3(0.30, 0.32, 0.40);
uniform vec3 high : source_color = vec3(0.43, 0.45, 0.52);
uniform float gets = 1.0;    // how much of the lamps' light it gets: more in a hall with few lamps
uniform float least = 0.0;   // the light it has where no lamp comes (over 0.3 it's no longer in the dark for the last pass)
// where it belongs in the hall (three rows of a transform): something that slides keeps its stones as it goes (LayoutBlock). All 0: it goes by where it is
instance uniform vec4 belongs_x = vec4(0.0);
instance uniform vec4 belongs_y = vec4(0.0);
instance uniform vec4 belongs_z = vec4(0.0);
varying vec3 at;
varying vec3 way;
varying float st_strokes;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (dot(belongs_x.xyz, belongs_x.xyz) > 0.0) {
		vec4 v = vec4(VERTEX, 1.0);
		at = vec3(dot(belongs_x, v), dot(belongs_y, v), dot(belongs_z, v));
		way = normalize(vec3(dot(belongs_x.xyz, NORMAL), dot(belongs_y.xyz, NORMAL), dot(belongs_z.xyz, NORMAL)));
	}
}

void fragment() {
	vec3 n = abs(way);
	vec4 s = n.y > 0.6 ? texture(floor_sheet, at.xz / tile) : texture(wall_sheet, vec2(n.x > n.z ? at.z : at.x, -at.y) / tile);
	float k = max(fwidth(s.b), 0.004);
	vec3 c = mix(mix(low, base, smoothstep(0.36 - k, 0.36 + k, s.b)), high, smoothstep(0.66 - k, 0.66 + k, s.b));
	st_strokes = n.y > 0.6 ? mix(0.5, s.g, 0.45) : s.g;   // (softer on the floor: seen flat along it, strong strokes look like the grain of wood)
	float v = sqrt(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.004)), ks = clamp(fwidth(s.r) * 0.8, 0.004, 0.45);
	float left = 1.0 - smoothstep(0.5 - ks, 0.5 + ks, s.r);
	ALBEDO = c * max(left * left, 0.0001);
	ROUGHNESS = 0.78 + 0.20 * v * left;
	METALLIC = 0.0;
	SPECULAR = 0.0;
	IRRADIANCE = vec4(vec3(least * mix(0.68, 1.32, st_strokes)), 1.0);   // (instead of the place's own light from all round. No glow: that would shine through the blood lying on it)
	RADIANCE = vec4(0.0, 0.0, 0.0, 1.0);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * max(dot(NORMAL, LIGHT), 0.0) / PI * mix(0.68, 1.32, st_strokes) * gets;
}
