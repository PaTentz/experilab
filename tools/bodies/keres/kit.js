// What Keres is sculpted and drawn with (keres.js puts her together). Metres of someone 1.8 m tall; she looks along -Z, up is Y, her right is +X.
//   form(...)   a soft living shape: rows of cross sections and muscles, melted into one skin; pale shell and seams are drawn on it, with no step
//   shard(...)  a sharp plate that lies on such a shape: any outline, folded along a ridge
//   fang(...)   a blade of armour that stands by itself: two sharp edges, a ridge on both sides, a point
//   slit(...)   a small light
// Each gives a part: { m: its mesh, mat: what it is made of, moves: which bones carry it, and how it is drawn }.
const K = require('../player/kit.js'), { S, D, V, clamp, bag, put, mesh, table } = K;
const { sin, cos, abs, pow, PI, max, min, hypot, sign, sqrt, atan2, floor, ceil } = Math, TAU = PI * 2;
const mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
const smin = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return min(a, b) - h * h * k * .25; }, smax = (a, b, k) => -smin(-a, -b, k);
const add3 = (...v) => v.reduce(V.add), mul = V.mul, sub = V.sub, norm = V.norm, len = V.len, dot = V.dot, cross = V.cross, lerp = V.lerp;
// what a part is made of (the order of the paints in assets/materials/keres/body.tres)
const SKIN = 0, PLATE = 1, STEEL = 2, EMBER = 3, MASK = 4, EYES = 5, CAP = 6, PALE = 7;

// ================================================================ soft shapes
// Cross sections, one above the other: rows of [y, right, left, front, back, middle x, middle z]. Gives p => how far outside it p is.
const sections = rows => { const y0 = rows[0][0], y1 = rows[rows.length - 1][0]; return p => {
	const [r, l, f, k, cx = 0, cz = 0] = table(rows, clamp(p[1], y0, y1)), x = p[0] - cx, z = p[2] - cz, q = hypot(x / (x > 0 ? r : l), z / (z < 0 ? f : k)), h = hypot(x, z);
	const side = q > 1e-6 ? h * (1 - 1 / q) : -min(r, f), end = max(y0 - p[1], p[1] - y1);
	return end > 0 && side > 0 ? hypot(side, end) : max(side, end);
}; };
// Muscles melted together (S.muscle, S.ball): p => how far outside. mirror: also on the other side.
const muscles = (list, mirror = false) => p => S.field(list, p, mirror);
const melt = (k, ...fs) => p => fs.reduce((d, f) => smin(d, f(p), k), 9);
// The skin over f, as fine as `cell`.
const form = (f, lo, hi, cell, o = {}) => { const m = D.solid(f, lo, hi, cell); return { m, mat: SKIN, f, ...o }; };
// Where that skin is: a = the way round it (0 = its front, + = to its right), y = how high, off = how far off it.
const onto = (f, mid = () => [0, 0], far = .30) => (a, y, off = 0) => {
	const [cx, cz] = mid(y), dx = sin(a), dz = -cos(a), at = r => [cx + dx * r, y, cz + dz * r]; let r = far;
	while (r > 0 && f(at(r)) > off) r -= .006;
	let lo = max(r, 0), hi = lo + .006; for (let i = 0; i < 9; i++) { const h = (lo + hi) / 2; f(at(h)) > off ? hi = h : lo = h; }
	return at((lo + hi) / 2);
};
const down = at => (a, d, off = 0) => at(a, -d, off);   // (for a limb: d = how far down from its joint)

// ================================================================ what is drawn on a skin, in its own flat map: [the way round (radians), how high or how far down]
// A soft closed or open line through these places.
const curve = (pts, closed = false, n = 7) => { const o = [], N = pts.length, g = i => closed ? pts[(i + N) % N] : pts[clamp(i, 0, N - 1)]; for (let i = 0; i < (closed ? N : N - 1); i++) for (let k = 0; k < n; k++) { const t = k / n, [a, b, c, d] = [g(i - 1), g(i), g(i + 1), g(i + 2)]; o.push([0, 1].map(j => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t))); } if (!closed) o.push(pts[N - 1]); return o; };
const toLine = (x, y, a, b) => { const dx = b[0] - a[0], dy = b[1] - a[1], t = clamp(((x - a[0]) * dx + (y - a[1]) * dy) / max(dx * dx + dy * dy, 1e-12), 0, 1); return [hypot(x - a[0] - dx * t, y - a[1] - dy * t), t]; };
// The flat map of a limb or a trunk: p => [way round * how thick it is there (metres), y]. r: how thick it is, about (a number, or y => number).
const flat = (mid = () => [0, 0], r = .06) => { const R = typeof r === 'function' ? r : () => r; return { of: p => { const [cx, cz] = mid(p[1]); return [atan2(p[0] - cx, -(p[2] - cz)), p[1]]; }, R }; };
// Fields of pale shell: each a closed outline [[a, y], ...] (soft: true = rounded through its corners). Gives p => metres inside (+) or outside (-) the nearest. both: also mirrored (a and -a)
function fields(map, outlines, o = {}) {
	const list = outlines.flatMap(q => { const pts = (q.soft ?? o.soft ?? true) ? curve(q.pts ?? q, true) : (q.pts ?? q); return (q.both ?? o.both) ? [pts, pts.map(([a, y]) => [-a, y])] : [pts]; }).map(pts => ({ pts, lo: min(...pts.map(p => p[1])), hi: max(...pts.map(p => p[1])) }));
	return p => {
		const [a, y] = map.of(p), R = map.R(p[1]); let best = -1;
		for (const { pts, lo, hi } of list) {
			if (y < lo - .02 || y > hi + .02) continue;
			for (const turn of [0, TAU, -TAU]) {
				let inside = false, d = 9; const x = (a + turn) * R;
				for (let i = 0, j = pts.length - 1; i < pts.length; j = i++) { const A = [pts[i][0] * R, pts[i][1]], B = [pts[j][0] * R, pts[j][1]]; if ((A[1] > y) !== (B[1] > y) && x < (B[0] - A[0]) * (y - A[1]) / (B[1] - A[1]) + A[0]) inside = !inside; d = min(d, toLine(x, y, A, B)[0]); }
				best = max(best, inside ? d : -d);
			}
		}
		return best;
	};
}
// Seams: each { pts: [[a, y], ...], w: half its width (metres), thin at both ends unless even: true, soft: false = straight }. Gives p => metres inside the line (+) or away from it (-).
function seams(map, lines, o = {}) {
	const list = lines.flatMap(l => { const q = Array.isArray(l) ? { pts: l } : l, pts = (q.soft ?? true) ? curve(q.pts) : q.pts, one = p => ({ pts: p, w: q.w ?? o.w ?? .0011, even: q.even ?? o.even }); return (q.both ?? o.both) ? [one(pts), one(pts.map(([a, y]) => [-a, y]))] : [one(pts)]; }).map(l => ({ ...l, lo: min(...l.pts.map(p => p[1])), hi: max(...l.pts.map(p => p[1])) }));
	return p => {
		const [a, y] = map.of(p), R = map.R(p[1]); let best = -1;
		for (const l of list) { if (y < l.lo - .01 || y > l.hi + .01) continue; const n = l.pts.length - 1; for (const turn of [0, TAU, -TAU]) for (let i = 0; i < n; i++) { const [d, t] = toLine((a + turn) * R, y, [l.pts[i][0] * R, l.pts[i][1]], [l.pts[i + 1][0] * R, l.pts[i + 1][1]]), k = (i + t) / n; best = max(best, l.w * (l.even ? 1 : pow(sin(PI * clamp(k, .02, .98)), .6)) - d); } }
		return best;
	};
}

// ================================================================ sharp plates
// A plate on `at`: outline = its corners in order [way round, how high / how far down, off (metres, default o.lift)], ridge = the fold inside it, from its top end to its bottom
// end, [.., .., off (default o.fold)]. It is flat between the ridge and each side of the outline, bent only as the body under it bends.
// o: lift .004, fold .016, th = how thick it looks (default: down into what it lies on, so nothing shows under its edge; give a small one to a plate that stands off), mat, moves, deg = bends sharper than this are drawn as an edge (12), fine = .022, glint = how strong the pale lines are along its upper and outer edges (1; 0 = none: small plates, and most of the lower ones)
function shard(at, outline, ridge, o = {}) {
	const lift = o.lift ?? .004, fold = o.fold ?? .016, O = outline.map(q => [q[0], q[1], q[2] ?? lift]), R = ridge.map(q => [q[0], q[1], q[2] ?? fold]), P = q => at(q[0], q[1], q[2]);
	const near = (list, r) => { const c = P(r); let b = 0, d = 9; list.forEach((q, i) => { const e = len(sub(P(q), c)); if (e < d) { d = e; b = i; } }); return b; }, i0 = near(O, R[0]), i1 = R.length > 1 ? near(O, R[R.length - 1]) : i0;
	const chain = way => { const c = [O[i0]]; let i = i0; do { i = (i + way + O.length) % O.length; c.push(O[i]); } while (i !== i1); return c; };
	const along = c => { const d = [0]; for (let i = 1; i < c.length; i++) d.push(d[i - 1] + len(sub(P(c[i]), P(c[i - 1])))); const l = d[d.length - 1] || 1; return d.map(x => x / l); };
	const tris = [], strip = c => { const a = along(c), r = along(R); let i = 0, j = 0; while (i < c.length - 1 || j < R.length - 1) { if (j >= R.length - 1 || (i < c.length - 1 && a[i + 1] <= r[j + 1])) { tris.push([R[j], c[i], c[i + 1]]); i++; } else { tris.push([R[j], c[i], R[j + 1]]); j++; } } };
	strip(chain(1)); strip(chain(-1));
	let long = 0; for (const t of tris) for (let k = 0; k < 3; k++) long = max(long, len(sub(P(t[k]), P(t[(k + 1) % 3]))));
	const n = max(ceil(long / (o.fine ?? .022)), 1), b = bag(), mid = P(lerp(R[0], R[R.length - 1], .5)), hub = o.hub ?? (() => { const q = lerp(R[0], R[R.length - 1], .5); return at(q[0], q[1], -.03); })();
	const out = c => o.out ? o.out(c) : sub(c, hub);
	for (const [A, B, C] of tris) {
		if (len(cross(sub(P(B), P(A)), sub(P(C), P(A)))) < 1e-7) continue;
		const g = (i, j) => P(add3(A, mul(sub(B, A), i / n), mul(sub(C, A), j / n)));
		for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) { const t = [g(i, j), g(i + 1, j), g(i, j + 1)], c = mul(add3(...t), 1 / 3); put(b, t, [[0], [0], [0]], out(c)); if (j < n - i - 1) { const u = [g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)]; put(b, u, [[0], [0], [0]], out(c)); } }
	}
	// its thickness, and where its edges catch light
	const th = o.th ?? lift + .0035, lines = [], fine = c => { const r = []; for (let i = 0; i + 1 < c.length; i++) for (let k = 0; k < n; k++) r.push(P(lerp(c[i], c[i + 1], k / n))); r.push(P(c[c.length - 1])); return r; };
	const ring = fine([...O, O[0]]);
	for (let i = 0; i + 1 < ring.length; i++) { const p = ring[i], q = ring[i + 1], w = norm(out(lerp(p, q, .5))); put(b, [p, q, sub(q, mul(w, th)), sub(p, mul(w, th))], [[0], [0], [0], [0]], sub(lerp(p, q, .5), mid)); }
	if (o.glint !== 0) {
		for (let i = 0; i < O.length; i++) { const l = fine([O[i], O[(i + 1) % O.length]]), e = norm(sub(l[l.length >> 1], mid)), up = step(-.05, .70, e[1] * .85 + .35 * abs(e[0])); if (up > .1) lines.push({ pts: l, w: (o.glint ?? 1) * .0026 * up }); }   // (only what looks up or outward: the rest melts into the black)
		if (R.length > 1 && long > .07) lines.push({ pts: fine(R), w: (o.glint ?? 1) * .0010 });
	}
	return { m: mesh(b, o.deg ?? 12), mat: o.mat ?? PLATE, moves: o.moves, lines, ...(o.part || {}) };
}
// A blade of armour by itself: through pts (from its root to its point), w = half its width at each, t = half its thickness (at each, or one number), flat = the way its broad side looks. blunt: cut off at its end
function fang(pts, w, t, side, o = {}) {
	const n = o.n ?? 6, W = [], T = [], Q = [], c = pts.length === 3 ? S.bez(...pts, n) : pts, at = (a, k) => { if (!Array.isArray(a)) return a; const x = k * (a.length - 1), i = min(floor(x), a.length - 2); return mix(a[i], a[i + 1], x - i); };
	c.forEach((p, i) => { const k = i / (c.length - 1), d = norm(sub(c[min(i + 1, c.length - 1)], c[max(i - 1, 0)])), z = norm(sub(side, mul(d, dot(side, d)))), x = cross(d, z), a = max(at(w, k), .0006), e = max(at(t, k), .0005); W.push([add3(p, mul(x, a)), add3(p, mul(x, -a))]); T.push([add3(p, mul(z, e)), add3(p, mul(z, -e))]); });
	const b = bag(); K.loft(b, c.map((_, i) => [W[i][0], T[i][0], W[i][1], T[i][1]]), { ringRed: c.map(() => 0) });
	const g = o.glint ?? 1, m = W[W.length >> 1], upper = m[0][1] >= m[1][1] ? 0 : 1, lines = g ? [{ pts: W.map(x => x[upper]), w: .0020 * g }] : [];   // (its upper edge only)
	return { m: mesh(b, o.deg ?? 12), mat: o.mat ?? PLATE, moves: o.moves, lines, ...(o.part || {}) };
}
// Any faces of your own (a bag, or a mesh that is done) as a part.
const part = (b, mat, o = {}) => ({ m: b.f ? mesh(b, o.deg ?? 12) : b, mat, ...o });
// A round bar through these points.
const bar = (pts, r, mat = STEEL, o = {}) => ({ m: S.tube(pts, Array.isArray(r) ? r : pts.map(() => r), o.sides ?? 6, 1), mat, ...o });
// A small light: a flat slit of it from a to b, w half wide, on a surface that looks along `way`.
function slit(a, b, w, way, o = {}) { const d = norm(sub(b, a)), z = norm(sub(way, mul(d, dot(way, d)))), x = cross(d, z), g = bag(), q = (k, s, h) => add3(lerp(a, b, k), mul(x, w * s), mul(z, h)), H = o.h ?? .0012; const top = [q(0, 0, H), q(.3, 1, H), q(.7, 1, H), q(1, 0, H), q(.7, -1, H), q(.3, -1, H)]; put(g, top.slice(0, 4), [[0], [0], [0], [0]], z); put(g, [top[0], top[3], top[4], top[5]], [[0], [0], [0], [0]], z); return { m: mesh(g, 30), mat: EMBER, moves: o.moves }; }
const flip = q => ({ ...q, m: S.flipX(q.m), lines: q.lines?.map(l => ({ ...l, pts: l.pts.map(p => [-p[0], p[1], p[2]]) })), ...(q.pale ? { pale: p => q.pale([-p[0], p[1], p[2]]) } : {}), ...(q.ink ? { ink: p => q.ink([-p[0], p[1], p[2]]) } : {}), ...(q.tone ? { tone: (p, n, t) => q.tone([-p[0], p[1], p[2]], [-n[0], n[1], n[2]], t) } : {}) });
const both = (...list) => list.flat().flatMap(q => [q, flip(q)]);
// Which bones: carried([part, ...], 'thigh') or (.., 'pelvis', 'waist', p => share of the second)
// `moves` can also be p => [bone, other bone, share of the second], for a skin that several bones carry.
const carried = (list, a, b = a, w = () => 0) => list.flat().map(q => q.moves ? q : ({ ...q, moves: [a, b, w] }));

module.exports = { K, S, D, V, clamp, bag, put, mesh, table, loft: K.loft, shell: K.shell, sin, cos, abs, pow, PI, TAU, max, min, hypot, sign, sqrt, atan2, mix, step, smin, smax, add3, mul, sub, norm, len, dot, cross, lerp,
	SKIN, PLATE, STEEL, EMBER, MASK, EYES, CAP, PALE, sections, muscles, melt, form, onto, down, curve, flat, fields, seams, shard, fang, part, bar, slit, flip, both, carried };
