// The shape of the outer walls' windows, for their irons and their panes. p = metres from the wall's bottom
// left corner. Gives how far p is from the nearest iron (below 0: on it); pane = which pane it's in (by
// chance, 0..1) and, in y, 1 for one of the colored ones up in the points.

const float BAY = 9.0;       // one window's width
const float STOREY = 17.5;   // and height

float irons(vec2 p, vec2 whole, out vec2 pane) {
	float wide = BAY;
	vec2 id = floor(p / vec2(wide, STOREY));
	vec2 q = vec2(mod(p.x, wide) - wide * 0.5, mod(p.y, STOREY));
	float spring = STOREY - 6.6;   // where the point starts
	float half_w = wide * 0.5 - 0.30;
	// the pointed arch: two circles
	float r = wide * 0.92;
	vec2 a = vec2(abs(q.x), q.y - spring);
	float arch = a.y > 0.0 ? length(a + vec2(r - half_w, 0.0)) - r : a.x - half_w;
	float d = abs(arch) - 0.17;
	d = min(d, wide * 0.5 - abs(q.x) - 0.26);                      // the pillars between
	d = min(d, min(q.y, STOREY - q.y) - 0.28);                     // the beams between storeys
	float color = 0.0;
	float n = h1(id);
	if (arch < 0.0) {
		// a round window in the point, with petals
		vec2 c = vec2(q.x, q.y - spring - 2.3);
		float ring = length(c) - 1.75;
		d = min(d, abs(ring) - 0.11);
		if (ring < 0.0) {
			float seven = 6.2831853 / 7.0;
			float angle = atan(c.y, c.x);
			float k = floor(angle / seven + 0.5);
			vec2 l = length(c) * vec2(cos(angle - k * seven), sin(angle - k * seven));
			d = min(d, abs(length(l - vec2(1.12, 0.0)) - 0.46) - 0.055);
			d = min(d, abs(length(c) - 0.55) - 0.06);
			color = 1.0;
			n = h1(id + vec2(k + 3.0, length(c) < 0.55 ? 40.0 : 0.0));
		} else if (a.y > 0.0) {
			color = step(0.74, h1(id + 90.0));
			n = h1(id + vec2(step(0.0, q.x) * 5.0 + 11.0, step(4.0, a.y)));
			d = min(d, max(abs(q.x) - 0.07, 1.75 - length(c)));
		}
		// the tall panes under it
		if (a.y <= 0.0) {
			float third = (wide - 0.6) / 3.0;
			float s = mod(q.x + wide * 0.5 - 0.30, third);
			d = min(d, min(s, third - s) - 0.075);
			float row = mod(q.y, spring / 3.0);
			d = min(d, min(row, spring / 3.0 - row) - 0.06);
			n = h1(id * 7.0 + vec2(floor((q.x + wide * 0.5 - 0.30) / third), floor(q.y / (spring / 3.0)) + 20.0));
		}
	} else {
		n = h1(id + vec2(sign(q.x) + 60.0, 2.0)) * 0.8;
	}
	d = min(d, min(p.x, whole.x - p.x) - 0.30);
	d = min(d, whole.y - p.y - 0.45);
	pane = vec2(n, color);
	return d;
}
