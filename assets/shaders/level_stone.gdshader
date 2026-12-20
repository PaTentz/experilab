shader_type spatial;
// What melted levels are made of (a Whole): stone, bone, rust, burnt walls. One shader; each place is a
// material of its own with its own numbers. Baked into the mesh (colour): red = how open it is (0 = deep in
// a corner), green = how worn (1 = the edge of something), blue = how much is around it.
// World-aligned: pieces and patches meet without a seam.

uniform sampler2D stone : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_normal : repeat_enable, filter_linear_mipmap_anisotropic, hint_normal;

group_uniforms Colour;
uniform vec4 colour_a : source_color = vec4(0.30, 0.30, 0.32, 1.0);
uniform vec4 colour_b : source_color = vec4(0.16, 0.16, 0.18, 1.0);      // the other one, in wide blotches
uniform vec4 corner : source_color = vec4(0.02, 0.02, 0.025, 1.0);       // deep in its corners and cracks
uniform vec4 worn : source_color = vec4(0.45, 0.44, 0.42, 1.0);          // its worn edges
uniform float worn_amount : hint_range(0.0, 1.0) = 0.5;
uniform float corner_amount : hint_range(0.0, 1.0) = 0.8;
group_uniforms Shape;
uniform float size : hint_range(0.5, 30.0) = 7.0;                        // metres one picture covers
uniform float stretch : hint_range(0.1, 8.0) = 1.0;                      // pulled up and down: bone, wood, drips
uniform float bump : hint_range(0.0, 3.0) = 1.0;
uniform float cracks : hint_range(0.0, 1.0) = 0.6;
uniform vec4 crack_glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);       // light in its cracks (black = none)
uniform float crack_power : hint_range(0.0, 10.0) = 0.0;
uniform float slabs : hint_range(0.0, 12.0) = 0.0;                        // what faces up is laid with slabs this big, metres (0 = none)
uniform float courses : hint_range(0.0, 6.0) = 0.0;                       // its walls are built of blocks this high, metres (0 = one rock)
group_uniforms Stains;
uniform vec4 stain : source_color = vec4(0.05, 0.03, 0.02, 1.0);         // what ran down its walls
uniform float stain_amount : hint_range(0.0, 1.0) = 0.4;
uniform float swirl : hint_range(0.0, 1.0) = 1.0;                        // 1 = the stains bend round its curves like marble, 0 = they fall straight down
uniform vec4 dust : source_color = vec4(0.5, 0.48, 0.44, 1.0);           // what lies on what faces up
uniform float dust_amount : hint_range(0.0, 1.0) = 0.0;
group_uniforms Height;
uniform vec4 low_colour : source_color = vec4(0.5, 0.5, 0.5, 1.0);       // its colour is multiplied by this far down
uniform float low_at = -10.0;                                            // ...from this height (world, metres)
uniform float high_at = 10.0;                                            // ...up to this one
uniform float low_amount : hint_range(0.0, 1.0) = 0.0;
group_uniforms Wet;
uniform float wet : hint_range(0.0, 1.0) = 0.0;                          // a wet shine all over
uniform float puddles : hint_range(0.0, 1.0) = 0.0;                      // water lying on the floor
uniform float running : hint_range(0.0, 1.0) = 0.0;                      // water running down the walls
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float metal : hint_range(0.0, 1.0) = 0.0;

instance uniform float rides = 0.0;   // 1: it's on something that moves, so the look is laid on it and not on the world

instance uniform float slid = 0.0;    // it slid this far up, metres (a wall that rushes past: RisingWall). Only its look: it stands still

instance uniform vec2 dark_up = vec2(0.0);   // it goes black from this height to this one, metres over its own middle (0, 0: it doesn't)

varying vec3 at;
varying float high;
varying vec3 way;

void vertex() {
	high = VERTEX.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	way = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (rides > 0.5) {
		at = VERTEX;
		way = NORMAL;
	}
	at.y -= slid;
}

vec4 tri(sampler2D t, vec3 p, vec3 w) {
	return texture(t, p.zy) * w.x + texture(t, p.xz) * w.y + texture(t, p.xy) * w.z;
}

void fragment() {
	vec3 n = normalize(way);
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 p = at / size * vec3(1.0, 1.0 / stretch, 1.0);
	vec4 wide = tri(stone, p * 0.23, w);
	vec4 near = tri(stone, p, w);
	vec4 close = tri(stone, p * 3.7 + 0.31, w);

	float open = COLOR.r;
	float edge = smoothstep(0.25, 0.8, COLOR.g + (near.g - 0.5) * 0.5);
	float up = smoothstep(0.75, 0.95, n.y);
	float wall = 1.0 - smoothstep(0.35, 0.75, abs(n.y));
	float crack = mix(1.0, near.b * mix(1.0, close.b, 0.35), cracks);

	vec3 c = mix(colour_a.rgb, colour_b.rgb, smoothstep(0.32, 0.68, wide.r * 0.65 + near.r * 0.35));
	c *= 0.72 + 0.38 * near.g + 0.28 * (close.g - 0.5) + 0.12 * (close.a - 0.5);
	c = mix(c, worn.rgb * (0.8 + 0.4 * close.g), edge * worn_amount);

	if (courses > 0.0) {
		vec2 s = vec2(n.x * n.x > n.z * n.z ? at.z : at.x, at.y) / courses + (near.ra - 0.5) * 0.06;
		float row = floor(s.y);
		s.x = s.x * 0.46 + mod(row, 2.0) * 0.5 + fract(row * 0.37) * 0.3;
		vec2 in_it = abs(fract(s) - 0.5);
		float own = fract(sin(dot(vec2(floor(s.x), row), vec2(12.99, 78.23))) * 43758.5);
		float joint = max(smoothstep(0.482, 0.495, in_it.x), smoothstep(0.462, 0.488, in_it.y));
		c *= mix(1.0, mix(0.70, 1.18, own), wall);
		c = mix(c, corner.rgb, joint * wall * 0.85);
	}

	// laid slabs: rows, each shifted by half, some darker, some sunk
	if (slabs > 0.0) {
		vec2 s = at.xz / slabs + (near.ra - 0.5) * 0.03;
		float row = floor(s.y);
		s.x = s.x * 0.62 + mod(row, 2.0) * 0.5;
		vec2 in_it = abs(fract(s) - 0.5);
		float own = fract(sin(dot(vec2(floor(s.x), row), vec2(12.99, 78.23))) * 43758.5);
		float joint = max(smoothstep(0.476, 0.488, in_it.x), smoothstep(0.462, 0.482, in_it.y));
		c *= mix(1.0, mix(0.62, 1.22, own), up);
		c = mix(c, corner.rgb, joint * up);
	}

	// what ran down the walls, in long streaks
	vec2 side = vec2(dot(at.xz, normalize(vec2(-n.z, n.x) + 1e-5)), at.y);
	if (courses > 0.0 || swirl < 0.5)   // (built walls are straight: along them, not round every small bump)
		side.x = n.x * n.x > n.z * n.z ? at.z : at.x;
	float streak = texture(stone, vec2(side.x * 0.19, side.y * 0.013)).r * 0.6 + texture(stone, vec2(side.x * 0.61, side.y * 0.03 + 0.4)).g * 0.4;
	if (swirl < 0.5) {   // (both ways it can be laid, one fading into the other)
		float other = n.x * n.x > n.z * n.z ? at.x : at.z;
		float streak2 = texture(stone, vec2(other * 0.19, side.y * 0.013)).r * 0.6 + texture(stone, vec2(other * 0.61, side.y * 0.03 + 0.4)).g * 0.4;
		float k = max(n.x * n.x, n.z * n.z) / max(n.x * n.x + n.z * n.z, 1e-4);
		streak = mix(streak2, streak, smoothstep(0.3, 0.7, k));
	}
	c = mix(c, stain.rgb * (0.7 + 0.6 * close.g), smoothstep(0.50, 0.74, streak + wide.r * 0.12) * wall * stain_amount);
	c = mix(c, dust.rgb * (0.85 + 0.3 * close.a), smoothstep(0.15, 0.6, up * (0.45 + near.r * 0.8)) * dust_amount);

	c *= mix(vec3(1.0), low_colour.rgb * 2.0, low_amount * (1.0 - smoothstep(low_at, high_at, at.y)));
	float deep = 1.0 - (1.0 - crack) * 0.85;
	c = mix(corner.rgb, c, deep);
	c = mix(c, corner.rgb, (1.0 - open) * corner_amount);

	// water
	float pool = up * smoothstep(0.62 - puddles * 0.34, 0.50 - puddles * 0.34, wide.r * 0.75 + near.g * 0.25) * step(0.01, puddles);
	float run = 0.0;
	if (running > 0.0) {
		float a = texture(stone, vec2(side.x * 0.5, side.y * 0.045 + TIME * 0.22)).g;
		float b = texture(stone, vec2(side.x * 1.3, side.y * 0.08 + TIME * 0.41)).a;
		run = smoothstep(0.45, 0.8, a * 0.65 + b * 0.35 + (streak - 0.5) * 0.8) * wall * running;
	}
	float water = max(pool, run * 0.8);
	c *= 1.0 - 0.45 * max(water, wet * 0.6);

	vec3 nt = tri(stone_normal, p, w).xyz * 2.0 - 1.0;
	vec3 nc = tri(stone_normal, p * 3.7 + 0.31, w).xyz * 2.0 - 1.0;
	vec2 tilt = (nt.xy * 0.75 + nc.xy * 0.45) * bump * (1.0 - pool * 0.95);
	tilt += vec2(run * 0.0, run * 0.25) * sin(side.y * 9.0 + TIME * 7.0);
	vec3 bent = n;   // (each picture's x and y back along the two ways it was laid)
	bent += w.x * vec3(0.0, tilt.y, tilt.x) + w.y * vec3(tilt.x, 0.0, tilt.y) + w.z * vec3(tilt.x, tilt.y, 0.0);
	if (rides > 0.5)
		bent = mat3(MODEL_MATRIX) * bent;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(bent), 0.0)).xyz);

	float seen = dark_up.y > dark_up.x ? 1.0 - smoothstep(dark_up.x, dark_up.y, high) : 1.0;
	ALBEDO = c * seen;
	ROUGHNESS = mix(mix(dry_roughness, 0.32 + 0.25 * close.g, wet), 0.06, water);
	SPECULAR = (0.35 + 0.3 * max(water, wet)) * seen;
	METALLIC = metal * (1.0 - edge * 0.2);
	AO = mix(1.0, open, 0.8);
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = crack_glow.rgb * crack_power * pow(1.0 - near.b, 2.0) * (0.6 + 0.4 * wide.g) * seen;
}
