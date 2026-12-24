// What the bodies drawn as a comic are built with: the sculptor's shapes (tools/bodies/sculpt.js) plus straps, rings, boxes, and which material each part is.
// A point's colour says: [how much it swells (0..1, the shader's `swell`), how much light reaches it, how deep in a hole it is (drawn black), its material / 10].
const S = require('../bodies/sculpt.js');
const { V, MEAT, BONE, muscle, ball, hole, tube, spike, bez, flipX, both, join, rnd, field } = S;
const clamp = (x, a, b) => Math.min(Math.max(x, a), b), mix = (a, b, t) => a + (b - a) * t;
// This part is of that material (its place in the list `paints`, 0..7).
const tag = (m, id) => { m.C = m.C.map(c => [0, c[1], 0, id / 10]); return m; };
// Soft shapes melted into one skin. cell = how fine (metres). o: mirror = also on the other side (x), id = its material, swell = how much of the shader's swelling it takes (a number, or p => number)
const skin = (shapes, cell, o = {}) => { const m = S.skin(shapes, cell, o.mirror); m.C = m.C.map((c, i) => [typeof o.swell === 'function' ? o.swell(m.P[i]) : o.swell ?? 0, c[1], c[3], (o.id ?? 0) / 10]); return m; };
// A round bar through these points, as thick as `r` (one number, or one for each point).
const bar = (pts, r, id, o = {}) => tag(tube(pts, Array.isArray(r) ? r : Array(pts.length).fill(r), o.sides ?? 7, BONE, { ao: 1, ...o }), id);
// A flat strap through these points, `w` half wide.
const strap = (pts, w, id, o = {}) => bar(pts, w, id, { sides: 6, flat: 0.2, up: [1, 0.1, 0.1], ...o });
// A band round what `shapes` make, at height y, `w` half high. o: c = [x, z] its middle, lean, off (over the skin), thick, n; .front = where its front is
function band(shapes, y, w, id, o = {}) {
	const pts = [], n = o.n || 30, c = o.c || [0, 0];
	for (let i = 0; i <= n; i++) {
		const a = i / n * Math.PI * 2, d = [Math.sin(a), 0, -Math.cos(a)]; let r = 0.02;
		while (r < (o.far ?? 0.9) && field(shapes, [c[0] + d[0] * r, y + (o.lean || 0) * d[2] * r, c[1] + d[2] * r], o.mirror) < 0) r += 0.006;
		r += o.off ?? 0.008; pts.push([c[0] + d[0] * r, y + (o.lean || 0) * d[2] * r, c[1] + d[2] * r]);
	}
	const t = o.thick || 0.011, m = bar(pts, t, id, { sides: 6, flat: w / t, up: [0, 1, 0], ao: 0.95 }); m.front = pts[0]; return m;
}
// A closed ring of bar: a circle of radius R, or a frame w by h (half sizes), standing in the plane of x and y.
const circle = (c, R, r, id, x = [1, 0, 0], y = [0, 1, 0], n = 16) => bar(Array.from({ length: n + 1 }, (_, i) => { const a = i / n * Math.PI * 2; return V.add(c, V.add(V.mul(x, Math.cos(a) * R), V.mul(y, Math.sin(a) * R))); }), r, id, { sides: 6 });
const frame = (c, w, h, r, id, x = [1, 0, 0], y = [0, 1, 0]) => { const p = [[-w, -h], [w, -h], [w, h], [-w, h], [-w, -h]], q = []; for (let i = 0; i < 4; i++) for (let k = 0; k < 4; k++) { const t = k / 4; q.push(V.add(c, V.add(V.mul(x, mix(p[i][0], p[i + 1][0], t)), V.mul(y, mix(p[i][1], p[i + 1][1], t))))); } q.push(q[0]); return bar(q, r, id, { sides: 6 }); };
// A box with its corners off a little; size = [x, y, z] whole.
function box(c, size, id, o = {}) {
	const h = size.map(x => x / 2), P = [], N = [], C = [], UV = [], idx = [], X = o.x ?? [1, 0, 0], Y = o.y ?? [0, 1, 0], Z = V.cross(X, Y);
	for (const [a, b, d, s] of [[0, 1, 2, 1], [0, 1, 2, -1], [1, 2, 0, 1], [1, 2, 0, -1], [2, 0, 1, 1], [2, 0, 1, -1]]) {
		const at = P.length, n = [0, 0, 0]; n[d] = s;
		for (const [u, v] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) { const p = [0, 0, 0]; p[a] = u * h[a]; p[b] = v * h[b]; p[d] = s * h[d]; const w = q => V.add(V.add(V.mul(X, q[0]), V.mul(Y, q[1])), V.mul(Z, q[2])); P.push(V.add(c, w(p))); N.push(w(n)); C.push([0, 1, 0, id / 10]); UV.push([0, 0]); }
		s > 0 ? idx.push(at, at + 2, at + 1, at, at + 3, at + 2) : idx.push(at, at + 1, at + 2, at, at + 2, at + 3);
	}
	return { P, N, UV, C, idx };
}
// A ball that is only looked at (an eye): r = radius (one, or [x, y, z]).
function eye(c, r, id, o = {}) {
	const R = Array.isArray(r) ? r : [r, r, r], n = o.n ?? 14, m = o.m ?? 10, P = [], N = [], C = [], UV = [], idx = [];
	for (let j = 0; j <= m; j++) for (let i = 0; i <= n; i++) { const a = i / n * Math.PI * 2, b = j / m * Math.PI, d = [Math.sin(b) * Math.cos(a), Math.cos(b), Math.sin(b) * Math.sin(a)]; P.push([c[0] + d[0] * R[0], c[1] + d[1] * R[1], c[2] + d[2] * R[2]]); N.push(V.norm([d[0] / R[0], d[1] / R[1], d[2] / R[2]])); C.push([0, 1, 0, id / 10]); UV.push([0, 0]); }
	for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) { const a = j * (n + 1) + i, b = a + n + 1; idx.push(a, a + 1, b, a + 1, b + 1, b); }
	return { P, N, UV, C, idx };
}
// This piece again, on the other side: it takes the same drawing (so the sheet stays small).
const mirrored = of => ({ mirrored: of });
const scaled = (m, k) => { m.P = m.P.map(p => V.mul(p, k)); return m; };
module.exports = { ...S, tag, skin, bar, strap, band, circle, frame, box, eye, mirrored, scaled, clamp, mix };
