// The sword: from the same forge as the hand cannon and the AR. A long straight blade of the same blue-black metal,
// one edge, split down its length like the guns' rails, the same fire burning in the gap (it burns up with your
// speed); pale plates down its spine; a heavy guard with five glass cells (the guard meter), a wrapped grip.
// Metres, made pointing toward -Z (as the guns, so the fire's shader flows along it); its scene turns it up to +Y.
// The hand at the origin, the edge toward +X, the flats facing up and down (+-Y).
const { tube, join } = require('./sculpt.js');
const { paint } = require('./solid.js');
const { prism, hoop, rect, ngon, face, empty } = require('./hard.js');
const TAU = Math.PI * 2;
const XL = -0.030, XR = 0.034, G = 0.0045, T = 0.0065, T2 = 0.0058, C = 0.0025;   // (spine, edge, half the gap, half thick at the spine / at the gap, chamfer)
const Z0 = -0.065, ZS0 = -0.115, ZS1 = -0.795, ZT = -0.86, TIP = -1.02;   // (blade from Z0, the slot from ZS0 to ZS1, the point from ZT)
const SPINE = [[XL, -T + C], [XL + C, -T], [-G, -T2], [-G, T2], [XL + C, T], [XL, T - C]];
const EDGE = [[G, -T2], [XR - 0.010, -0.0035], [XR, -0.0006], [XR, 0.0006], [XR - 0.010, 0.0035], [G, T2]];
const STRIP = [[XR - 0.0045, -0.0022], [XR + 0.0003, -0.0009], [XR + 0.0003, 0.0009], [XR - 0.0045, 0.0022]];
const WHOLE = [[XL, -T + C], [XL + C, -T], [XR - 0.010, -0.0035], [XR, -0.0006], [XR, 0.0006], [XR - 0.010, 0.0035], [XL + C, T], [XL, T - C]];
// How much of the fire's light falls on the metal: what faces the gap, near it, along the slot.
const lit = (p, n) => { if (p[2] > ZS0 + 0.01 || p[2] < ZS1 - 0.01) return 0; const d = Math.abs(p[0]), f = -n[0] * Math.sign(p[0] || 1); return Math.max(f * 0.9 + 0.12, 0) * Math.min(1, Math.pow(0.006 / Math.max(d, 0.004), 1.4)); };

// Sections (each going round against the clock in x, y) one after another along z, joined; the last one closed.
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
	const last = sections[sections.length - 1], zl = zs[zs.length - 1];
	put(last.map(p => [...p, zl]), [0, 0, Math.sign(zl - zs[0])]);
	return m;
}
// The point: the whole blade's section drawn in toward a point on the back's line, so the back runs
// straight to it and the edge sweeps up to meet it (on the edge's line it read as a blade held backwards).
const P = [XL + 0.004, 0];
const toward = (poly, s) => poly.map(p => [P[0] + (p[0] - P[0]) * s, P[1] + (p[1] - P[1]) * s]);
const TIPZ = Array.from({ length: 9 }, (_, i) => ZT + (TIP - ZT) * i / 8);
const TIPS = TIPZ.map((z, i) => Math.max(Math.pow(1 - i / 8, 0.75), 0.02));

function blade() {
	return join([prism(SPINE, ZT, Z0, 0.0012, { tint: lit }), prism(EDGE, ZT, Z0, 0.0008, { tint: lit }),
		prism(rect(-G - 0.0004, -T2, G + 0.0004, T2), ZS0, Z0, 0.0008), prism(rect(-G - 0.0004, -T2, G + 0.0004, T2), ZT - 0.001, ZS1, 0.0008),   // (the slot closed below and above)
		...[-0.27, -0.44, -0.61].map(z => prism(rect(-G - 0.0004, -T2 + 0.0004, G + 0.0004, T2 - 0.0004), z - 0.006, z + 0.006, 0.0008, { tint: () => 0.7 })),   // (bridges: windows onto the fire)
		loft(TIPS.map(s => toward(WHOLE, s)), TIPZ)]);
}
function edge() { return join([prism(STRIP, ZT, Z0 + 0.004, 0), loft(TIPS.map(s => toward(STRIP, s)), TIPZ)]); }
function core() {   // (strands writhing in the gap)
	const all = [];
	for (let s = 0; s < 3; s++) { const pts = [], rad = []; for (let i = 0; i <= 90; i++) { const t = i / 90, a = s / 3 * TAU + t * 26; pts.push([Math.cos(a) * 0.0016, Math.sin(a) * 0.0032, ZS0 - 0.004 - t * (ZS0 - ZS1 - 0.008)]); rad.push(0.0019 + 0.0006 * Math.sin(t * 41 + s * 2.1)); } all.push(tube(pts, rad, 6, 1)); }
	return paint(join(all), () => [0, 1, 0, 0]);
}
// Over the spine: pale plates, each tucked under the next, each with its little blade, smaller toward the point.
function plates() {
	const all = [], N = 9;
	for (let i = 0; i < N; i++) {
		const z1 = -0.105 - i * 0.075, z0 = z1 - 0.082, g = 1 - i * 0.045;
		all.push(prism([[XL - 0.0045 * g, -0.0088 * g], [XL + 0.0075, -0.0082 * g], [XL + 0.0075, 0.0082 * g], [XL - 0.0045 * g, 0.0088 * g]], z0, z1, 0.0016, { small: 0.82, about: [XL, 0] }));
		const to = p => [XL - 0.0035 - p[1], p[2], z1 - 0.010 - p[0]];   // (a fin, sticking back from the spine)
		all.push(prism([[0, 0], [0.030 * g, 0], [-0.003, 0.0085 * g]], -0.0022, 0.0022, 0.0010, { to }));
	}
	return join(all);
}
// The guard: a heavy block across the blade's foot, five glass cells sunk in each face.
const CELLX = [-0.034, -0.016, 0.002, 0.020, 0.038], CZ0 = -0.059, CZ1 = -0.036, CY = 0.0172;
function guard() {
	return join([prism([[-0.050, -0.017], [0.058, -0.017], [0.067, -0.006], [0.067, 0.006], [0.058, 0.017], [-0.050, 0.017], [-0.058, 0.006], [-0.058, -0.006]], Z0, -0.030, 0.004),
		prism(rect(-0.040, -0.011, 0.046, 0.011), -0.030, -0.018, 0.003),   // (a step down to the grip)
		prism([[XL - 0.004, -0.009], [XR - 0.004, -0.007], [XR - 0.004, 0.007], [XL - 0.004, 0.009]], -0.082, Z0 + 0.001, 0.002, { small: 0.9 })]);   // (the blade's collar)
}
function cells() {
	const all = [];
	CELLX.forEach((x, i) => { for (const s of [-1, 1]) { const pts = [], rad = []; for (let k = 0; k <= 12; k++) { const t = k / 12, e = Math.min(t, 1 - t) * 12; pts.push([x, s * CY, CZ0 + t * (CZ1 - CZ0)]); rad.push(0.0058 * Math.sqrt(Math.min(1, e / 2.2)) + 0.0003); } all.push(paint(tube(pts, rad, 10, 1), () => [0, 1, (i + 0.5) / 12, 0])); } });
	return join(all);
}
function collars() { return join(CELLX.flatMap(x => [-1, 1].map(s => hoop(x, s * CY, 0.0056, 0.0074, CZ0 + 0.003, CZ1 - 0.003, 10, 0.0012, { red: 0.4 })))); }
function grip() {
	return join([prism(ngon(0, 0, 0.0145, 8, TAU / 16), -0.020, 0.168, 0.002),
		prism(ngon(0, 0, 0.0225, 8, TAU / 16), 0.168, 0.198, 0.004), prism(ngon(0, 0, 0.0165, 8, TAU / 16), 0.198, 0.212, 0.003)]);   // (the pommel and its cap)
}
function wraps() { const all = []; for (let i = 0; i < 7; i++) { const z = -0.004 + i * 0.0245; all.push(hoop(0, 0, 0.0140, 0.0172, z - 0.0095, z + 0.0095, 8, 0.0025, { turn: TAU / 16 })); } return join(all); }
function bands() { return join([hoop(0, 0, 0.014, 0.0186, -0.020, -0.012, 8, 0.0015, { turn: TAU / 16, red: 0.4 }), hoop(0, 0, 0.014, 0.0190, 0.160, 0.168, 8, 0.0015, { turn: TAU / 16, red: 0.4 })]); }
function cap() { return prism(ngon(0, 0, 0.0115, 6), 0.211, 0.219, 0.002); }   // (pale, on the pommel)
exports.build = () => ({ blade: blade(), edge: edge(), core: core(), plates: plates(), guard: guard(), cells: cells(), collars: collars(), grip: grip(), wraps: wraps(), bands: bands(), cap: cap() });
