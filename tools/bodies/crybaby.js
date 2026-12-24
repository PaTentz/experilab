// Crybaby: a fat marble cherub out of a church that cries black burning tears. Its pieces; metres; it sits on the floor (y = 0) and looks along -Z, up is Y.
//   bash tools/comic/make.sh crybaby
const { V, MEAT, BONE, DARK, muscle, ball, hole, tube, bez, both, join, field, tag, skin, bar, band, mirrored } = require('../comic/kit.js');
const L = { arm: 0.80, forearm: 0.70, thigh: 0.82, shin: 0.72 };
const MARBLE = 0, GOLD = 1, TEAR = 2, CLOTH = 3, MOUTH = 4, MEATY = 5;
const PIVOT = { belly: [0, 0.70, 0.05], chest: [0, 1.58, 0.10], head: [0, 2.36, 0.02] };
const JAW = [0, 0.32, -0.04];   // (where its jaw hangs, from its neck)

// the spot on what `s` makes, nearest to p; off = this far over it
function on(s, p, off = 0, mirror = true) {
	let q = p.slice(); const h = 0.01;
	for (let k = 0; k < 40; k++) { const d = field(s, q, mirror) - off; if (Math.abs(d) < 0.001) break; const g = V.norm([0, 1, 2].map(a => { const x = q.slice(), y = q.slice(); x[a] += h; y[a] -= h; return field(s, x, mirror) - field(s, y, mirror); })); q = V.sub(q, V.mul(g, Math.max(-0.08, Math.min(0.08, d)) * 0.9)); }
	return q;
}
const way = (s, p, mirror = true) => V.norm([0, 1, 2].map(a => { const x = p.slice(), y = p.slice(); x[a] += 0.01; y[a] -= 0.01; return field(s, x, mirror) - field(s, y, mirror); }));
// without what nobody sees: what lies deeper than this inside what `s` makes
const outside = (m, s, deep = 0.06) => { const hid = m.P.map(p => field(s, p, true) < -deep), idx = []; for (let i = 0; i < m.idx.length; i += 3) if (!(hid[m.idx[i]] && hid[m.idx[i + 1]] && hid[m.idx[i + 2]])) idx.push(m.idx[i], m.idx[i + 1], m.idx[i + 2]); const at = new Map(), o = { P: [], N: [], UV: [], C: [], idx: [] }; for (const i of idx) { if (!at.has(i)) { at.set(i, o.P.length); for (const k of ['P', 'N', 'UV', 'C']) o[k].push(m[k][i]); } o.idx.push(at.get(i)); } return o; };
// a thick black tear that ran down over what `s` makes: through these places, this wide, a drop at its end
function run(s, pts, r, o = {}) {
	const fine = []; for (let i = 0; i + 1 < pts.length; i++) for (let k = 0; k < 4; k++) { const t = k / 4, a = pts[Math.max(i - 1, 0)], b = pts[i], c = pts[i + 1], d = pts[Math.min(i + 2, pts.length - 1)]; fine.push([0, 1, 2].map(j => 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t))); }
	fine.push(pts[pts.length - 1]);
	const n = fine.length - 1, P = fine.map(p => on(s, p, r * 0.05, o.mirror ?? true)), wide = P.map((_, i) => { const t = i / n; return r * (i === 0 ? o.from ?? 0.25 : t > 0.999 ? 0.12 : t > 0.86 ? 1.30 : t > 0.70 ? 1.0 : 0.90 - 0.22 * Math.sin(t * 9 + r * 40)); });
	const m = { P: [], N: [], UV: [], C: [], idx: [] }, sides = 8;
	for (let i = 0; i <= n; i++) {
		const along = V.norm(V.sub(P[Math.min(i + 1, n)], P[Math.max(i - 1, 0)])), up = way(s, P[i], o.mirror ?? true), side = V.norm(V.cross(along, up)), out = V.cross(side, along);
		for (let k = 0; k <= sides; k++) { const a = k / sides * Math.PI * 2, x = Math.cos(a), y = Math.sin(a); m.P.push(V.add(P[i], V.add(V.mul(side, x * wide[i]), V.mul(out, y * wide[i] * 0.55)))); m.N.push(V.norm(V.add(V.mul(side, x * 0.55), V.mul(out, y)))); m.UV.push([0, 0]); m.C.push([0, 1, 0, TEAR / 10]); }
	}
	for (let i = 0; i < n; i++) for (let k = 0; k < sides; k++) { const a = i * (sides + 1) + k, b = a + sides + 1; m.idx.push(a, b, a + 1, a + 1, b, b + 1); }
	return m;
}
// a curl of its hair, like a snail's shell, standing on the skull at p
function curl(s, p, r, turn, o = {}) {
	const at = on(s, p, 0.0), n = way(s, at), x = V.norm(V.cross(n, [0.1, 1, 0.05])), y = V.cross(n, x), pts = [], rad = [], N = 12, hand = o.hand ?? 1;
	for (let i = 0; i <= N; i++) { const t = i / N, a = turn + hand * t * Math.PI * 2 * 1.75, R = r * (1 - t * 0.92); pts.push(V.add(at, V.add(V.mul(n, 0.02 + r * 0.42 * t * t), V.add(V.mul(x, Math.cos(a) * R), V.mul(y, Math.sin(a) * R))))); rad.push(r * (i === 0 ? 0.16 : i === N ? 0.06 : 0.42 - 0.13 * t)); }
	return tag(tube(pts, rad, 6, BONE, { up: n, ao: 1 }), GOLD);
}

function belly() {
	const s = [
		muscle([0, 0.72, 0.12], [0, 1.02, -0.13], [0, 1.45, 0.06], 0.74, 0.90, 0.60, MEAT, { k: 0.14, tendon: 0 }),
		muscle([0.34, 1.28, -0.46], [0.72, 1.24, 0.00], [0.36, 1.24, 0.46], 0.20, 0.27, 0.20, MEAT, { k: 0.07 }),
		muscle([0.0, 0.86, -0.62], [0.34, 0.82, -0.52], [0.66, 0.92, -0.10], 0.34, 0.34, 0.24, MEAT, { k: 0.12 }),
		hole([0, 1.10, -0.92], [0, 1.10, -1.20], 0.035, 0.075, 0.05),
	];
	const c = [   // the nappy
		muscle([0, 0.45, 0.40], [0.44, 0.43, 0.40], [0.56, 0.52, -0.08], 0.42, 0.47, 0.45, MEAT, { k: 0.10 }),
		muscle([0, 0.46, -0.40], [0.26, 0.47, -0.38], [0.54, 0.52, -0.16], 0.43, 0.43, 0.42, MEAT, { k: 0.10 }), ball([0, 0.42, 0.0], 0.46, MEAT, { k: 0.1 }),
		muscle([0, 0.62, 0.50], [0.52, 0.66, 0.36], [0.70, 0.66, -0.04], 0.34, 0.34, 0.27, MEAT, { k: 0.06 }),   // (bulging over its hem)
		muscle([0.0, 0.30, -0.78], [0.1, 0.42, -0.80], [0.12, 0.62, -0.70], 0.10, 0.13, 0.10, MEAT, { k: 0.10 }),
	];
	const all = [...s.filter(x => !x.cut), ...c], hem = band(all, 0.86, 0.060, GOLD, { lean: 0.24, off: 0.012, thick: 0.030, mirror: true, far: 1.4, n: 36 });
	const m = [outside(skin(s, 0.092, { mirror: true, id: MARBLE }), c), outside(skin(c, 0.092, { mirror: true, id: CLOTH }), s.filter(x => !x.cut)), hem];
	// the pin that holds it
	const q = on(all, [0.0, 0.53, -0.95], 0.050), n = way(all, q), x = V.norm(V.cross([-0.62, 1, 0], n)), y = V.cross(n, x), P = (a, b, d = 0) => V.add(q, V.add(V.mul(n, d), V.add(V.mul(x, a), V.mul(y, b))));
	m.push(bar([P(-0.26, 0.05, -0.05), P(-0.12, 0.055, 0.02), P(0.06, 0.055, 0.03), P(0.20, 0.05, -0.01)], 0.026, GOLD), bar([P(-0.26, -0.05, -0.05), P(-0.10, -0.045, 0.02), P(0.06, -0.05, 0.03), P(0.20, -0.05, -0.01)], 0.022, GOLD));
	m.push(tag(tube([P(0.13, 0, -0.02), P(0.17, 0, 0.0), P(0.25, 0, -0.03), P(0.29, 0, -0.06)], [0.05, 0.085, 0.085, 0.04], 10, BONE, { flat: 0.6, up: n, ao: 1 }), GOLD), bar(Array.from({ length: 11 }, (_, i) => { const a = i / 10 * Math.PI * 2; return P(-0.29 + Math.cos(a) * 0.052, Math.sin(a) * 0.055, -0.05); }), 0.022, GOLD));
	m.push(run(s, [[0.20, 1.50, -0.72], [0.23, 1.30, -0.95], [0.20, 1.08, -1.05], [0.23, 0.92, -1.0]], 0.050), run(s, [[-0.30, 1.50, -0.70], [-0.33, 1.28, -0.90], [-0.30, 1.12, -0.95]], 0.040), run(s, [[-0.09, 1.52, -0.72], [-0.10, 1.32, -0.98], [-0.07, 1.20, -1.0]], 0.030));
	return join(m, PIVOT.belly);
}
function chest() {
	const s = [
		muscle([0, 1.56, 0.10], [0, 1.84, 0.08], [0, 2.18, 0.06], 0.60, 0.62, 0.40, MEAT, { k: 0.10, tendon: 0 }),
		muscle([0.11, 1.84, -0.40], [0.31, 1.76, -0.42], [0.52, 1.92, -0.18], 0.22, 0.29, 0.20, MEAT, { k: 0.045 }),
		muscle([0.15, 2.14, 0.04], null, [0.62, 2.08, 0.05], 0.31, 0.30, 0.27, MEAT, { k: 0.09 }),
		muscle([0.36, 1.58, -0.34], [0.68, 1.58, 0.05], [0.34, 1.60, 0.46], 0.18, 0.21, 0.19, MEAT, { k: 0.045 }),
		muscle([0.05, 1.84, 0.50], [0.32, 1.86, 0.50], [0.54, 1.94, 0.26], 0.20, 0.24, 0.18, MEAT, { k: 0.045 }),
		muscle([0, 2.34, -0.10], [0.26, 2.33, 0.0], [0.16, 2.34, 0.24], 0.20, 0.21, 0.20, MEAT, { k: 0.05 }), ball([0, 2.34, 0.05], 0.30, MEAT, { k: 0.06 }),
	];
	const m = [skin(s, 0.080, { mirror: true, id: MARBLE })];
	m.push(...both(tag(tube([[0.22, 2.02, 0.56], [0.23, 2.03, 0.68], [0.235, 2.035, 0.72]], [0.12, 0.10, 0.02], 8, BONE, { ao: 1 }), MEATY)));   // (what a wing leaves when it breaks off)
	m.push(run(s, [[0.24, 2.18, -0.30], [0.27, 2.02, -0.55], [0.24, 1.84, -0.70], [0.27, 1.66, -0.70], [0.24, 1.54, -0.62]], 0.055), run(s, [[-0.25, 2.20, -0.28], [-0.28, 2.02, -0.55], [-0.32, 1.86, -0.70], [-0.30, 1.72, -0.70]], 0.050), run(s, [[-0.06, 2.20, -0.32], [-0.08, 2.0, -0.55], [-0.10, 1.86, -0.60]], 0.032));
	return join(m, PIVOT.chest);
}
function head() {   // (from its neck)
	const s = [
		muscle([0, 0.76, 0.12], [0, 0.90, 0.06], [0, 0.78, -0.08], 0.58, 0.62, 0.54, MEAT, { k: 0.10, tendon: 0 }),
		muscle([0.32, 0.46, -0.44], [0.46, 0.40, -0.28], [0.44, 0.32, -0.05], 0.22, 0.27, 0.22, MEAT, { k: 0.07 }),   // (cheeks)
		ball([0, 0.22, -0.02], 0.40, MEAT, { k: 0.10 }), muscle([0.0, 0.10, -0.16], null, [0.22, 0.14, -0.10], 0.24, 0.25, 0.24, MEAT, { k: 0.05 }),
		muscle([0.07, 1.00, -0.54], [0.24, 1.01, -0.53], [0.50, 0.76, -0.33], 0.075, 0.105, 0.06, MEAT, { k: 0.05 }),   // (brows, pulled up in the middle)
		muscle([0.0, 0.96, -0.52], [0.0, 0.80, -0.62], [0, 0.64, -0.70], 0.05, 0.055, 0.085, MEAT, { k: 0.05 }), ball([0, 0.62, -0.73], 0.098, MEAT, { k: 0.04 }), ball([0.088, 0.59, -0.67], 0.066, MEAT, { k: 0.025 }),
		muscle([0.13, 0.62, -0.60], [0.28, 0.55, -0.62], [0.46, 0.68, -0.46], 0.045, 0.065, 0.04, MEAT, { k: 0.035 }),   // (bags under its eyes)
		muscle([0.0, 0.445, -0.68], [0.16, 0.465, -0.66], [0.27, 0.41, -0.56], 0.058, 0.066, 0.064, MEAT, { k: 0.02 }), muscle([0.275, 0.41, -0.56], null, [0.30, 0.12, -0.49], 0.064, 0.062, 0.058, MEAT, { k: 0.02 }),   // (a square upper lip)
		muscle([0.60, 0.72, 0.04], [0.74, 0.66, 0.11], [0.60, 0.42, 0.02], 0.070, 0.080, 0.060, MEAT, { k: 0.03 }),
		hole([0.66, 0.60, -0.02], [0.72, 0.60, -0.10], 0.045, 0.05, 0.02),
		hole([0.225, 0.775, -0.48], [0.225, 0.785, -0.86], 0.110, 0.140, 0.02), hole([0.325, 0.725, -0.42], [0.345, 0.720, -0.82], 0.100, 0.120, 0.02),
		...[[0, 0.30, 0.095], [0.10, 0.305, 0.090], [0.185, 0.325, 0.070], [0, 0.15, 0.11], [0.11, 0.16, 0.11], [0.195, 0.22, 0.068], [0.205, 0.11, 0.068], [0, 0.02, 0.11], [0.13, 0.03, 0.11]].map(([x, y, q]) => hole([x * 0.9, y, -0.28], [x, y, -0.90], q, q, 0.014)),
	];
	const cap = [muscle([0, 0.80, 0.20], null, [0, 0.98, 0.10], 0.60, 0.62, 0.59, MEAT, { k: 0.1 }), ball([0, 0.52, 0.32], 0.42, MEAT, { k: 0.12 })], m = [outside(skin(s, 0.053, { mirror: true, id: MARBLE }), cap, 0.08), outside(skin(cap, 0.10, { mirror: true, id: GOLD }), s.filter(x => !x.cut))];
	const hair = [...s.filter(x => !x.cut), ...cap];
	// curls: a big one over its forehead, then round and round to its neck
	const C = [[0.02, 1.42, -0.42, 0.20, 2.4, 1], [0.26, 1.36, -0.42, 0.155, 0.4, -1], [-0.25, 1.37, -0.42, 0.16, 2.9, 1], [0.47, 1.22, -0.26, 0.15, 1.2, -1], [-0.47, 1.20, -0.26, 0.15, 1.7, 1], [0.62, 0.98, -0.12, 0.14, 0.2, -1], [-0.62, 0.98, -0.12, 0.14, 2.6, 1]];
	C.push([0.14, 1.56, -0.12, 0.17, 4.0, 1], [-0.17, 1.56, -0.10, 0.17, 1.0, -1], [0.44, 1.42, 0.02, 0.17, 3.0, 1], [-0.45, 1.42, 0.03, 0.165, 5.0, -1], [0.66, 1.12, 0.14, 0.165, 2.2, 1], [-0.66, 1.12, 0.14, 0.165, 4.2, -1], [0.0, 1.58, 0.20, 0.18, 5.4, -1]);
	C.push([0.32, 1.46, 0.36, 0.18, 1.6, 1], [-0.33, 1.46, 0.36, 0.175, 0.3, -1], [0.60, 1.10, 0.46, 0.17, 5.2, -1], [-0.60, 1.10, 0.46, 0.17, 3.6, 1], [0.0, 1.34, 0.62, 0.18, 2.0, 1], [0.32, 1.16, 0.68, 0.17, 0.9, -1], [-0.32, 1.14, 0.68, 0.17, 4.6, 1], [0.68, 0.80, 0.34, 0.15, 3.3, 1], [-0.68, 0.80, 0.34, 0.15, 1.9, -1]);
	C.push([0.0, 0.94, 0.80, 0.17, 3.8, -1], [0.34, 0.80, 0.74, 0.165, 5.9, 1], [-0.34, 0.80, 0.74, 0.165, 2.8, -1], [0.56, 0.50, 0.42, 0.14, 0.6, -1], [-0.56, 0.50, 0.42, 0.14, 4.1, 1], [0.18, 0.54, 0.72, 0.15, 1.4, 1], [-0.18, 0.52, 0.72, 0.15, 5.0, -1]);
	for (const [x, y, z, r, a, h] of C) m.push(curl(hair, [x, y, z], r, a, { hand: h }));
	// black water stands in its eyes and runs down over its cheeks
	m.push(...both(skin([muscle([0.19, 0.755, -0.50], null, [0.36, 0.70, -0.44], 0.130, 0.135, 0.115, MEAT, { k: 0.03 })], 0.050, { id: TEAR })));
	const face = s.filter(x => !x.cut);
	m.push(run(face, [[0.27, 0.70, -0.64], [0.28, 0.58, -0.70], [0.345, 0.44, -0.68], [0.375, 0.28, -0.60], [0.36, 0.12, -0.50], [0.33, 0.00, -0.38]], 0.078, { from: 1.2 }), run(face, [[-0.27, 0.70, -0.64], [-0.28, 0.58, -0.70], [-0.35, 0.44, -0.68], [-0.38, 0.30, -0.60], [-0.38, 0.17, -0.50]], 0.080, { from: 1.2 }));
	m.push(run(face, [[0.40, 0.68, -0.50], [0.47, 0.54, -0.52], [0.54, 0.40, -0.44], [0.55, 0.28, -0.36]], 0.046, { from: 1.0 }), run(face, [[-0.40, 0.68, -0.50], [-0.48, 0.54, -0.52], [-0.56, 0.38, -0.42], [-0.56, 0.20, -0.30], [-0.50, 0.08, -0.26]], 0.050, { from: 1.0 }));
	return join(m);
}
function jaw() {   // (its lower lip, chin and tongue; from where the jaw hangs)
	const f = p => V.sub(p, JAW), s = [
		muscle(f([0, 0.125, -0.645]), f([0.165, 0.125, -0.625]), f([0.275, 0.20, -0.53]), 0.060, 0.064, 0.052, MEAT, { k: 0.02 }),
		muscle(f([0, 0.00, -0.55]), f([0.10, 0.0, -0.54]), f([0.20, 0.06, -0.46]), 0.135, 0.13, 0.11, MEAT, { k: 0.045 }), ball(f([0, 0.00, -0.655]), 0.070, MEAT, { k: 0.05 }),
		muscle(f([0.24, 0.10, -0.46]), f([0.36, 0.10, -0.30]), f([0.40, 0.22, -0.08]), 0.10, 0.14, 0.12, MEAT, { k: 0.06 }), muscle(f([0, 0.02, -0.40]), null, f([0.18, 0.04, -0.34]), 0.13, 0.13, 0.12, MEAT, { k: 0.06 }),
	];
	const m = [skin(s, 0.050, { mirror: true, id: MARBLE }), skin([muscle(f([0, 0.12, -0.30]), f([0, 0.19, -0.44]), f([0, 0.145, -0.57]), 0.13, 0.125, 0.085, MEAT, { k: 0.02 })], 0.052, { id: MOUTH })];
	m.push(...both(tag(tube([f([0.047, 0.13, -0.605]), f([0.047, 0.20, -0.612]), f([0.047, 0.245, -0.612]), f([0.047, 0.250, -0.612])], [0.044, 0.044, 0.038, 0.004], 8, BONE, { flat: 0.62, up: [0, 0, 1], ao: 1 }), MARBLE)));   // (two teeth)
	return join(m);
}
function arm() {
	const s = [ball([0, 0, 0], 0.27, MEAT, { k: 0.05 }), muscle([0.02, -0.04, 0], [0.03, -0.20, 0], [0.01, -0.36, 0], 0.27, 0.295, 0.26, MEAT, { k: 0.05, tendon: 0 }), muscle([0.0, -0.50, 0], [0.01, -0.62, 0], [0, -0.76, 0], 0.235, 0.245, 0.20, MEAT, { k: 0.035, tendon: 0 })];
	return join([skin(s, 0.072, { id: MARBLE })]);
}
function forearm() {
	const s = [muscle([0, -0.02, 0], [0, -0.16, 0], [0, -0.28, 0], 0.215, 0.250, 0.215, MEAT, { k: 0.04, tendon: 0 }), muscle([0, -0.42, 0], [0, -0.50, 0], [0, -0.58, 0], 0.190, 0.205, 0.165, MEAT, { k: 0.03, tendon: 0 }), muscle([0, -0.58, 0], null, [0, -L.forearm, 0], 0.13, 0.13, 0.13, MEAT, { k: 0.03 })];
	return join([skin(s, 0.064, { id: MARBLE })]);
}
const FINGER = i => { const x = -0.128 + i * 0.086, r = 0.062 - Math.abs(i - 1.2) * 0.004; return muscle([x, -0.27, 0.07], [x * 1.05, -0.40, -0.09], [x * 0.95, -0.20, -0.195], r, r * 1.12, r * 0.92, MEAT, { k: 0.012 }); };
function hand() {   // a fat fist: its back to +Z, its fingers shut toward -Z, its thumb over them
	const s = [muscle([0, -0.08, 0.0], [0, -0.17, 0.02], [0, -0.24, 0.0], 0.145, 0.185, 0.165, MEAT, { k: 0.05, tendon: 0 }), ball([0.07, -0.19, -0.03], 0.13, MEAT, { k: 0.05 }), ball([-0.07, -0.19, -0.03], 0.13, MEAT, { k: 0.05 }), FINGER(0), FINGER(1), FINGER(2), muscle([-0.15, -0.09, -0.03], [-0.215, -0.20, -0.17], [-0.045, -0.255, -0.265], 0.075, 0.074, 0.056, MEAT, { k: 0.014 })];
	return join([skin(s, 0.044, { id: MARBLE }), tag(tube([[0.12, -0.24, 0.02], [0.13, -0.28, 0.0], [0.13, -0.30, -0.01]], [0.055, 0.050, 0.01], 7, BONE, { ao: 1 }), MEATY)]);   // (what its little finger leaves)
}
const finger = () => join([skin([FINGER(3)], 0.040, { id: MARBLE })]);
function thigh() {
	const s = [ball([0, 0, 0], 0.36, MEAT, { k: 0.05 }), muscle([0.01, -0.05, 0], [0.02, -0.20, 0], [0, -0.36, 0], 0.37, 0.395, 0.34, MEAT, { k: 0.05, tendon: 0 }), muscle([0, -0.54, 0], [0, -0.65, 0], [0, -0.76, 0], 0.315, 0.325, 0.26, MEAT, { k: 0.035, tendon: 0 })];
	return join([skin(s, 0.092, { id: MARBLE })]);
}
function shin() {
	const s = [muscle([0, -0.02, 0], [0, -0.17, 0.02], [0, -0.32, 0.01], 0.265, 0.295, 0.245, MEAT, { k: 0.04, tendon: 0 }), muscle([0, -0.47, 0], [0, -0.56, 0], [0, -0.64, 0], 0.215, 0.225, 0.185, MEAT, { k: 0.03, tendon: 0 })];
	return join([skin(s, 0.080, { id: MARBLE })]);
}
function foot() {   // (origin: the ankle, toes along -Z)
	const s = [muscle([0, -0.05, 0.10], [0, -0.07, -0.08], [0.0, -0.09, -0.32], 0.175, 0.185, 0.155, MEAT, { k: 0.05, tendon: 0 }), muscle([-0.09, -0.10, -0.33], null, [0.11, -0.10, -0.30], 0.11, 0.115, 0.10, MEAT, { k: 0.05 }), ball([0, 0.02, 0.0], 0.155, MEAT, { k: 0.05 })];
	[[-0.135, -0.075, -0.46, 0.088], [-0.035, -0.07, -0.485, 0.064], [0.045, -0.075, -0.47, 0.058], [0.115, -0.08, -0.44, 0.053], [0.172, -0.085, -0.395, 0.048]].forEach(([x, y, z, r]) => s.push(muscle([x * 0.95, y - 0.01, z + 0.09], null, [x, y + 0.01, z], r * 0.85, r * 0.9, r, MEAT, { k: 0.014 })));
	return join([skin(s, 0.054, { id: MARBLE })]);
}
function wing() {   // the right one, spread along +X, its flat side along Z; its root is where it turns
	const m = [skin([muscle([0, 0, 0], [0.30, 0.20, 0], [0.66, 0.30, 0], 0.125, 0.115, 0.055, MEAT, { k: 0.04, tendon: 0 }), ball([0, 0, 0], 0.145, MEAT, { k: 0.05 })], 0.062, { id: MARBLE })];
	const feather = (a, d, l, w, z) => {   // (its tip is gold)
		const e = V.norm(d), bend = [0.02, -0.10 * l, 0], at = t => V.add(V.add(a, V.mul(e, l * t)), V.add(V.mul(bend, t * t), [0, 0, z])), pts = [0, 0.35, 0.72, 0.80], r = [0.55, 1.0, 1.0, 0.9];
		m.push(tag(tube(pts.map(at), r.map(x => x * w), 6, BONE, { flat: 0.26, up: [0, 0, 1], ao: 1 }), MARBLE), tag(tube([0.68, 0.82, 0.94, 1.0].map(at), [1.03, 1.0, 0.66, 0.06].map(x => x * w), 6, BONE, { flat: 0.32, up: [0, 0, 1], ao: 1 }), GOLD));
	};
	for (let i = 0; i < 7; i++) { const t = i / 6, a = V.lerp([0.62, 0.27, 0], [0.10, -0.02, 0], t), q = 0.62 - t * 1.95; feather(a, [Math.cos(q), Math.sin(q), 0], 0.62 - t * 0.24, 0.074, 0.012 * (i % 2)); }
	for (const z of [-0.06, 0.06]) for (let i = 0; i < 5; i++) { const t = i / 4, a = V.lerp([0.58, 0.28, 0], [0.12, 0.02, 0], t), q = 0.55 - t * 1.75; feather(a, [Math.cos(q), Math.sin(q), 0], 0.33 - t * 0.10, 0.066, z); }
	return join(m);
}

exports.L = L; exports.PIVOT = PIVOT; exports.JAW = JAW;
exports.build = () => {
	const o = { belly: belly(), chest: chest(), head: head(), jaw: jaw() };
	for (const [k, m] of Object.entries({ arm: arm(), forearm: forearm(), hand: hand(), finger: finger(), thigh: thigh(), shin: shin(), foot: foot(), wing: wing() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};

// ---- how it is drawn: blue-grey veins in the marble, a few cracks, frowns, the folds of the cloth
const mat = (q, i) => Math.round(q.C[i * 4 + 3] * 10);
// a walk over its skin from vertex i or a place, that turns this wild; what it passes, to put a stroke through
function walk(q, p, n, way, long, step, wild, T) {
	const pts = [], ns = []; let at = p, m = n, d = V.norm(way);
	for (let k = 0; k * step < long; k++) { const f = q.feel(q.fold, at, m); if (!f) break; at = f.p; m = f.n; pts.push(V.add(at, V.mul(m, 0.0004))); ns.push(m); d = V.add(d, V.mul(V.cross(m, d), (T.rnd() - 0.5) * wild)); d = V.norm(V.sub(d, V.mul(m, V.dot(d, m)))); at = V.add(at, V.mul(d, step)); }
	return { pts, ns, d };
}
function veins(q, S, how, long, T) {
	const lay = new Float32Array(q.ink.length).fill(-1), ok = []; for (let i = 0; i < q.n; i++) if (mat(q, i) === MARBLE && S[i] > 0.72) ok.push(i);
	const lean = V.norm([0.7, 1, 0.25]);   // (they all run about the same way through the stone)
	for (let k = 0; k < how && ok.length; k++) {
		const i = ok[Math.floor(T.rnd() * ok.length)], n = q.nor(i), side = V.cross(n, lean), w = 0.0024 + 0.0034 * T.rnd() * T.rnd(), l = long * (0.5 + T.rnd());
		const put = (p, n0, d, l0, w0) => { const a = walk(q, p, n0, d, l0, 0.012, 1.1, T); if (a.pts.length > 2) q.stroke(a.pts, a.pts.map((_, j) => { const u = j / (a.pts.length - 1); return w0 * Math.pow(Math.sin(Math.PI * T.clamp(u, 0.04, 0.96)), 0.5) * (0.55 + 0.9 * T.noise(p[0] * 9 + j * 0.45, 3, 7)); }), a.ns, { to: lay }); return a; };
		const a = put(q.p(i), n, V.add(lean, V.mul(side, (T.rnd() - 0.5) * 0.9)), l, w);
		for (let b = 0; b < 2; b++) if (a.pts.length > 8 && T.rnd() < 0.7) { const j = 3 + Math.floor(T.rnd() * (a.pts.length - 6)); put(a.pts[j], a.ns[j], V.add(V.sub(a.pts[j + 1], a.pts[j - 1]).map(x => x * 40), V.mul(side, T.rnd() < 0.5 ? 0.9 : -0.9)), l * 0.45, w * 0.7); }
	}
	for (let i = 0; i < lay.length; i++) if (lay[i] > -0.002) q.paint[i] -= 0.62 * T.clamp(lay[i] / 0.0012 + 0.5, 0, 1);
}
// a crack: jagged, thick where it begins, with a branch or two. at, way: metres on this piece
function crack(q, at, way, long, wide, T, deep = 0) {
	const p = V.mul(at, exports.comic.big); let best = 0, bd = 1e9; for (let i = 0; i < q.n; i++) { if (mat(q, i) !== MARBLE) continue; const d = V.len(V.sub(q.p(i), p)); if (d < bd) { bd = d; best = i; } }
	let pts = [], ns = [], a = q.p(best), n = q.nor(best), d = V.norm(way); const main = d, N = Math.max(Math.round(long * exports.comic.big / 0.017), 3);
	for (let k = 0; k <= N; k++) { const f = q.feel(q.fold, a, n); if (!f) break; a = f.p; n = f.n; pts.push(V.add(a, V.mul(n, 0.0004))); ns.push(n); const s = V.cross(n, main); d = V.norm(V.add(main, V.mul(s, (k % 2 ? 1 : -1) * (0.35 + 0.75 * T.rnd())))); d = V.norm(V.sub(d, V.mul(n, V.dot(d, n)))); a = V.add(a, V.mul(d, 0.010 + 0.014 * T.rnd())); }
	if (pts.length < 2) return; q.stroke(pts, pts.map((_, k) => wide * Math.pow(1 - k / (pts.length - 0.5), 0.7) * (0.7 + 0.6 * T.rnd())), ns);
	if (deep < 1) for (const k of [Math.floor(pts.length * 0.35), Math.floor(pts.length * 0.65)]) if (k > 0) crack(q, V.mul(pts[k], 1 / exports.comic.big), V.add(main, V.mul(V.cross(ns[k], main), T.rnd() < 0.5 ? 1.1 : -1.1)), long * 0.38, wide * 0.6, T, deep + 1);
}
// the line in a fold of fat that goes round an arm or a leg at this height, thick and thin, broken here and there. at: [height, how far out it is, how thick]
function fold(q, [y, r, wide], T) {
	const big = exports.comic.big, N = 64, from = T.rnd() * Math.PI * 2; let pts = [], ns = [];
	const put = () => { if (pts.length > 4) q.stroke(pts, pts.map((_, k) => { const u = k / (pts.length - 1); return wide * Math.pow(Math.sin(Math.PI * T.clamp(u, 0.03, 0.97)), 0.6) * (0.65 + 0.7 * T.noise(k * 0.31 + from, y * 9, 2)); }), ns); pts = []; ns = []; };
	for (let i = 0; i <= N; i++) { const a = from + i / N * Math.PI * 2, n = [Math.cos(a), 0, Math.sin(a)], f = q.feel(q.fold, V.mul([n[0] * r, y + 0.012 * Math.sin(a * 2 + from), n[2] * r], big), n); if (!f || T.noise(a * 1.3 + 5, y * 7, 4) > 0.74) { put(); continue; } pts.push(V.add(f.p, V.mul(f.n, 0.0004))); ns.push(f.n); }
	put();
}
const stone = (how, long, cracks, more) => (q, S, T) => { veins(q, S, how, long, T); for (const [at, way, l, w] of cracks) crack(q, at, way, l, w, T); if (more) more(q, S, T); };
const folds = (...list) => (q, S, T) => { for (const at of list) fold(q, at, T); };
// lines by hand over its front; places in metres
const lines = (q, list) => { for (const [pts, w, o] of list) for (const s of [1, -1]) q.line(pts.map(p => [p[0] * s * exports.comic.big, p[1] * exports.comic.big]), w, o); };
const face = q => lines(q, [[[[0.05, 1.08], [0.18, 1.17], [0.36, 1.11]], 0.0026], [[[0.04, 1.17], [0.17, 1.26], [0.30, 1.21]], 0.0020], [[[0.045, 0.99], [0.05, 0.90], [0.035, 0.82]], 0.0028], [[[0.10, 0.60], [0.22, 0.50], [0.30, 0.36]], 0.0030], [[[0.15, 0.625], [0.28, 0.565], [0.42, 0.63]], 0.0022]]);
exports.comic = {
	big: 0.42, texel: 0.0036,
	ink: { shut: 0.62, black: 0.50, nicks: 3, folds: 1.9, forms: 1.5, under: 0.10, mats: { [MARBLE]: { light: 0.05, blotch: 0.20 }, [GOLD]: { shut: 0.55, light: 0.02 }, [CLOTH]: { light: -0.02, blotch: 0.24 }, [MOUTH]: { shut: 0.3, under: 0 }, [MEATY]: { shut: 0.3 },
		[TEAR]: { plain: true, tone: (p, n) => (n[1] * 0.70 - n[2] * 0.60 - n[0] * 0.38 > 0.955 ? 0.9 : 0.5) } } },
	pieces: {
		belly: { nicks: 4, hand: stone(16, 0.30, [[[0.52, 0.72, -0.62], [-0.75, -0.8, 0], 0.72, 0.0076], [[-0.60, 0.40, 0.60], [0.8, -0.5, 0.1], 0.6, 0.0060]]) },
		chest: { hand: stone(12, 0.26, [[[-0.42, 0.52, -0.22], [0.6, -0.8, 0], 0.42, 0.0062], [[0.35, 0.40, 0.55], [-0.5, -1, 0], 0.6, 0.0062]]) },
		head: { apart: 0.0065, hand: stone(9, 0.20, [[[-0.30, 1.22, -0.52], [0.55, -1, 0], 0.36, 0.0056], [[0.60, 0.42, -0.24], [-0.9, -0.5, 0], 0.26, 0.0036]], face) },
		jaw: { apart: 0.006, nicks: 0, hand: stone(3, 0.12, []) },
		arm_r: { hand: stone(6, 0.20, [[[0.25, -0.1, -0.12], [-0.4, -1, 0], 0.40, 0.0052]], folds([-0.43, 0.21, 0.0056])) }, forearm_r: { hand: stone(5, 0.18, [], folds([-0.35, 0.18, 0.0050], [-0.585, 0.14, 0.0042])) }, hand_r: { apart: 0.006, nicks: 0, hand: stone(3, 0.10, [[[0.02, -0.12, 0.18], [0.5, -1, 0], 0.18, 0.0034]]) }, finger_r: { nicks: 0 },
		thigh_r: { hand: stone(8, 0.24, [[[-0.10, -0.62, -0.30], [0.7, 1, 0], 0.46, 0.0058]], folds([-0.45, 0.28, 0.0066])) }, shin_r: { hand: stone(5, 0.18, [[[0.1, -0.1, -0.26], [-0.6, -1, 0], 0.30, 0.0044]], folds([-0.395, 0.20, 0.0056], [-0.63, 0.17, 0.0042])) }, foot_r: { apart: 0.006, nicks: 0, hand: stone(4, 0.12, [[[0.05, -0.2, -0.1], [-0.4, 0, -1], 0.24, 0.0036]]) },
		wing_r: { nicks: 0, hand: stone(3, 0.12, []) },
	},
	//        its dark places, its own colour, where it catches light: marble, dull gold, black water, cloth, the inside of its mouth, the meat under the stone
	paints: [['7d8fb8', 'c9d4e8', 'f6f9ff'], ['5a4722', 'a08440', 'd6bd78'], ['05050a', '0b0c14', '9fb4d2'], ['5b6076', '989db0', 'cfd2dc'], ['14060c', '2c0f18', '4a1a26'], ['1a0508', '2b070d', '48121b']],
};
