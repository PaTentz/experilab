// Big Mouth: a pair of lips as wide as a door on two short fat legs. No eyes, no arms. Its pieces; metres; it looks along -Z, up is Y. Both jaws turn round one axle through the
// corners of the mouth (their zero), so from the side it opens like a trap; the back of the upper one slides over the lower one. A thigh hangs on its hip, a shin on its knee.
//   bash tools/comic/make.sh big_mouth
const { V, BONE, tube, tag, skin, muscle, ball, mirrored, join, clamp, mix } = require('../comic/kit.js');
const SKIN = 0, LIPS = 1, TEETH = 2, GOLD = 3, TONGUE = 4, INSIDE = 5, GUM = 6, LUMP = 7;
const W = 1.0, RAD = Math.PI / 180, hump = (x, w) => Math.exp(-x * x / (w * w)), h1 = i => { const x = Math.sin(i * 127.1 + 11.7) * 43758.5453; return x - Math.floor(x); };

// A spot on it: a = how far to the side (degrees, -90..90: its corners), f = how far round the axle (degrees: 0 in front, 90 on top, 180 behind), r = how far out (1 = its hide).
const thin = a => Math.pow(Math.max(Math.cos(a * RAD), 0), 0.72);
const round = (a, f) => (0.585 + 0.030 * Math.cos(f * RAD) + 0.012 * Math.sin(f * RAD)) * thin(a);
const at = (a, f, r) => { const R = round(a, f) * r; return [W * Math.sign(a) * Math.pow(Math.abs(Math.sin(a * RAD)), 0.92), R * Math.sin(f * RAD), -R * Math.cos(f * RAD)]; };
const spot = p => { const s = clamp(Math.pow(Math.abs(p[0]) / W, 1 / 0.92), 0, 1); return { a: Math.sign(p[0]) * Math.asin(s) / RAD, f: Math.atan2(p[1], -p[2]) / RAD }; };
// where its lips begin (their edge) and end (where the hide begins), degrees round the axle
const upEdge = a => 15 - 3.0 * hump(a, 9) + 1.5 * hump(Math.abs(a) - 20, 10) + 7 * hump(a - 40, 17), upEnd = a => upEdge(a) + 33 - 5.5 * hump(a, 8) + 3.0 * hump(Math.abs(a) - 15, 9);
const lowEdge = a => -12.5 + 1.5 * hump(a, 10) - 1.0 * hump(Math.abs(a) - 26, 12), lowEnd = a => lowEdge(a) - 36 - 3 * hump(Math.abs(a) - 18, 14);

const N = 20, COLS = Array.from({ length: N + 1 }, (_, j) => { const t = j / N * 2 - 1; return 90 * (0.62 * t + 0.38 * Math.sin(t * Math.PI / 2)); });
// a sheet of points, rows by columns, soft; `out(p, i, j)`: roughly the way it faces. swell(p): how much of it swells
function sheet(rows, id, out, o = {}) {
	const n = rows[0].length, m = { P: [], N: [], UV: [], C: [], idx: [] }, get = (i, j) => rows[clamp(i, 0, rows.length - 1)][o.turned ? (j + n - 1) % (n - 1) : clamp(j, 0, n - 1)];
	rows.forEach((row, i) => row.forEach((p, j) => {
		let g = V.cross(V.sub(get(i, j + 1), get(i, j - 1)), V.sub(get(i + 1, j), get(i - 1, j))); const w = V.norm(out(p, i, j));
		g = V.len(g) < 1e-9 ? w : V.norm(g); if (V.dot(g, w) < 0) g = V.mul(g, -1);
		if (!o.turned && (j === 0 || j === n - 1)) g = [Math.sign(p[0]), 0, 0];
		m.P.push(p); m.N.push(o.flat ? w : g); m.UV.push([0, 0]); m.C.push([o.swell ? o.swell(p) : 0, o.light ? o.light(p, i, j) : 1, 0, id / 10]);
	}));
	for (let i = 0; i + 1 < rows.length; i++) for (let j = 0; j + 1 < n; j++) {
		const a = i * n + j, b = a + n;
		for (const t of [[a, a + 1, b], [a + 1, b + 1, b]]) {
			const [p, q, r] = t.map(x => m.P[x]), g = V.cross(V.sub(q, p), V.sub(r, p)); if (V.len(g) < 1e-9) continue;
			m.idx.push(...(V.dot(g, V.add(V.add(m.N[t[0]], m.N[t[1]]), m.N[t[2]])) < 0 ? t : [t[0], t[2], t[1]]));
		}
	}
	return m;
}
const row = (f, r) => COLS.map(a => at(a, f(a), r(a)));
const fromAxle = p => V.add([p[0] * 0.25, p[1], p[2]], [0, 1e-4, 0]);

// One lip, from inside over its edge to the hide. s: 1 = the upper one, -1 = the lower; fat: how far it stands out.
function lip(edge, end, s, fat) {
	const T = [[0.30, -0.80], [0.05, -0.36], [0.0, 0.22], [0.10, 0.72], [0.32, 1.0], [0.58, 0.94], [0.83, 0.56], [1.0, 0.02]], big = a => fat * (1 - 0.18 * hump(a, s > 0 ? 5 : 4) + (s > 0 ? 0.10 * hump(a, 12) : 0.12 * hump(Math.abs(a) - 16, 12)));
	return sheet(T.map(([t, h]) => row(a => mix(edge(a), end(a), t), a => 1 + big(a) * h)), LIPS, (p, i, j) => i === 0 ? [0, -s * 0.4, 1] : V.sub(p, at(COLS[j], edge(COLS[j]) + s * 15, 0.99)), { light: (p, i) => [0.35, 0.7, 1, 1, 1, 1, 1, 0.8][i] });
}
// A tooth: a square block with soft corners, from its root to its end. c = its root's middle, down = the way it grows, side = along the row, w and t half its width and thickness.
function tooth(c, down, side, w, t, long, id, worn = 0) {
	const face = V.norm(V.cross(side, down)), ring = (k, l, e) => Array.from({ length: 9 }, (_, i) => { const q = i / 8 * Math.PI * 2 + Math.PI / 8, x = Math.sign(Math.cos(q)) * Math.pow(Math.abs(Math.cos(q)), 0.45) * w * k, y = Math.sign(Math.sin(q)) * Math.pow(Math.abs(Math.sin(q)), 0.6) * t * k; return V.add(c, V.add(V.add(V.mul(side, x), V.mul(face, y)), V.mul(down, l + e * x / w))); });
	const mid = V.add(c, V.mul(down, long * 0.5)), rows = [ring(0.86, 0, 0), ring(1.0, long * 0.80, worn * 0.5), ring(0.82, long, worn), ring(0, long * 0.985, 0)];
	return sheet(rows, id, (p, i) => i > 2 ? down : V.add(V.sub(p, mid), i === 2 ? V.mul(down, 0.06) : [0, 0, 0]), { turned: true, light: (p, i) => i === 0 ? 0.5 : 1 });
}
// list: [side (degrees), half its width, how long, turned, id]. f = where the gum is, s = -1: they hang, 1: they stand
function teeth(list, f, r, s) {
	return list.map(([a, w, long, turn, id], i) => {
		const k = Math.pow(thin(a), 0.6), c = at(a, f(a), r), side = V.norm(V.sub(at(a + 3, f(a), r), at(a - 3, f(a), r))), o = V.norm([c[0] * 0.8, 0, c[2]]), down = V.norm(V.add(V.norm(V.sub(at(a, f(a) + s * 12, r), c)), V.add(V.mul(o, 0.12), V.mul(side, turn))));
		return tooth(c, down, V.norm(V.sub(side, V.mul(down, V.dot(side, down)))), w * mix(k, 1, 0.35), 0.052, long * k, id ?? TEETH, 0.012 * (h1(i + (s > 0 ? 40 : 0)) - 0.5) * 2);
	});
}
const gum = (f, r, s) => sheet([[11, -0.055], [-6, -0.035], [-9.5, 0.04], [-5, 0.110], [4, 0.10]].map(([d, h]) => row(a => f(a) + d * s, () => r + h)), GUM, (p, i, j) => V.sub(p, at(COLS[j], f(COLS[j]) + 3 * s, r + 0.03)), { light: (p, i) => [0.5, 0.8, 1, 1, 0.8][i] });

const ROLLS = 100, back = a => 163 + 14 * hump(a, 38);   // the three rolls of fat on the back of its neck: from where to where (there its upper half ends), degrees
const rolled = (a, f) => (f - ROLLS) / (back(a) - ROLLS) * 3;   // in which roll this is (0..3)
const cheeks = a => 0.115 * hump(Math.abs(a) - 50, 16);
// Where its cheeks blow up: beside the corners of its mouth, not at the lips themselves (they'd come away from its hide).
// (Beside the axle they go all the way round to its neck, the same on both jaws: there these two meet.)
const cheek = (a, f, end) => { const out = Math.abs(a); return out > 88 ? 0.15 : hump(out - 72, 26) * (f < 135 ? hump(f - 135, 62) : mix(hump(f - 135, 40), 1, clamp((out - 52) / 18, 0, 1))) * clamp((f - end) / 24, 0, 1); };
const upSwell = p => { const { a, f } = spot(p); return clamp(cheek(a, f, upEnd(a) + 2), 0, 1); };
const lowSwell = p => { const { a, f } = spot(p); return clamp(cheek(a, -f, 2 - lowEnd(a)) + hump(a, 46) * hump(f + 96, 30), 0, 1); };
const FOLD = a => 62 + Math.abs(a) * 0.32;   // where the fold runs from the middle down to each corner

function upper() {
	const g = a => upEdge(a) + 13, parts = [lip(upEdge, upEnd, 1, 0.235)];
	const F = [0, 0.11, 0.28, 0.48, 0.70, 0.90, 1, 1.12, 1.5, 1.88, 2, 2.12, 2.5, 2.88, 3, 3.12, 3.5, 3.85, 4];   // (0..1: from the lip to the first roll, 1..4: the rolls)
	const hide = (a, t) => {
		const f = t < 1 ? mix(upEnd(a), ROLLS, t) : mix(ROLLS, back(a), (t - 1) / 3);
		let r = 1 + 0.085 * hump(a, 42) * hump(f - 98, 42) + cheeks(a) * hump(f - 78, 34) - 0.040 * hump(a, 4.5) * hump(f - 50, 16) + 0.022 * hump(Math.abs(a) - 9, 5) * hump(f - 50, 15);   // (the groove under a nose it hasn't got)
		r -= 0.035 * hump(f - FOLD(a), 6) * clamp((Math.abs(a) - 14) / 14, 0, 1);
		if (t > 1) r += (0.150 * Math.sqrt(Math.abs(Math.sin(t * Math.PI))) - 0.085) * Math.pow(thin(a), 0.5) * clamp((t - 1) * 5, 0, 1);
		return at(a, f, r);
	};
	parts.push(sheet(F.map(t => COLS.map(a => hide(a, t))), SKIN, fromAxle, { swell: upSwell, light: (p, i) => i === 0 ? 0.75 : 1 }), sheet([COLS.map(a => hide(a, 4)), row(a => back(a) - 4, () => 0.84)], SKIN, () => [0, -1, 0.05], { flat: true, light: () => 0.3 }));
	parts.push(gum(g, 0.80, 1));
	parts.push(sheet([[a => g(a) + 11, 0.76], [() => 42, 0.60], [() => 48, 0.36], [() => 75, 0.14], [() => 190, 0.11]].map(([f, r]) => row(f, () => r)), INSIDE, (p, i) => [0, -1, i > 2 ? 0.6 : -0.3], { light: (p, i) => [0.45, 0.3, 0.15, 0.1, 0.1][i] }));
	parts.push(...teeth([[-60, 0.094, 0.235, -0.05], [-43, 0.108, 0.285, 0.05], [-26, 0.112, 0.300, -0.03], [-8.6, 0.124, 0.345, 0.03], [9.6, 0.122, 0.325, -0.05], [27, 0.110, 0.305, 0.06, GOLD], [44, 0.104, 0.265, -0.09], [61, 0.090, 0.235, 0.04]], g, 0.84, -1));
	// what hangs at the back of its throat, and a mole with one hair
	parts.push(tag(tube([[0, 0.12, -0.17], [0, 0.03, -0.20], [0, -0.04, -0.21], [0, -0.075, -0.20]], [0.034, 0.038, 0.056, 0.006], 6, BONE, { ao: 1 }), GUM));
	const m = at(-29, 58, 1.02), o = V.norm([m[0] * 0.5, m[1], m[2]]), h = V.add(m, V.mul(o, 0.035));
	parts.push(tag(tube([V.add(m, V.mul(o, -0.02)), V.add(m, V.mul(o, 0.022)), V.add(m, V.mul(o, 0.040)), V.add(m, V.mul(o, 0.046))], [0.046, 0.044, 0.028, 0.004], 7, BONE, { ao: 1, up: [1, 0, 0] }), GUM));
	parts.push(tag(tube([h, V.add(h, [-0.03, 0.09, -0.05]), V.add(h, [-0.09, 0.14, -0.10]), V.add(h, [-0.17, 0.13, -0.13])], [0.011, 0.009, 0.007, 0.002], 4, BONE, { ao: 1 }), INSIDE));
	return join(parts);
}
function lower() {
	const g = a => lowEdge(a) - 12, parts = [lip(lowEdge, lowEnd, -1, 0.275)], F = [0, 0.045, 0.10, 0.17, 0.25, 0.34, 0.45, 0.57, 0.70, 0.84, 1], end = -201;
	const hide = (a, t) => {
		const f = mix(lowEnd(a), end, t), nest = 0.135 * clamp((-f - 95) / 45, 0, 1);   // (its back lies inside the upper half's)
		return at(a, f, 1 - nest + 0.055 * hump(f + 66, 13) * hump(a, 24) - 0.075 * hump(a, 3.8) * hump(f + 64, 13) + cheeks(a) * 0.9 * hump(f + 64, 26) - 0.030 * hump(f + 82, 5) * hump(a, 34) + 0.05 * hump(f + 100, 15) * hump(a, 50));   // (a chin with a cleft, a second one under it)
	};
	parts.push(sheet(F.map(t => COLS.map(a => hide(a, t))), SKIN, fromAxle, { swell: lowSwell, light: (p, i) => i === 0 ? 0.7 : 1 }));
	parts.push(gum(g, 0.76, -1));
	parts.push(sheet([[a => g(a) - 11, 0.72], [() => -48, 0.60], [() => -56, 0.36], [() => -90, 0.14], [() => -170, 0.11]].map(([f, r]) => row(f, () => r)), INSIDE, (p, i) => [0, 1, i > 2 ? 0.6 : -0.3], { light: (p, i) => [0.45, 0.3, 0.15, 0.1, 0.1][i] }));
	parts.push(...teeth([[-54, 0.092, 0.200, 0.06], [-35.5, 0.106, 0.245, -0.05], [-17, 0.108, 0.230, 0.07], [1.5, 0.110, 0.255, -0.03], [38, 0.104, 0.235, 0.05], [55.5, 0.088, 0.200, -0.05]], g, 0.78, 1));
	return join(parts);
}
// Its tongue: flat and fat, a groove down its middle, from its root (its zero) to its tip in front.
function tongue() {
	const L = [[0.05, 0.02, 0.10, 0.05], [0.0, 0.02, 0.17, 0.085], [-0.13, 0.040, 0.235, 0.105], [-0.27, 0.050, 0.265, 0.105], [-0.40, 0.030, 0.255, 0.095], [-0.50, -0.015, 0.205, 0.080], [-0.565, -0.065, 0.115, 0.052], [-0.585, -0.085, 0.005, 0.004]], n = 12;
	return sheet(L.map(([z, y, w, h]) => Array.from({ length: n + 1 }, (_, i) => { const q = i / n * Math.PI * 2, x = Math.cos(q) * w, up = Math.sin(q); return [x, y + up * h * (up > 0 ? 0.9 : 1) - (up > 0 ? 0.035 * hump(x, 0.05) * Math.min(w / 0.2, 1) : 0), z]; })), TONGUE, (p, i, j) => [Math.cos(j / n * Math.PI * 2), Math.sin(j / n * Math.PI * 2), i > 5 ? -0.8 : 0], { turned: true, light: (p, i) => i < 1 ? 0.6 : 1 });
}
// The lump it spits: a round glob with smaller ones in it. One metre across (its scene and its mouth make it smaller).
// What it chewed up: a few fat blobs run together. [where, how big]
const BLOBS = [[[0, 0, 0], 0.33], [[0.20, 0.13, -0.10], 0.24], [[-0.21, 0.07, -0.12], 0.22], [[0.05, -0.20, -0.09], 0.23], [[-0.09, 0.21, 0.10], 0.21], [[0.20, -0.11, 0.13], 0.21], [[-0.18, -0.15, 0.10], 0.22], [[0.05, 0.02, -0.29], 0.15], [[0.02, 0.05, 0.27], 0.17]];
const lump = () => skin(BLOBS.map(([c, r]) => ball(c, r, 0, { k: 0.05 })), 0.12, { id: LUMP });
const HIP = [0.375, -0.47, 0.0], HIP_TO_KNEE = [-0.135, -0.34, -0.035], KNEE_TO_FOOT = [0.075, -0.39, 0.03];
const thigh = () => skin([muscle([0.03, 0.0, 0.01], [0.03, -0.14, 0.0], HIP_TO_KNEE, 0.12, 0.212, 0.118, 0, { k: 0.05 }), ball(V.add(HIP_TO_KNEE, [0, 0.005, -0.035]), 0.108, 0, { k: 0.05 })], 0.075, { id: SKIN });
function shin() {
	const [x, y, z] = KNEE_TO_FOOT, toe = i => { const t = i / 4, out = mix(-0.115, 0.150, t), s = [0.066, 0.050, 0.047, 0.044, 0.041][i]; return { a: [x + out * 0.75, y + 0.055, z - 0.20], b: [x + out * 1.12 + 0.02, y + s * 0.92, z - [0.335, 0.335, 0.315, 0.285, 0.250][i]], s }; };
	const T = [0, 1, 2, 3, 4].map(toe);
	const flesh = skin([muscle([0, 0, 0], [0.045, -0.15, 0.025], [x, y + 0.13, z + 0.01], 0.112, 0.142, 0.090, 0, { k: 0.05 }), muscle([x, y + 0.12, z + 0.02], [x + 0.005, y + 0.085, z - 0.08], [x + 0.02, y + 0.062, z - 0.21], 0.095, 0.108, 0.070, 0, { k: 0.06 }), ball([x - 0.005, y + 0.070, z + 0.075], 0.080, 0, { k: 0.05 }),
		muscle([x - 0.06, y + 0.055, z - 0.16], null, [x + 0.10, y + 0.050, z - 0.15], 0.062, 0.070, 0.050, 0, { k: 0.05 }), ...T.map(t => muscle(t.a, null, t.b, t.s * 0.8, t.s, t.s, 0, { k: 0.022 }))], 0.050, { id: SKIN });
	const nails = T.map(t => tag(tube([V.add(t.b, [0, t.s * 0.78, t.s * 0.10]), V.add(t.b, [0, t.s * 0.80, -t.s * 0.40]), V.add(t.b, [0, t.s * 0.48, -t.s * 0.98])], [t.s * 0.40, t.s * 0.66, t.s * 0.56], 5, BONE, { ao: 1, flat: 0.40, up: [0, 1, 0.3] }), TEETH));
	return join([flesh, ...nails]);
}
// One of its teeth, loose, root and all (it's a bag of them once it's dead).
const loose = () => join([tooth([0, 0, 0], [0, -1, 0], [1, 0, 0], 0.115, 0.055, 0.20, TEETH, 0.01), ...[-1, 1].map(s => tag(tube([[s * 0.055, -0.03, 0], [s * 0.060, 0.06, 0.005], [s * 0.040, 0.15, 0.015]], [0.052, 0.040, 0.006], 5, BONE, { ao: 1, up: [0, 0, 1] }), TEETH))]);
exports.build = () => ({ upper: upper(), lower: lower(), tongue: tongue(), lump: lump(), tooth: loose(), thigh_r: thigh(), thigh_l: mirrored('thigh_r'), shin_r: shin(), shin_l: mirrored('shin_r') });
Object.assign(exports, { HIP, HIP_TO_KNEE });

// ---------------------------------------------------------------- its drawing
// what this spot is made of, and where it is in metres
const each = (q, big, fn) => { for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const a = q.I[q.own[i]]; fn(i, Math.round(q.C[a * 4 + 3] * 10), [q.X[i * 3] / big, q.X[i * 3 + 1] / big, q.X[i * 3 + 2] / big], [q.N[a * 3], q.N[a * 3 + 1], q.N[a * 3 + 2]]); } };
const BIG = 0.5, far = (a, f, d) => Math.abs(d) * RAD * round(a, f);   // (degrees round the axle, in metres)
const wide = (a, b) => Math.abs(at(a, 0, 1)[0] - at(b, 0, 1)[0]);   // metres between two places along the mouth
// The lines along a lip: from its edge outward and from its border inward, fine ones between bold ones. t = 0 at the edge, 1 at the border
const CREASES = Array.from({ length: 27 }, (_, k) => ({ a: -78 + k * 6 + 3.4 * (h1(k + 3) - 0.5), long: 0.20 + 0.42 * Math.pow(h1(k + 50), 1.4), top: 0.10 + 0.24 * h1(k + 90), w: 0.0045 + 0.0045 * h1(k + 7), lean: (h1(k + 20) - 0.5) * 5 }));
function creases(a, t, p, T) {
	let best = -1;
	for (const c of CREASES) {
		const x = Math.abs(p[0] - at(c.a + c.lean * t, 0, 1)[0]) * 0.96 + 0.004 * (T.noise(t * 9, c.a, 3) - 0.5); if (x > 0.03) continue;
		if (t < c.long) best = Math.max(best, c.w * Math.pow(1 - Math.max(t, 0) / c.long, 0.7) - x);
		if (t > 1 - c.top) best = Math.max(best, c.w * 0.9 * (t - 1 + c.top) / c.top - x);
	}
	return best;
}
// Bristles: short strokes that grow the way `grow` says, where `where` is over 0. A field of places a hand apart, one in each.
function bristles(p, a, f, up, seed) {
	const u = p[0] / 0.075, v = f * RAD * 0.6 / 0.075; let best = -1;
	for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) {
		const x = Math.floor(u) + i, y = Math.floor(v) + j, k = x * 13 + y * 57 + seed; if (h1(k) < 0.25) continue;
		const du = (u - x - 0.15 - 0.7 * h1(k + 1)) * 0.075, dv = (v - y - 0.15 - 0.7 * h1(k + 2)) * 0.075, turn = (h1(k + 3) - 0.5) * 0.9 + (up ? 0.25 : -0.25), c = Math.cos(turn), s = Math.sin(turn), l = dv * c + du * s, w = du * c - dv * s, half = 0.013 + 0.007 * h1(k + 4);
		if (Math.abs(l) < half) best = Math.max(best, 0.0036 * (1 - Math.pow(Math.abs(l) / half, 2)) - Math.abs(w));
	}
	return best;
}
const lipLines = (edge, end) => (i, p, a, f, put, T) => { const t = (f - edge(a)) / (end(a) - edge(a)); put(i, creases(a, t, p, T)); };
const drawUpper = (q, S, T) => {
	const put = (i, v) => { if (v * BIG > q.ink[i]) q.ink[i] = v * BIG; }, lines = lipLines(upEdge, upEnd);
	each(q, BIG, (i, id, p, n) => {
		const { a, f } = spot(p), side = Math.abs(a), rough = T.noise(p[0] * 22, p[1] * 22, p[2] * 22) - 0.5;
		if (id === LIPS && Math.hypot(p[1], p[2]) > 0.93 * round(a, f)) lines(i, p, a, f, put, T);
		if (id === LIPS || id === SKIN) put(i, 0.0115 * T.clamp(thin(a) * 1.3, 0.35, 1) + rough * 0.004 - far(a, f, f - upEnd(a)));   // (where the lip ends)
		if (id !== SKIN) return;
		if (f > 40 && f < 82) {   // the groove in its middle, the fold to each corner
			const e = upEnd(a), t = (f - e) / (68 - e); if (t < 1) put(i, 0.0065 * Math.pow(T.clamp(1 - t, 0, 1), 0.6) - Math.abs(Math.abs(p[0]) - 0.115 + 0.045 * T.clamp(t, 0, 1)));
			if (side > 17 && side < 66) put(i, 0.0105 * Math.sin(Math.PI * T.clamp((side - 17) / 49, 0, 1)) + rough * 0.003 - far(a, f, f - FOLD(a) + 3 * Math.sin(side * 0.13)));
			if (side < 60 && f > e + 3 && f < 74 && T.noise(p[0] * 5, 3, f * 0.06) > 0.40 && side > 12) put(i, bristles(p, a, f, true, 5));
		}
		if (f > 90 || f < -90) {   // the rolls of its neck, and a few creases that run out of them
			const g = f < 0 ? f + 360 : f, k = rolled(a, g), r = Math.round(k), off = far(a, g, (k - r) * (back(a) - ROLLS) / 3);
			if (r >= 0 && r <= 2) put(i, (0.014 - 0.003 * (r === 0)) * T.clamp(1.12 - Math.pow(side / (r === 0 ? 50 : 72), 2), -1, 1) + rough * 0.010 - off);
			for (const [at0, from, dir, long] of [[-34, 1, 1, 0.42], [-29, 1, 1, 0.26], [22, 2, 1, 0.40], [27, 2, 1, 0.24], [41, 1, -1, 0.36], [-12, 2, -1, 0.34], [-7, 2, -1, 0.20], [52, 2, 1, 0.3], [-55, 2, -1, 0.34]]) { const l = (k - from) * dir / long; if (l > 0 && l < 1) put(i, 0.0068 * (1 - l) - Math.abs(p[0] - at(at0 + l * 5 * dir, 0, 1)[0])); }
			if (k > -0.9 && k < 0.95 && side < 52 && T.noise(p[0] * 4 + 9, 7, k * 1.7) > 0.46) put(i, bristles(p, a, g, false, 71));
		}
	});
};
const drawLower = (q, S, T) => {
	const put = (i, v) => { if (v * BIG > q.ink[i]) q.ink[i] = v * BIG; }, lines = lipLines(lowEdge, lowEnd);
	each(q, BIG, (i, id, p) => {
		const { a, f } = spot(p), side = Math.abs(a), rough = T.noise(p[0] * 22, p[1] * 22, p[2] * 22) - 0.5;
		if (id === LIPS && Math.hypot(p[1], p[2]) > 0.93 * round(a, f)) lines(i, p, a, f, put, T);
		if (id === LIPS || id === SKIN) put(i, 0.0115 * T.clamp(thin(a) * 1.3, 0.35, 1) + rough * 0.004 - far(a, f, f - lowEnd(a)));
		if (id !== SKIN || f > 0 || f < -170) return;
		if (f > -80 && f < -52) put(i, 0.0105 * Math.sin(Math.PI * T.clamp((f + 80) / 28, 0, 1)) + rough * 0.004 - Math.abs(p[0] + 0.012 * Math.sin(f * 0.3)));   // (its chin is two halves)
		put(i, 0.0115 * T.clamp(1.1 - Math.pow(side / 40, 2), -1, 1) + rough * 0.006 - far(a, f, f + 82 - 5 * hump(a, 26)));   // (a second chin)
		put(i, 0.0075 * T.clamp(1.1 - Math.pow((side - 30) / 24, 2), -1, 1) + rough * 0.006 - far(a, f, f + 104 + 6 * hump(a, 30)));
		if (f > -78 && f < lowEnd(a) - 3 && side < 56 && T.noise(p[0] * 5, 11, f * 0.06) > 0.42) put(i, bristles(p, a, f, false, 33));
	});
};
// flat tones: 0 = its dark paint, 0.5 = its own, 1 = where it catches the light. The lips shine: a long wet streak on each, broken in the middle.
const shine = (edge, end, s) => (p, n, k, T) => {
	const { a, f } = spot(p), t = (f - edge(a)) / (end(a) - edge(a)), soft = T.noise(p[0] * 7, p[1] * 7, p[2] * 7) - 0.5, out = Math.hypot(p[1], p[2]) / Math.max(round(a, f), 1e-3); if (out < 0.96) return 0.1;
	for (const [m, half, at0, w] of s > 0 ? [[-34, 21, 0.50, 0.135], [24, 15, 0.52, 0.115], [47, 5, 0.50, 0.07]] : [[-22, 19, 0.27, 0.125], [17, 10, 0.26, 0.085], [38, 6, 0.28, 0.06]]) { const x = (a - m) / half; if (Math.abs(x) < 1 && Math.abs(t - at0 - 0.05 * x) < w * Math.pow(1 - x * x, 0.6) * (1 + 0.35 * soft)) return 0.95; }
	return (s > 0 ? t < 0.17 + 0.10 * soft || t > 0.93 : t > 0.70 + 0.16 * soft || t < 0.02) ? 0.1 : 0.5;
};
const hideTone = (p, n, k, T) => {
	const big = T.noise(p[0] * 4, p[1] * 4 + 7, p[2] * 4) - 0.5, small = T.noise(p[0] * 13, p[1] * 13, p[2] * 13) - 0.5, up = n[1] * 0.75 - n[0] * 0.30 - n[2] * 0.22 + 0.55 * big + 0.12 * small;
	return up > 0.60 ? 0.9 : up < -0.42 ? 0.1 : 0.5;
};
const jaw = (hand, edge, end, s) => ({ nicks: 4, long: 0.030, apart: 0.013, hand, mats: {
	[SKIN]: { shut: 0.5, folds: 0.9, forms: 0.5, tone: hideTone }, [LIPS]: { shut: 0.5, folds: 0.2, forms: 0.1, tone: shine(edge, end, s) }, [INSIDE]: { shut: 0.2, folds: 0, forms: 0, tone: () => 0.5 },
	[TEETH]: { shut: 0.4, folds: 0.1, forms: 0, tone: (p, n, k, T) => { const e = Math.abs(p[1]) + 0.05 * (T.noise(p[0] * 16, p[1] * 5, 4) - 0.5); return s > 0 ? (e > 0.155 ? 0.1 : n[2] < -0.5 && T.noise(p[0] * 9, 8, p[1] * 4) > 0.44 ? 0.9 : 0.5) : (e > 0.115 ? 0.1 : 0.5); } },
	[GOLD]: { shut: 0.3, folds: 0.1, forms: 0, tone: (p, n) => { const l = p[1] * 5 + p[0] * 4 - 1.9; return l > 0.10 && l < 0.48 ? 0.95 : p[1] > 0.17 ? 0.1 : 0.5; } }, [GUM]: { shut: 0.5, folds: 0.5, forms: 0.3, tone: (p, n) => n[1] > 0.3 && n[2] < 0.2 ? 0.9 : 0.5 } } });
const drawTongue = (q, S, T) => each(q, BIG, (i, id, p, n) => {
	const put = v => { if (v * BIG > q.ink[i]) q.ink[i] = v * BIG; }; if (n[1] < -0.2) return;
	put(0.0095 * T.clamp((p[2] + 0.52) / 0.12, 0, 1) - Math.abs(p[0] - 0.018 * Math.sin(p[2] * 14)));
	for (const [x, z, l] of [[-0.13, -0.16, 0.05], [0.12, -0.22, 0.045], [-0.15, -0.31, 0.045], [0.14, -0.36, 0.05], [-0.10, -0.43, 0.035]]) { const d = Math.abs(p[0] - x); if (d < l) put(0.0055 * (1 - d / l) - Math.abs(p[2] - z + 4 * d * d)); }
});
const drawLump = (q, S, T) => each(q, BIG, (i, id, p) => {   // (where its blobs run into each other: a line, on the shaded side of each)
	const near = BLOBS.map(([c, r]) => ({ c, d: V.len(V.sub(p, c)) - r })).sort((x, y) => x.d - y.d), [m, o] = near, v = 0.020 - 0.55 * (o.d - m.d) - 0.012 * (T.noise(p[0] * 9, p[1] * 9, p[2] * 9) > 0.55);
	if (v * BIG > q.ink[i] && p[1] - (m.c[1] + o.c[1]) * 0.5 < 0.10) q.ink[i] = v * BIG;
});
const leg = o => ({ nicks: 4, long: 0.026, shut: 0.5, folds: 1.0, forms: 0.7, under: 0.1, mats: { [SKIN]: { tone: hideTone }, [TEETH]: { shut: 0.2, folds: 0, forms: 0, tone: (p, n) => n[1] > 0.6 ? 0.9 : 0.5 } }, ...o });
exports.comic = {
	big: BIG, texel: 0.0034, ink: { shut: 0.6, black: 0.50 },
	pieces: {
		upper: jaw(drawUpper, upEdge, upEnd, 1), lower: jaw(drawLower, lowEdge, lowEnd, -1), thigh_r: leg({ rings: [[-0.33, 3, 0.07]] }), shin_r: leg({ rings: [[-0.02, 3, 0.06], [-0.27, 2, 0.06]] }),
		tongue: { nicks: 0, hand: drawTongue, mats: { [TONGUE]: { shut: 0.4, folds: 0.2, forms: 0.2, tone: (p, n, k, T) => { const x = (p[0] + 0.115) / 0.055, z = (p[2] + 0.27) / 0.17; return n[1] > 0.3 && x * x + z * z < 1 + 0.6 * (T.noise(p[0] * 20, p[2] * 20, 2) - 0.5) ? 0.95 : n[1] < 0.05 ? 0.1 : 0.5; } } } },
		tooth: { nicks: 0, mats: { [TEETH]: { shut: 0.3, folds: 0.4, forms: 0.2, tone: (p, n) => p[1] > 0.02 ? 0.1 : n[0] < -0.2 || n[1] < -0.5 ? 0.9 : 0.5 } } },
		lump: { nicks: 0, hand: drawLump, mats: { [LUMP]: { shut: 0.2, folds: 0.3, forms: 0.2, tone: (p, n, k, T) => { const l = n[1] * 0.85 - n[0] * 0.45 - n[2] * 0.25 + 0.25 * (T.noise(p[0] * 9, p[1] * 9, p[2] * 9) - 0.5); return l > 0.80 ? 0.95 : l < -0.30 ? 0.1 : 0.5; } } } },
	},
	//        its dark places, its own colour, where it catches light
	paints: [['5c4560', 'a98a9c', 'cfb3bd'], ['3f1160', '7a2fa0', 'd9a6f0'], ['a08c5c', 'efe2b8', 'fff8e2'], ['6e430c', 'd49a22', 'ffe486'], ['0c1030', '27336e', '6f86c8'], ['050308', '0c060f', '2a1630'], ['24091f', '5a2147', '97567f'], ['5f6a1c', 'c3cc62', 'f1f3b4']],
};
