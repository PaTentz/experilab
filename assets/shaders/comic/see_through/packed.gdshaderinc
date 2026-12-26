// One spot of the picture of who you see through (SeeThroughPicture), in the three numbers it has: its colour (8 bits each) and how near it is (9 bits). As whole numbers under 2048 they
// come out of a 16 bit picture exactly as they went in. How near = 1 / metres; 0 = nobody there.
uniform vec4 where = vec4(0.0, 0.0, 1.0, 1.0);   // the part of the screen they're in: left, top, right, bottom. Nothing is done outside of it
bool seen_outside(vec2 uv) { return uv != clamp(uv, where.xy, where.zw); }

const float SEEN_MOST = 4.0;     // the brightest colour (what burns red is above 1)
const float SEEN_FROM = 64.0;    // metres: the furthest
const float SEEN_STEPS = 11.0;   // ...and so many times half of that: the nearest (3 cm)

vec3 seen_told(vec3 seen_k, float seen_near) {
	float n = 1.0 + floor(clamp(log2(max(seen_near * SEEN_FROM, 1.0)) / SEEN_STEPS, 0.0, 1.0) * 510.0 + 0.5);
	return (seen_k * 8.0 + vec3(floor(n / 64.0), mod(floor(n / 8.0), 8.0), mod(n, 8.0))) / 2048.0;
}

vec3 seen_colour(vec3 c, float seen_near) { return seen_told(floor(sqrt(clamp(c / SEEN_MOST, 0.0, 1.0)) * 254.0 + 0.5), seen_near); }

// The black line round it, outside of it: much = 0..1 (its edge is soft).
vec3 seen_line(float much, float seen_near) { return seen_told(vec3(255.0, floor(much * 255.0 + 0.5), 0.0), seen_near); }

// What a spot says: its colour, how near it is (0: nobody there), how much of it is there (0..1), is it the line round it.
void seen_heard(vec3 told, vec3 ink, out vec3 c, out float seen_near, out float much, out bool line) {
	told = floor(told * 2048.0 + 0.5);
	vec3 k = floor(told / 8.0);
	float n = dot(told - k * 8.0, vec3(64.0, 8.0, 1.0));
	seen_near = n < 0.5 ? 0.0 : exp2((n - 1.0) / 510.0 * SEEN_STEPS) / SEEN_FROM;
	line = k.r > 254.5;
	much = line ? k.g / 255.0 : 1.0;
	k /= 254.0;
	c = line ? ink : k * k * SEEN_MOST;
}
