// Windbag's skin: one bag of it, sewn up, with nails in it, in three shapes: empty on the floor (the mesh itself: what's left of him when he's dead), at rest
// (a sack that sags) and full (a ball). Every point of it is a place on a round thing (u); each shape says where that place is. Metres; he looks along -Z, up is Y,
// the floor is 0. Drawn at rest, twice: here with its folds, in windbag_taut.js without them.
//   bash tools/bodies/windbag_skin.sh
const { V, tag, tube, BONE, clamp, mix, both } = require('../comic/kit.js');
const SKIN = 0, THREAD = 1, RUST = 2, TAU = Math.PI * 2, RAD = Math.PI / 180;
const step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, bump = (d, w) => Math.exp(-(d * d) / (w * w));
let seed = 77; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const dir = (deg, t) => [Math.sin(t * Math.PI) * Math.sin(deg * RAD), Math.cos(t * Math.PI), -Math.sin(t * Math.PI) * Math.cos(deg * RAD)];   // (deg: 0 = his front, 90 = his right; t: 0 = the top, 1 = under him)
const turn = (a, b) => { let d = (a - b) % 360; if (d > 180) d -= 360; if (d < -180) d += 360; return d; };
const far = (a, b) => Math.acos(clamp(V.dot(a, b), -1, 1));

// ---- at rest: a pear standing on the floor. [t, how wide, how high]
const PEAR = [[0, 0, 2.48], [0.05, 0.15, 2.42], [0.11, 0.25, 2.28], [0.19, 0.43, 2.07], [0.28, 0.72, 1.82], [0.38, 1.00, 1.48], [0.50, 1.19, 1.09], [0.62, 1.29, 0.70], [0.73, 1.30, 0.35], [0.84, 1.10, 0.10], [0.92, 0.61, 0.012], [1, 0, 0]];
function pear(t) {
	let i = 0; while (i < PEAR.length - 2 && t > PEAR[i + 1][0]) i++;
	const [a, b, c, d] = [PEAR[Math.max(i - 1, 0)], PEAR[i], PEAR[i + 1], PEAR[Math.min(i + 2, PEAR.length - 1)]], q = (t - b[0]) / (c[0] - b[0]);
	return [1, 2].map(k => { const h = c[0] - b[0], m0 = i === 0 ? (k === 1 ? 2.4 : 0) : (c[k] - a[k]) / (c[0] - a[0]), m1 = i === PEAR.length - 2 ? (k === 1 ? -8 : 0) : (d[k] - b[k]) / (d[0] - b[0]); return (2 * q ** 3 - 3 * q * q + 1) * b[k] + (q ** 3 - 2 * q * q + q) * h * m0 + (3 * q * q - 2 * q ** 3) * c[k] + (q ** 3 - q * q) * h * m1; });
}
// Its folds, where the flesh above hangs over the flesh below: from, to (degrees), how high, how far its middle hangs down (metres), how deep, how wide.
const FOLDS = [
	[-50, 46, 0.88, 0.14, 0.15, 0.085], [-34, 52, 1.76, -0.07, 0.08, 0.055],
	[30, 84, 1.38, 0.18, 0.13, 0.08], [74, 150, 1.57, 0.18, 0.11, 0.075], [66, 172, 1.14, 0.24, 0.15, 0.095], [84, 160, 0.64, 0.15, 0.12, 0.085],
	[-84, -28, 1.33, 0.16, 0.13, 0.08], [-150, -72, 1.66, 0.16, 0.10, 0.07], [-172, -66, 1.22, 0.26, 0.15, 0.095], [-166, -92, 0.72, 0.15, 0.12, 0.085],
	[150, 216, 1.80, 0.13, 0.09, 0.06], [160, 224, 0.82, 0.17, 0.13, 0.085],
];
const LEAN = y => 0.07 * Math.sin(y * 1.9) - 0.05 * step(1.5, 2.3, y);   // (it hangs a little to one side)
const foldAt = (f, deg) => { const q = turn(deg, f[0]) / turn(f[1], f[0]); return q < 0 || q > 1 ? null : { q, y: f[2] - f[3] * (1 - (2 * q - 1) ** 2), e: Math.pow(1 - Math.abs(2 * q - 1) ** 3, 0.8) }; };
// Pleats that run down from the rope: [degrees, how far down (t), how deep]
const PLEATS = [[-8, 0.24, 0.07], [22, 0.30, 0.09], [47, 0.22, 0.06], [68, 0.34, 0.10], [97, 0.26, 0.07], [124, 0.35, 0.09], [150, 0.23, 0.07], [177, 0.36, 0.10], [204, 0.25, 0.07], [231, 0.33, 0.09], [262, 0.23, 0.06], [286, 0.36, 0.10], [312, 0.25, 0.08], [336, 0.31, 0.08]];
// Its seams: down from the rope at these degrees; and one round it, aslant (`belt`: how far down it is there).
const SEAMS = [68, -70, 179], belt = deg => 0.665 + 0.125 * Math.sin((deg + 42) * RAD) + 0.008 * Math.sin(deg * RAD * 5);
// Where his face is: [degrees, t]
const EYE = [13.5, 0.375], MOUTH = [0, 0.487], CHEEK = [31, 0.515];

// Where the nails push at it from inside.
const NAILS = (() => {
	const out = [], n = 104, g = Math.PI * (3 - Math.sqrt(5));
	for (let i = 0; i < n; i++) {
		const y = 1 - 2 * (i + 0.5) / n, a = i * g + 0.4, t = Math.acos(y) / Math.PI + (rnd() - 0.5) * 0.02, deg = (a / RAD) % 360 + (rnd() - 0.5) * 5, d = turn(deg, 0);
		if (t < 0.13 || t > 0.86 || Math.abs(d) < 43 - 60 * Math.max(t - 0.62, 0) && t > 0.27 && t < 0.70) continue;
		if (SEAMS.some(s => Math.abs(turn(deg, s)) * Math.sin(t * Math.PI) < 5.5) || Math.abs(t - belt(deg)) < 0.028) continue;
		out.push({ u: dir(deg, t), long: 0.86 + rnd() * 0.34, lean: [(rnd() - 0.5) * 0.45, (rnd() - 0.5) * 0.45], bend: [(rnd() - 0.5) * 0.09, (rnd() - 0.5) * 0.09], spin: rnd() * 6 });
	}
	return out;
})();

function rest(u) {
	const t = Math.acos(clamp(u[1], -1, 1)) / Math.PI, deg = Math.atan2(u[0], -u[2]) / RAD, a = deg * RAD, [r, y] = pear(t), [r1, y1] = pear(Math.min(t + 0.004, 1)), [r0, y0] = pear(Math.max(t - 0.004, 0));
	const along = Math.hypot(r1 - r0, y1 - y0) || 1, nr = -(y1 - y0) / along, ny = (r1 - r0) / along, down = Math.max(Math.abs(y1 - y0) / along, 0.35), side = Math.sin(t * Math.PI);
	let d = 0, dark = 0;
	const soft = step(0.02, 0.10, t) * step(0.97, 0.86, t);
	for (const f of FOLDS) { const h = foldAt(f, deg); if (!h) continue; const s = (y - h.y) / down, w = f[5], v = Math.exp(-Math.abs(s) / w * (s > 0 ? 1.5 : 0.9)); d += h.e * f[4] * (-v + 0.85 * bump(s - w * 1.7, w * 1.35)); dark = Math.max(dark, h.e * bump(s + w * 0.15, w * 0.6)); }
	for (const [pd, pt, pw] of PLEATS) { const s = turn(deg, pd) * RAD * r, w = 0.02 + r * 0.05, e = step(pt, pt * 0.35, t) * step(0, 0.05, t); d += -pw * e * Math.exp(-Math.abs(s) / w) + pw * 0.35 * e * (bump(s - w * 2.4, w * 1.6) + bump(s + w * 2.4, w * 1.6)); dark = Math.max(dark, e * bump(s, w * 0.7)); }
	for (const s0 of SEAMS) { const s = turn(deg, s0) * RAD * Math.max(r, 0.05), e = step(0.05, 0.12, t) * (s0 === 179 ? step(0.98, 0.90, t) : step(belt(s0) + 0.02, belt(s0) - 0.01, t)); d += e * (-0.075 * Math.exp(-Math.abs(s) / 0.05) + 0.035 * (bump(s - 0.13, 0.08) + bump(s + 0.13, 0.08))); dark = Math.max(dark, 0.7 * e * bump(s, 0.03)); }
	{ const s = (t - belt(deg)) * 3.4; d += -0.075 * Math.exp(-Math.abs(s) / 0.05) + 0.03 * (bump(s - 0.13, 0.08) + bump(s + 0.13, 0.08)); dark = Math.max(dark, 0.7 * bump(s, 0.03)); }
	for (const n of NAILS) { const k = far(u, n.u) * 1.25; if (k < 0.4) d += 0.055 * Math.exp(-k / 0.055) + 0.02 * bump(k, 0.12); }
	// his face: two holes for his eyes under a roll of brow, cheeks that hang, a mouth pulled together
	if (Math.abs(deg) < 80) {
		const at = ([dg, tt], s = 1) => Math.hypot(turn(deg, dg * s) * RAD * r, (t - tt) * 3.1);
		for (const s of [1, -1]) { const e = at(EYE, s), c = at(CHEEK, s); d += -0.10 * bump(e, 0.12) + 0.17 * bump(c, 0.20); dark = Math.max(dark, 0.55 * bump(e, 0.10)); }
		const m = at(MOUTH), ring = Math.atan2(turn(deg, 0) * RAD * r, (t - MOUTH[1]) * 3.1), cut = Math.pow(Math.abs(Math.cos(ring * 5.5)), 5); d += 0.10 * bump(m, 0.17) - 0.045 * cut * bump(m - 0.20, 0.10); dark = Math.max(dark, 0.6 * cut * bump(m - 0.19, 0.08));
		d += 0.075 * bump((t - 0.315) * 3.1, 0.085) * step(36, 20, Math.abs(deg));   // (the roll of his brow)
	}
	d *= soft;
	return { p: [(r + d * nr) * Math.sin(a) * 1.05 + LEAN(y), Math.max(y + d * ny, 0), -(r + d * nr) * Math.cos(a) * 0.97], dark };
}

// ---- full: a ball, pulled in where it's sewn, at his mouth and under the rope, and out to a point at each nail
function full(u) {
	const t = Math.acos(clamp(u[1], -1, 1)) / Math.PI, deg = Math.atan2(u[0], -u[2]) / RAD, R = 2.3, side = Math.sin(t * Math.PI);
	let d = 0;
	for (const s0 of SEAMS) { const s = turn(deg, s0) * RAD * side * R, e = step(0.02, 0.10, t) * (s0 === 179 ? step(0.98, 0.90, t) : step(belt(s0) + 0.02, belt(s0) - 0.01, t)); d += -0.15 * e * Math.exp(-Math.abs(s) / 0.16); }
	d += -0.15 * Math.exp(-Math.abs(t - belt(deg)) * Math.PI * R / 0.16);
	d += -0.26 * Math.exp(-t * Math.PI * R / 0.30);
	for (const n of NAILS) { const k = far(u, n.u) * R; if (k < 1.2) d += 0.15 * Math.exp(-k / 0.13); }
	const at = ([dg, tt], s = 1) => far(u, dir(dg * s, tt)) * R, m = at(MOUTH);
	d += -0.20 * Math.exp(-m / 0.22) + 0.07 * bump(m - 0.36, 0.2); for (const s of [1, -1]) d += -0.05 * bump(at(EYE, s), 0.20) + 0.10 * bump(at([22, 0.52], s), 0.42);
	return { p: [u[0] * (R + d) * 1.06, 2.2 + u[1] * (R + d) * 0.96, u[2] * (R + d)], dark: 0 };
}

// ---- empty: flat on the floor, its rim in tongues, folds running out from its middle
const TONGUES = [[0, 0.20, 30], [92, 0.34, 26], [-94, 0.30, 26], [146, 0.42, 20], [-150, 0.46, 20], [48, 0.08, 20], [-46, 0.10, 22], [180, 0.10, 20]];
const CREASES = [[14, 0.13], [38, 0.17], [66, 0.12], [101, 0.20], [128, 0.14], [158, 0.18], [186, 0.13], [214, 0.19], [243, 0.12], [268, 0.18], [297, 0.13], [325, 0.17], [348, 0.12]];
function empty(u) {
	const t = Math.acos(clamp(u[1], -1, 1)) / Math.PI, deg = Math.atan2(u[0], -u[2]) / RAD, a = deg * RAD;
	let rim = 1.42 + 0.05 * Math.sin(a * 7 + 1) + 0.035 * Math.sin(a * 12); for (const [d0, k, w] of TONGUES) rim += k * bump(turn(deg, d0), w);
	const over = t < 0.5, s = clamp(over ? t / 0.5 : (1 - t) / 0.5, 0, 1), r = rim * Math.pow(s, 0.92), edge = Math.sqrt(Math.max(1 - s ** 6, 0));
	if (!over) return { p: [r * Math.sin(a), 0.004 + 0.035 * (1 - edge), -r * Math.cos(a)], dark: 0 };
	let y = 0.05 + 0.17 * bump(r, 0.62) + 0.05 * Math.sin(r * 4.2 + Math.sin(a * 2) * 1.3) ** 2, dark = 0;
	for (const [d0, h] of CREASES) { const bent = d0 + 13 * Math.sin(r * 2.3 + d0), q = turn(deg, bent) * RAD * Math.max(r, 0.12), w = 0.055 + r * 0.045, e = step(0.1, 0.5, r) * step(rim * 1.02, rim * 0.72, r) * (0.75 + 0.25 * Math.sin(r * 6 + d0)); y += h * e * Math.exp(-Math.abs(q) / w); }
	for (const s0 of [1, -1]) { const k = far(u, dir(EYE[0] * s0, EYE[1])); y += 0.05 * bump(k - 0.13, 0.07); }
	return { p: [r * Math.sin(a), 0.035 + y * edge, -r * Math.cos(a)], dark };
}

const SHAPES = { rest, full, empty }, frames = new Map();
// A place on a shape: where it is, which way is out, and which way is round him.
function frame(u, how) {
	const key = how + u.map(x => x.toFixed(6)).join(); if (frames.has(key)) return frames.get(key);
	const f = SHAPES[how], e1 = V.norm(Math.abs(u[1]) > 0.9999 ? [1, 0, 0] : V.cross(u, [0, 1, 0])), e2 = V.norm(V.cross(e1, u)), h = 0.012, q = (e, k) => f(V.norm(V.add(u, V.mul(e, k)))).p;
	const at = f(u), a = V.sub(q(e1, h), q(e1, -h)), b = V.sub(q(e2, h), q(e2, -h)); let n = V.norm(V.cross(a, b)); if (V.dot(V.cross(e1, e2), u) < 0) n = V.mul(n, -1);
	const x = V.norm(V.sub(a, V.mul(n, V.dot(a, n)))), o = { p: at.p, n, x, y: V.cross(n, x), dark: at.dark }; frames.set(key, o); return o;
}
const put = (o, q, k = 1) => V.add(o.p, V.add(V.add(V.mul(o.x, q[0] * k), V.mul(o.y, q[1] * k)), V.mul(o.n, q[2] * k))), lay = (o, q) => V.norm(V.add(V.add(V.mul(o.x, q[0]), V.mul(o.y, q[1])), V.mul(o.n, q[2])));

// ---- the round thing: finer where his face is
function ball(n) {
	const g = (1 + Math.sqrt(5)) / 2, c = [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]], F = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]];
	const U = [], idx = [], had = new Map(), add = p => { const q = V.norm(p), k = q.map(x => Math.round(x * 1e5)).join(); if (!had.has(k)) { had.set(k, U.length); U.push(q); } return had.get(k); };
	for (const [a, b, d] of F) { const at = (i, j) => add(V.add(V.add(V.mul(c[a], n - i - j), V.mul(c[b], i)), V.mul(c[d], j))); for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) { idx.push([at(i, j), at(i + 1, j), at(i, j + 1)]); if (i + j < n - 1) idx.push([at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]); } }
	const nose = dir(0, 0.44);
	return { U: U.map(u => { const a = far(u, nose); if (a < 1e-4 || a > Math.PI - 1e-4) return u; const b = a - 0.30 * Math.sin(a), side = V.norm(V.sub(u, V.mul(nose, V.dot(u, nose)))); return V.norm(V.add(V.mul(nose, Math.cos(b)), V.mul(side, Math.sin(b)))); }), idx };
}

let made = null;
function make() {
	if (made) return made;
	const o = { P: [], N: [], UV: [], C: [], idx: [], rest: null, full: { P: [], N: [] }, empty: { P: [], N: [] } }, b = ball(32);
	const push = (u, how, C) => { for (const [k, to] of [['rest', o], ['full', o.full], ['empty', o.empty]]) { const h = how(frame(u, k), k); to.P.push(h[0]); to.N.push(h[1]); } o.UV.push([0, 0]); o.C.push(C); return o.P.length - 1; };
	const ids = b.U.map(u => push(u, f => [f.p, f.n], [1, clamp(1 - frame(u, 'rest').dark, 0.05, 1), 0, SKIN / 10]));
	for (const t of b.idx) { const [x, y, z] = t.map(i => ids[i]), c = V.cross(V.sub(o.P[y], o.P[x]), V.sub(o.P[z], o.P[x])), m = V.add(V.add(o.N[x], o.N[y]), o.N[z]); V.dot(c, m) > 0 ? o.idx.push(x, z, y) : o.idx.push(x, y, z); }
	// a thing on the skin, made round [0, 0, 0] with out along Z: it goes where its place goes
	const on = (u, m, grow, gone = false) => { const at = o.P.length; m.P.forEach((p, i) => push(u, (f, k) => gone && k === 'empty' ? [put(f, [p[0] * 0.05, p[1] * 0.05, -0.025]), f.n] : [put(f, p, grow[k] ?? 1), lay(f, m.N[i])], m.C[i])); for (const i of m.idx) o.idx.push(at + i); };
	const stitch = (u, way, long) => { const l = long * (0.85 + rnd() * 0.3), s = V.cross([0, 0, 1], way), k = (rnd() - 0.5) * 0.35, d = V.norm(V.add(way, V.mul(s, k))); on(u, tag(tube([[-1, -0.045], [-0.86, 0.028], [-0.3, 0.052], [0.3, 0.052], [0.86, 0.028], [1, -0.045]].map(([x, z]) => V.add(V.mul(d, x * l), [0, 0, z])), [0.026, 0.031, 0.033, 0.033, 0.031, 0.026], 5, BONE, { ao: 1, up: [0, 0, 1] }), THREAD), { full: 1.5 }); };
	for (const s of SEAMS) { const end = s === 179 ? 0.93 : belt(s) - 0.035; let last = null; for (let t = 0.10; t < end; t += 0.002) { const u = dir(s, t), p = frame(u, 'rest').p; if (last && V.len(V.sub(p, last)) < 0.165) continue; last = p; stitch(u, [1, 0, 0], 0.105); } }
	{ let last = null; for (let d = 0; d < 358; d += 0.5) { if (SEAMS.some(s => Math.abs(turn(d, s)) < 5)) continue; const u = dir(d, belt(d)), p = frame(u, 'rest').p; if (last && V.len(V.sub(p, last)) < 0.185) continue; last = p; stitch(u, [0, 1, 0], 0.10); } }
	// the nails: four sides, as smiths made them, their points out
	for (const n of NAILS) {
		const pts = [], rad = [], L = 0.40 * n.long; for (let i = 0; i <= 4; i++) { const t = i / 4; pts.push([n.lean[0] * L * t + n.bend[0] * t * t, n.lean[1] * L * t + n.bend[1] * t * t, -0.10 + (L + 0.10) * t]); rad.push(0.050 * (1 - t * 0.80) * (i === 4 ? 0.35 : 1)); }
		const m = tag(tube(pts, rad, 4, BONE, { ao: 1, up: [Math.sin(n.spin), Math.cos(n.spin), 0.1] }), RUST);
		on(n.u, m, { full: 1.72 }, true); n.at = o.P.length - m.P.length; n.many = m.P.length;
	}
	// (at rest only their points are out: they come out as he fills. Drawn at their whole length.)
	return made = o;
}
exports.build = () => { const m = make(); return { skin: { P: m.P, N: m.N, UV: m.UV, C: m.C, idx: m.idx } }; };
exports.PUT = { dir, frame, pear, LEAN, foldAt, turn, belt, rnd, step, bump, FOLDS, PLEATS, SEAMS, NAILS, EYE, MOUTH, CHEEK, SKIN, THREAD, RUST, RAD };

// What the drawing alone can't say: the same skin in its other two shapes, and where on it his face, his hands, his feet and the rope are in each.
exports.shapes = () => {
	const m = make(), out = { full: m.full, empty: m.empty, rest: { P: m.P.map(p => p.slice()), N: m.N } };
	for (const n of NAILS) { const f = frame(n.u, 'rest'); for (let i = n.at; i < n.at + n.many; i++) out.rest.P[i] = V.sub(out.rest.P[i], V.mul(f.n, 0.40 * n.long - 0.15)); }
	const at = (a, b = a, c = b) => Object.fromEntries([['rest', a], ['full', b], ['empty', c]].map(([k, [d, t]]) => { const f = frame(dir(d, t), k); return [k, { p: f.p, n: f.n }]; }));
	out.places = { knot: at([0, 0.0005]), mouth: at(MOUTH, MOUTH, [0, 0.47]) };
	for (const [k, s] of [['r', 1], ['l', -1]]) { const on = (...p) => at(...p.map(([d, t]) => [d * s, t])); out.places['eye_' + k] = on(EYE); out.places['hand_' + k] = on([84, 0.53], [88, 0.47], [92, 0.47]); out.places['foot_' + k] = on([33, 0.80], [30, 0.80], [147, 0.47]); }
	return out;
};

// ---- the drawing at rest
const big = 0.34;
exports.comic = {
	big, texel: 0.0042, shader: 'drawn_bag',
	ink: { shut: 0.55, black: 0.50, folds: 1.5, forms: 1.0, under: 0.30, nicks: 5, long: 0.030, apart: 0.011, blotch: 0.10, ridge: 1.3, mats: { [THREAD]: { shut: 0, folds: 0, forms: 0, light: -0.02 }, [RUST]: { shut: 0, folds: 0, forms: 0.4 } } },
	pieces: { skin: { hand: (q, S, T) => loose(q, T) } },
	paints: [['735520', 'c9a542', 'ecd680'], ['24140d', '54331f', '80563a'], ['4a2a10', 'a8601f', 'd9954a']],
};
// A line of the brush through places on the skin: [degrees, t], thickest in its middle.
function brush(q, T, places, wide, o = {}) {
	const pts = [], ns = [], w = [], shape = o.shape ?? (k => Math.pow(Math.sin(Math.PI * T.clamp(k, 0.02, 0.98)), 0.7));
	places.forEach(([d, t], i) => { const f = frame(dir(d, t), 'rest'); pts.push(V.mul(f.p, big)); ns.push(f.n); w.push(wide * shape(i / (places.length - 1)) * (0.8 + 0.4 * T.noise(d * 0.13, t * 21, 3.3))); });
	q.stroke(pts, w, ns, o.to ? { to: o.to } : {});
}
const run = (a, b, n, wob = 0, s = 0) => Array.from({ length: n + 1 }, (_, i) => { const k = i / n, e = Math.sin(k * 9 + s) * wob; return [mix(a[0], b[0], k) + e, mix(a[1], b[1], k) + e * 0.004]; });
const high = y => { let a = 0, b = 1; for (let i = 0; i < 30; i++) { const m = (a + b) / 2; pear(m)[1] > y ? a = m : b = m; } return a; };   // (the place this high up at rest)
// Veins under it: each a stem that splits, and splits again.
exports.veins = (T, each) => { const go = (d, t, way, long, wide, left) => { const p = [[d, t]]; for (let i = 0; i < 9; i++) { way += (T.rnd() - 0.5) * 0.75; d += Math.cos(way) * long / 9 / Math.max(Math.sin(t * Math.PI), 0.3) * 57; t += Math.sin(way) * long / 9 / Math.PI; if (t < 0.10 || t > 0.88) break; p.push([d, t]); if (left > 0 && (i === 3 || i === 6)) go(d, t, way + (T.rnd() < 0.5 ? -1 : 1) * (0.5 + T.rnd() * 0.5), long * 0.55, wide * 0.62, left - 1); } if (p.length > 2) each(p, wide); }; for (const [d, t, way] of [[38, 0.20, 1.9], [104, 0.30, 1.2], [140, 0.24, 1.8], [92, 0.60, -0.9], [150, 0.64, -1.9], [-42, 0.22, 1.3], [-100, 0.28, 1.9], [-142, 0.26, 1.2], [-96, 0.62, -2.0], [-150, 0.60, -1.2], [205, 0.40, 1.7], [160, 0.82, -1.4], [-50, 0.68, 0.2], [48, 0.66, 2.8], [12, 0.62, 0.5], [6, 0.20, -2.8]]) go(d, t, way, 0.62, 0.0065, 2); };
function loose(q, T) {
	for (const f of FOLDS) { const n = 26, p = []; for (let i = 0; i <= n; i++) { const d = f[0] + turn(f[1], f[0]) * i / n, h = foldAt(f, d + (i === 0 ? 0.01 : i === n ? -0.01 : 0)); if (h) p.push([d, high(h.y - 0.012)]); } brush(q, T, p, 0.0105 + f[4] * 0.045, { shape: k => Math.pow(Math.sin(Math.PI * T.clamp(k, 0.01, 0.99)), 0.55) }); }
	for (const [d, t, w] of PLEATS) brush(q, T, run([d, 0.015], [d + (T.rnd() - 0.5) * 5, t * 0.92], 12, 0.8, d), 0.010 + w * 0.06, { shape: k => Math.pow(1 - k, 0.7) });
	for (const s of SEAMS) brush(q, T, run([s, 0.07], [s, s === 179 ? 0.94 : belt(s)], 60), 0.0085, { shape: () => 1 });
	for (let d = -180; d < 180; d += 10) brush(q, T, Array.from({ length: 5 }, (_, i) => [d + i * 2.7, belt(d + i * 2.7)]), 0.0080, { shape: () => 1 });
	for (const n of NAILS) {   // (the skin pulled up to each point)
		const t = Math.acos(n.u[1]) / Math.PI, d = Math.atan2(n.u[0], -n.u[2]) / RAD, k = 1 / Math.max(Math.sin(t * Math.PI), 0.3), a0 = T.rnd() * 6; brush(q, T, Array.from({ length: 10 }, (_, i) => { const a = -0.5 + i / 9 * 4.1; return [d + Math.cos(a) * 1.9 * k, t + Math.sin(a) * 0.0108]; }), 0.0085);
		for (let i = 0; i < 3; i++) { const a = a0 + i * TAU / 3 + (T.rnd() - 0.5) * 0.9, l = 0.8 + T.rnd() * 1.4, c = Math.cos(a), s = Math.sin(a); brush(q, T, [0, 0.33, 0.66, 1].map(x => { const r = 2.6 + x * 3.2 * l; return [d + c * r * k, t + s * r * 0.0057]; }), 0.0050, { shape: x => Math.pow(1 - x, 0.7) }); }
	}
	// his face: heavy lids of skin, bags under his eyes, the lines from his nose that isn't there, and the creases round his mouth
	for (const s of [1, -1]) {
		const c = pts => pts.map(([d, t]) => [d * s, t]);
		brush(q, T, c([[3.5, 0.352], [6, 0.338], [10, 0.333], [15, 0.338], [19, 0.352], [22, 0.372]]), 0.0140);
		brush(q, T, c([[4, 0.402], [7, 0.416], [11, 0.421], [15, 0.414], [18, 0.398]]), 0.0105);
		brush(q, T, c([[6, 0.432], [10, 0.441], [14, 0.437], [17, 0.424]]), 0.0065);
		brush(q, T, c([[12, 0.428], [16, 0.452], [17.5, 0.485], [15, 0.525], [11, 0.553]]), 0.0125);
		brush(q, T, c([[34, 0.43], [40, 0.47], [41.5, 0.52], [37, 0.565], [29, 0.590]]), 0.0125);
		brush(q, T, c([[2.0, 0.315], [2.6, 0.335], [2.0, 0.356], [2.8, 0.378]]), 0.0062);
	}
	for (let i = 0; i < 11; i++) { const a = i / 11 * TAU + 0.2, c = Math.sin(a), s = Math.cos(a), l = 0.075 + 0.05 * T.rnd(); brush(q, T, [0, 0.33, 0.66, 1].map(k => { const r = 0.17 + k * l * 1.5; return [c * r / (1.13 * RAD), MOUTH[1] - s * r / 3.1]; }), 0.0085, { shape: x => Math.pow(1 - x, 0.65) }); }
	const v = new Float32Array(q.ink.length).fill(-1); exports.veins(T, (p, w) => brush(q, T, p, w * 0.55, { to: v, shape: k => Math.pow(1 - k * 0.8, 0.6) }));
	for (let i = 0; i < v.length; i++) if (v[i] > 0) q.paint[i] -= 0.20;
}
if (require.main === module) require('fs').writeFileSync(process.argv[2] + '/shapes.json', JSON.stringify(exports.shapes()));
