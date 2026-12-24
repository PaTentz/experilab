// The pixel look (PixelLook, docs/pixel_look.md): what's painted on things is in big pixels, as in old games. Their light, their shape and how
// they move stay smooth. A shader that has it asks `pixel_look`; with it off it draws what it always did.
global uniform bool pixel_look;

// The middle of the pixel this place is in, with `many` pixels a metre.
vec3 pixel_middle(vec3 p, float many) {
	return (floor(p * many + 0.013) + 0.5) / many;
}

vec2 pixel_middle2(vec2 p, vec2 many) {
	return (floor(p * many) + 0.5) / many;
}

// Each pixel its own shade, down to `much` darker: a smooth thing would show no pixels at all.
float pixel_shade(vec3 p, float many, float much) {
	return 1.0 - much * floor(fract(sin(dot(floor(p * many + 0.013), vec3(12.9898, 78.233, 37.719))) * 43758.5453) * 4.0) / 3.0;
}

// Pixels a metre here: `many` up close; from far away half as many, then a quarter..., or they'd be smaller than the screen's own. (dx, dy: how
// far apart two dots of the screen are on it.)
float pixels_here(vec3 dx, vec3 dy, float many) {
	float one = sqrt(max(length(dx) * length(dy), 0.0000000001));
	return many * exp2(-clamp(ceil(log2(one * many * 3.0)), 0.0, 6.0));
}

// Fewer shades of the same colour: `steps` from black to full.
vec3 fewer_shades(vec3 c, float steps) {
	float lightness = pow(max(dot(c, vec3(0.3, 0.6, 0.1)), 0.00001), 0.4545);
	return c * pow(max(floor(lightness * steps + 0.5), 0.5) / steps / lightness, 2.2);
}

// A picture laid on from three sides, as blurred as `l` says.
vec4 tri_blurred(sampler2D t, vec3 p, vec3 w, float l) {
	return textureLod(t, p.zy, l) * w.x + textureLod(t, p.xz, l) * w.y + textureLod(t, p.xy, l) * w.z;
}

// A ball of light in pixels as you see it: your line of sight (`way`, in the ball's own space) goes through the middle of the pixel it's in. The
// pixels lie square to the way to the ball, at its middle. seen_from: from its own space to the eye's, cell: how big a pixel is (m).
vec3 sight_in_pixels(vec3 way, mat4 seen_from, float cell) {
	vec3 middle = seen_from[3].xyz;
	float far = length(middle);
	vec3 seen = normalize(mat3(seen_from) * way);
	vec3 to_it = middle / max(far, 0.0001);
	float ahead = dot(seen, to_it);
	if (far < 0.05 || ahead < 0.2) {   // (you stand in its middle, or look away from it)
		return way;
	}
	cell = min(cell, far * 0.1);       // (right in front of your eyes they'd be as big as the screen)
	vec3 aside = normalize(cross(to_it, abs(to_it.y) > 0.99 ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0)));
	vec3 upward = cross(aside, to_it);
	vec3 there = seen * (far / ahead);
	return normalize(inverse(mat3(seen_from)) * (middle + aside * (floor(dot(there, aside) / cell) + 0.5) * cell + upward * (floor(dot(there, upward) / cell) + 0.5) * cell));
}
