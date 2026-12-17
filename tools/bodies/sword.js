// The sword: from the same forge as the hand cannon and the AR, but made to be fast. A long thin blade of the same
// blue-black metal with one edge and a slight curve (the edge on the outside of it), narrowing all the way to a
// sharp point; a thin seam down its middle with the same fire in it (it burns up with your speed); three small bone
// barbs on its back by the guard; a small flat guard with five glass cells (the guard meter); a long slim wrapped grip.
// Metres, made pointing toward -Z (as the guns, so the fire's shader flows along it); its scene turns it up to +Y.
// The hand at the origin, the edge toward +X, the flats facing up and down (+-Y).
const { tube, join } = require('./sculpt.js');
const { paint } = require('./solid.js');
const { prism, hoop, rect, ngon, face, empty } = require('./hard.js');
const TAU = Math.PI * 2;
const Z0 = -0.060, ZT = -0.930, TIP = -1.045;   // (the blade from Z0, its point from ZT to TIP)
const SAG = 0.032;                              // (how far the point bends back toward the spine: the curve)
const G = 0.0013, US0 = 0.03, US1 = 0.865;      // (half the seam, where it starts and ends along the blade: on to the point)
const u = z => (Z0 - z) / (Z0 - TIP);           // (0 at the guard, 1 at the point)
const bend = z => -SAG * Math.pow(u(z), 2);
const xl = z => -0.0145 * (1 - 0.26 * u(z));    // (the back)
const xr = z => 0.0145 * (1 - 0.26 * u(z));     // (the edge: the blade's middle on the grip's line)
const th = z => 0.0040 * (1 - 0.35 * u(z));     // (half thick at the back)
const at = (poly, z) => poly.map(p => [p[0] + bend(z), p[1]]);
const SPINE = z => { const t = th(z), c = 0.0013; return [[xl(z), -t + c], [xl(z) + c, -t], [-G, -t * 0.88], [-G, t * 0.88], [xl(z) + c, t], [xl(z), t - c]]; };
const EDGE = z => { const t = th(z) * 0.88, r = xr(z); return [[G, -t], [r - 0.0065, -t * 0.55], [r, -0.0004], [r, 0.0004], [r - 0.0065, t * 0.55], [G, t]]; };
const FILL = z => rect(-G - 0.0003, -th(z) * 0.86, G + 0.0003, th(z) * 0.86);
const STRIP = z => { const r = xr(z); return [[r - 0.0040, -0.0019], [r + 0.0006, -0.0007], [r + 0.0006, 0.0007], [r - 0.0040, 0.0019]]; };   // (clear of the bevel, so it never flickers into it)
const WHOLE = z => { const s = SPINE(z), e = EDGE(z); return [s[0], s[1], e[1], e[2], e[3], e[4], s[4], s[5]]; };
const ZS0 = Z0 - US0 * (Z0 - TIP), ZS1 = Z0 - US1 * (Z0 - TIP);
// How much of the fire's light falls on the metal: what faces the seam, near it, along it.
const lit = (p, n) => { if (p[2] > ZS0 + 0.01 || p[2] < ZS1 - 0.01) return 0; const x = p[0] - bend(p[2]), d = Math.abs(x), f = -n[0] * Math.sign(x || 1); return Math.max(f * 0.9 + 0.12, 0) * Math.min(1, Math.pow(0.004 / Math.max(d, 0.003), 1.4)); };

// Sections (each going round against the clock in x, y) one after another along z, joined; the ends closed.
function loft(sections, zs, o = {}) {
	const m = empty(), red = o.red ?? 0.12, t = o.tint;
	const mid = s => s.reduce((a, p) => [a[0] + p[0] / s.length, a[1] + p[1] / s.length], [0, 0]);
	const put = (pts, out) => {   // (a face, turned to look outward)
		const e1 = pts[1].map((v, k) => v - pts[0][k]), e2 = pts[2].map((v, k) => v - pts[0][k]);
		const n = [e1[1] * e2[2] - e1[2] * e2[1], e1[2] * e2[0] - e1[0] * e2[2], e1[0] * e2[1] - e1[1] * e2[0]];
		face(m, n[0] * out[0] + n[1] * out[1] + n[2] * out[2] < 0 ? pts : pts.slice().reverse(), red, 1, t);
	};
	for (let i = 0; i + 1 < sections.length; i++) {
		const a = sections[i], b = sections[i + 1], ca = mid(a);
		for (let k = 0; k < a.length; k++) {
			const j = (k + 1) % a.length, q = [a[k], a[j]].map(p => [p[0] - ca[0], p[1] - ca[1]]);
			put([[...a[k], zs[i]], [...a[j], zs[i]], [...b[j], zs[i + 1]], [...b[k], zs[i + 1]]], [(q[0][0] + q[1][0]) / 2, (q[0][1] + q[1][1]) / 2, 0]);
		}
	}
	const last = sections[sections.length - 1], zl = zs[zs.length - 1], dir = Math.sign(zl - zs[0]);
	put(last.map(p => [...p, zl]), [0, 0, dir]);
	if (o.both) put(sections[0].map(p => [...p, zs[0]]), [0, 0, -dir]);
	return m;
}
// A piece of the blade from z0 to z1, its section following the curve and the narrowing.
const run = (sec, z0, z1, n, o = {}) => { const zs = Array.from({ length: n + 1 }, (_, i) => z0 + (z1 - z0) * i / n); return loft(zs.map(z => at(sec(z), z)), zs, o); };
// The point: the whole section drawn in toward a point on the back's line, so the back runs on to it and the
// edge sweeps up to meet it.
const P = [xl(TIP) + 0.0025 + bend(TIP), 0];
const toward = (poly, s) => poly.map(p => [P[0] + (p[0] - P[0]) * s, P[1] + (p[1] - P[1]) * s]);
const TIPZ = Array.from({ length: 11 }, (_, i) => ZT + (TIP - ZT) * i / 10);
const TIPS = TIPZ.map((z, i) => Math.max(Math.pow(1 - i / 10, 0.7), 0.02));
const point = sec => loft(TIPS.map((s, i) => toward(at(sec(ZT), ZT), s).map((p, k) => [p[0] + (bend(TIPZ[i]) - bend(ZT)) * s, p[1]])), TIPZ);

function blade() {
	return join([run(SPINE, Z0, ZT, 40, { tint: lit }), run(EDGE, Z0, ZT, 40, { tint: lit }),
		run(FILL, Z0, ZS0, 3, { both: true }), run(FILL, ZS1, ZT + 0.0005, 2, { both: true }),   // (the seam closed below and above)
		point(WHOLE)]);
}
function edge() { return join([run(STRIP, Z0, ZT, 40), point(STRIP)]); }   // (the same steps as the blade, so it never dips inside it)
function core() {   // (strands writhing in the seam)
	const all = [];
	for (let s = 0; s < 3; s++) {
		const pts = [], rad = [];
		for (let i = 0; i <= 120; i++) { const t = i / 120, a = s / 3 * TAU + t * 34, z = ZS0 - 0.003 - t * (ZS0 - ZS1 - 0.006); pts.push([Math.cos(a) * 0.0005 + bend(z), Math.sin(a) * th(z) * 0.45, z]); rad.push(0.0009 + 0.0003 * Math.sin(t * 47 + s * 2.1)); }
		all.push(tube(pts, rad, 6, 1));
	}
	return paint(join(all), () => [0, 1, 0, 0]);
}
// On the back by the guard: three small bone barbs, hooked toward the hand, smaller each one out.
function plates() {
	const all = [];
	for (let i = 0; i < 3; i++) {
		const z1 = -0.085 - i * 0.042, g = 1 - i * 0.22, x = xl(z1) + bend(z1);
		all.push(prism([[x - 0.0012, -0.0032 * g], [x + 0.004, -0.0030 * g], [x + 0.004, 0.0030 * g], [x - 0.0012, 0.0032 * g]], z1 - 0.020 * g, z1, 0.0008));
		const to = p => [x - 0.001 - p[1], p[2], z1 - 0.004 - p[0]];   // (the barb, from the back, its hook toward the hand)
		all.push(prism([[0, 0], [0.018 * g, 0], [0.024 * g, 0.0075 * g]], -0.0014 * g, 0.0014 * g, 0.0005, { to }));
	}
	return join(all);
}
// The guard: a small flat rounded plate across the blade's foot, five glass cells sunk in each face.
const GX = 0.0, GA = 0.026, GB = 0.0085, GZ1 = -0.047;
const CELLX = [-0.016, -0.008, 0, 0.008, 0.016].map(x => x + GX), CZ0 = -0.0575, CZ1 = -0.0495, CY = GB;
function guard() {
	const oval = Array.from({ length: 28 }, (_, i) => { const a = i / 28 * TAU, c = Math.cos(a), s = Math.sin(a); return [GX + GA * Math.sign(c) * Math.pow(Math.abs(c), 0.45), GB * Math.sign(s) * Math.pow(Math.abs(s), 0.45)]; });
	return join([prism(oval, Z0 - 0.0005, GZ1, 0.0015),
		prism([[xl(Z0) - 0.0018, -0.0058], [xr(Z0) - 0.002, -0.0048], [xr(Z0) - 0.002, 0.0048], [xl(Z0) - 0.0018, 0.0058]], -0.080, Z0 + 0.001, 0.0012, { small: 0.92 })]);   // (the blade's collar)
}
function cells() {
	const all = [];
	CELLX.forEach((x, i) => { for (const s of [-1, 1]) { const pts = [], rad = []; for (let k = 0; k <= 12; k++) { const t = k / 12, e = Math.min(t, 1 - t) * 12; pts.push([x, s * CY, CZ0 + t * (CZ1 - CZ0)]); rad.push(0.0029 * Math.sqrt(Math.min(1, e / 2.2)) + 0.0002); } all.push(paint(tube(pts, rad, 10, 1), () => [0, 1, (i + 0.5) / 12, 0])); } });
	return join(all);
}
function collars() { return join(CELLX.flatMap(x => [-1, 1].map(s => hoop(x, s * CY, 0.0028, 0.0038, CZ0 + 0.002, CZ1 - 0.002, 10, 0.0007, { red: 0.4 })))); }
function grip() {
	return join([prism(ngon(0, 0, 0.0108, 8, TAU / 16), GZ1, 0.214, 0.0015),
		prism(ngon(0, 0, 0.0150, 8, TAU / 16), 0.214, 0.229, 0.003), prism(ngon(0, 0, 0.0115, 8, TAU / 16), 0.229, 0.236, 0.002)]);   // (the pommel and its cap)
}
// The wrap: thin cord laid tight, many turns.
function wraps() { const all = []; for (let i = 0; i < 17; i++) { const z = -0.032 + i * 0.0141; all.push(hoop(0, 0, 0.0104, 0.0124, z - 0.0058, z + 0.0058, 8, 0.0018, { turn: TAU / 16 })); } return join(all); }
function bands() { return join([hoop(0, 0, 0.0104, 0.0138, GZ1, GZ1 + 0.006, 8, 0.0012, { turn: TAU / 16, red: 0.4 }), hoop(0, 0, 0.0104, 0.0140, 0.207, 0.214, 8, 0.0012, { turn: TAU / 16, red: 0.4 })]); }
function cap() { return prism(ngon(0, 0, 0.0080, 6), 0.235, 0.241, 0.0015); }   // (pale, on the pommel)
exports.TIP = [P[0], TIP];
exports.build = () => ({ blade: blade(), edge: edge(), core: core(), plates: plates(), guard: guard(), cells: cells(), collars: collars(), grip: grip(), wraps: wraps(), bands: bands(), cap: cap() });
