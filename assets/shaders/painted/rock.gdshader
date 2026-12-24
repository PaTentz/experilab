shader_type spatial;
// A crooked place (a Whole) in painted pictures: one for what stands, one for what lies, each spot from the side it looks to. Where two sides meet they
// change pixel by pixel. Baked into the mesh (colour): red = how open it is, green = how worn (1 = the edge of something).
#include "res://assets/shaders/painted/hall.gdshaderinc"

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // what stands
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lying : source_color, filter_linear_mipmap_anisotropic, repeat_enable;        // what lies: floors, ramps, roofs
uniform sampler2D lying_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;  // white = wet there, on what faces up
uniform float foot = -3.5;                             // the height the standing picture begins at (world, metres)
uniform float worn_edges : hint_range(0.0, 1.0) = 0.5; // chipped, paler pixels along its edges
uniform float wet : hint_range(0.0, 1.0) = 0.0;        // a wet shine all over
uniform vec3 low_colour : source_color = vec3(0.5);    // far down its colour is multiplied by this (0.5 = as it is)...
uniform float low_at = -4.0;                           // ...from this height...
uniform float high_at = 11.0;                          // ...up to this one
uniform float low_amount : hint_range(0.0, 1.0) = 0.0;
uniform float metal : hint_range(0.0, 1.0) = 0.0;

float dice(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void fragment() {
	vec3 n = normalize(way), ax = dFdx(at), ay = dFdy(at);
	vec3 pixel = floor(at * a_metre + 0.013);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z;
	float pick = 0.38 + 0.24 * dice(pixel);
	bool lies = w.y > pick;
	bool by_x = w.x > (w.x + w.z) * pick;   // (it looks along x: laid along z)

	vec2 p, px, py;
	vec3 right, down;
	if (lies) {
		p = at.xz;
		px = ax.xz;
		py = ay.xz;
		right = vec3(1.0, 0.0, 0.0);
		down = vec3(0.0, 0.0, 1.0);
	} else {
		// (each of the four ways it can look gets another part of the picture)
		p = by_x ? vec2(at.z + (n.x > 0.0 ? 16.0 : 40.0), foot - at.y) : vec2(at.x + (n.z > 0.0 ? 0.0 : 28.0), foot - at.y);
		px = by_x ? vec2(ax.z, -ax.y) : vec2(ax.x, -ax.y);
		py = by_x ? vec2(ay.z, -ay.y) : vec2(ay.x, -ay.y);
		right = by_x ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		down = vec3(0.0, -1.0, 0.0);
	}
	vec2 size = vec2(lies ? textureSize(lying, 0) : textureSize(picture, 0));
	vec2 q = p * a_metre, qx = px * a_metre, qy = py * a_metre;
	vec2 uv = sharp(q, abs(qx) + abs(qy)) / size;
	vec3 c, bump;
	if (lies) {
		c = textureGrad(lying, uv, qx / size, qy / size).rgb;
		bump = textureGrad(lying_relief, q / size, qx / size, qy / size).xyz * 2.0 - 1.0;
	} else {
		c = textureGrad(picture, uv, qx / size, qy / size).rgb;
		bump = textureGrad(relief, q / size, qx / size, qy / size).xyz * 2.0 - 1.0;
	}
	float pool = lies && n.y > 0.8 ? textureGrad(water, uv, qx / size, qy / size).r : 0.0;
	bump.xy *= bumps * (1.0 - pool * 0.5);

	// its edges: chipped, a pixel here and there
	float near_ = 1.0 - smoothstep(0.02, 0.09, max(length(ax), length(ay)));   // (far away they'd only flicker)
	float chip = step(0.62, COLOR.g + (dice(pixel + 7.0) - 0.5) * 0.45 * near_);
	c = mix(c, c * 1.5 + 0.012, chip * worn_edges);

	c *= mix(vec3(1.0), low_colour * 2.0, low_amount * (1.0 - smoothstep(low_at, high_at, at.y)));
	float seen = still_seen() * mix(0.16, 1.0, COLOR.r);
	ALBEDO = c * bright * (1.0 - 0.45 * pool) * seen;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (rides > 0.5 ? mat3(MODEL_MATRIX) : mat3(1.0)) * normalize(n * max(bump.z, 0.2) + right * bump.x - down * bump.y));
	ROUGHNESS = mix(mix(dry_roughness, 0.45, wet), 0.35, pool);
	SPECULAR = mix(0.3, 0.5, max(wet, pool)) * seen;
	METALLIC = metal;
	AO = mix(1.0, COLOR.r, 0.8);
	AO_LIGHT_AFFECT = 0.35;
}
