// Tenpin: a bowling pin of old bone, with a face on its belly. Three pieces: the belly (two empty eyes, the hole of its mouth, its upper teeth), the jaw (a flap that drops open, with the
// lower teeth) and the head (the black ring round its neck and the knob on it). Metres; it looks along -Z, up is Y. The belly stands on its origin, the jaw hangs on its lower edge, the head
// sits on the neck.
//   bash tools/comic/make.sh tenpin
const { V, BONE, tube, tag, join, clamp, mix } = require('../comic/kit.js');
const HIDE = 0, RING = 1, TOOTH = 2, MAW = 3;
const NECK = 1.255, JAW = [0, 0.350, -0.305];   // where the head sits, and where the jaw hangs
exports.NECK = NECK; exports.JAW = JAW;

// how wide it is at a height, foot to top
const WIDE = [[0, 0.185], [0.03, 0.212], [0.12, 0.247], [0.25, 0.312], [0.42, 0.378], [0.60, 0.402], [0.78, 0.377], [0.95, 0.305], [1.10, 0.218], [1.20, 0.168], [1.28, 0.146], [1.37, 0.150], [1.47, 0.186], [1.58, 0.222], [1.69, 0.224], [1.79, 0.182], [1.86, 0.110], [1.893, 0.030], [1.897, 0]];
function wide(y) {
	let i = 0; while (i < WIDE.length - 2 && y > WIDE[i + 1][0]) i++;
	const at = k => WIDE[clamp(k, 0, WIDE.length - 1)], [a, b, c, d] = [at(i - 1), at(i), at(i + 1), at(i + 2)], t = clamp((y - b[0]) / (c[0] - b[0]), 0, 1), h = c[0] - b[0];
	const m = (p, q) => q[0] === p[0] ? 0 : (q[1] - p[1]) / (q[0] - p[0]), s = m(a, c) * h, e = m(b, d) * h, t2 = t * t, t3 = t2 * t;
	return Math.max((2 * t3 - 3 * t2 + 1) * b[1] + (t3 - 2 * t2 + t) * s + (3 * t2 - 2 * t3) * c[1] + (t3 - t2) * e, 0);
}
// its middle at a height: the neck bends forward and to one side
const middle = y => { const k = Math.max(0, y - 0.62) / 1.28; return [0.165 * k * k - 0.055 * Math.sin(k * 3.1), -0.185 * k * k]; };
// a spot on it: a = how far round (0 in front, + to its right as you see it), y = how high, r = how much of its width
function spot(a, y, r = 1) { const w = wide(y) * r * (1 + 0.030 * Math.sin(a * 2 + 1.1 + y * 3) + 0.022 * Math.sin(a * 3 - y * 5)), [x, z] = middle(y); return [x + Math.sin(a) * w, y, z - Math.cos(a) * w]; }
const outward = (a, y) => { const d = (wide(y + 0.01) - wide(y - 0.01)) / 0.02, n = V.norm([Math.sin(a), -d, -Math.cos(a)]); return n; };

// its face, flat: x along its belly from the middle, y up. Below 0 = inside. The two eyes aren't the same.
const EYES = [{ x: -0.172, y: 0.905, w: 0.130, h: 0.092, turn: -0.50 }, { x: 0.166, y: 0.885, w: 0.108, h: 0.072, turn: 0.42 }];
function eyes(x, y) {
	let best = 1; for (const e of EYES) {
		const c = Math.cos(e.turn), s = Math.sin(e.turn), u = ((x - e.x) * c + (y - e.y) * s), v = (-(x - e.x) * s + (y - e.y) * c);
		const round = (Math.hypot(u / e.w, (v - 0.004) / e.h) - 1) * Math.min(e.w, e.h), lid = v - 0.018 + 0.10 * u * Math.sign(e.x);   // (the brow cuts it off straight)
		best = Math.min(best, Math.max(round, lid));
	} return best;
}
const LIP = { w: 0.300, mid: 0.570, up: 0.118, down: 0.215, grin: 0.110 };   // its mouth: half as wide, how high its middle, how far it goes up and down from there, how far its corners are drawn up
function mouth(x, y) { const k = x / LIP.w, m = LIP.mid + LIP.grin * k * k, h = Math.sqrt(Math.max(0, 1 - Math.pow(Math.abs(k), 2.6))), up = m + LIP.up * h * (1 - 0.25 * k), dn = m - LIP.down * h; return Math.max(y - up, dn - y, Math.abs(x) - LIP.w); }

// a sheet of points, rows by columns, with soft normals that look the way `out` says
function sheet(rows, id, out, o = {}) {
	const n = rows[0].length, m = { P: [], N: [], UV: [], C: [], idx: [] }, at = (i, j) => rows[clamp(i, 0, rows.length - 1)][o.turned ? (j + n - 1) % (n - 1) : clamp(j, 0, n - 1)];
	rows.forEach((row, i) => row.forEach((p, j) => {
		let g = V.cross(V.sub(at(i, j + 1), at(i, j - 1)), V.sub(at(i + 1, j), at(i - 1, j))); const w = out(p, i, j); g = V.len(g) < 1e-9 ? w : V.norm(g); if (V.dot(g, w) < 0) g = V.mul(g, -1);
		m.P.push(p); m.N.push(g); m.UV.push([0, 0]); m.C.push([0, o.light ? o.light(p, i, j) : 1, o.hole ? o.hole(p, i, j) : 0, id / 10]);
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
const FRONT = [-1.30, -1.00, -0.80, -0.63, -0.47, -0.32, -0.16, 0, 0.16, 0.32, 0.47, 0.63, 0.80, 1.00, 1.32];
const ROUND = [-Math.PI, -2.65, -2.18, -1.72, ...FRONT, 1.76, 2.22, 2.68, Math.PI];
const HIGH = [0, 0.050, 0.180, 0.310, 0.365, 0.430, 0.520, 0.605, 0.680, 0.750, 0.810, 0.870, 0.930, 0.995, 1.090, 1.190, 1.290];
const across = (a, y) => a * wide(y);   // (a spot round its front, as a place on the flat face)

// A big crooked tooth: from `at` along `way`, `long`, half as wide as `w`. Few and big, with black between the two rows: that's what you see of the grin from 15 metres.
const tooth = (at, way, long, w, bend) => tag(tube([at, V.add(at, V.add(V.mul(way, long * 0.5), [bend * 0.4, 0, -0.004])), V.add(at, V.add(V.mul(way, long), [bend, 0, 0.012]))], [w, w * 0.62, 0.004], 4, BONE, { ao: 1, up: [0, 0, 1], flat: 0.55 }), TOOTH);
const UPPER = [[-0.213, 0.105, 0.056, 0.010], [-0.108, 0.142, 0.060, -0.010], [0.004, 0.122, 0.058, 0.010], [0.112, 0.150, 0.060, -0.012], [0.213, 0.098, 0.052, -0.012]];
const LOWER = [[-0.160, 0.078, 0.052, 0.006], [-0.052, 0.098, 0.056, -0.008], [0.060, 0.088, 0.055, 0.008], [0.164, 0.074, 0.050, -0.006]];
const FLAP = 0.115;   // how high its lower jaw is in the middle
const lipAt = (x, side) => { const k = x / LIP.w, h = Math.sqrt(Math.max(0, 1 - Math.pow(Math.abs(k), 2.6))); return LIP.mid + LIP.grin * k * k + (side > 0 ? LIP.up * h * (1 - 0.25 * k) : -LIP.down * h); };

function belly() {
	const parts = [], cut = (a, y) => { const x = across(a, y), m = -mouth(x, y), e = -eyes(x, y); return [m, e]; };
	const rows = HIGH.map(y => ROUND.map(a => { const p = spot(a, y); if (Math.abs(a) > 1.4) return p; const [m, e] = cut(a, y), deep = Math.max(0.17 * clamp(m / 0.045, 0, 1), 0.085 * clamp(e / 0.030, 0, 1)); return V.add(p, V.mul(outward(a, y), -deep)); }));
	const hollow = p => { const a = Math.atan2(p[0] - middle(p[1])[0], -(p[2] - middle(p[1])[1])); if (Math.abs(a) > 1.4) return 0; const [m, e] = cut(a, p[1]); return Math.max(m, e) > 0.012 ? 1 : 0; };
	parts.push(sheet(rows, HIDE, (p, i, j) => outward(ROUND[j], HIGH[i]), { turned: true, light: (p, i) => i === 0 ? 0.5 : 1, hole: hollow }));
	const foot = ROUND.map(a => spot(a, 0)); parts.push(sheet([foot, foot.map(() => [0, 0.025, 0])], HIDE, () => [0, -1, 0], { light: () => 0.25 }));
	for (const [x, long, w, bend] of UPPER) { const y = lipAt(x, 1) + 0.018, a = x / wide(y); parts.push(tooth(V.add(spot(a, y), V.mul(outward(a, y), -0.020)), V.norm([-x * 0.12, -1, -0.10]), long, w, bend)); }
	return join(parts);
}
// Its lower lip and the teeth in it, seen from where it hangs.
function jaw() {
	const parts = [], n = 9, cols = Array.from({ length: n }, (_, j) => mix(-0.280, 0.280, j / (n - 1))), full = x => Math.sqrt(Math.max(0, 1 - Math.pow(Math.abs(x / LIP.w), 2.6))), out = (x, y) => outward(x / wide(y), y);
	const rows = [0, 0.4, 0.8, 1].map(t => cols.map(x => { const low = lipAt(x, -1), y = mix(low - 0.012, low + FLAP * full(x), t); return V.add(spot(x / wide(y), y), V.mul(out(x, y), (0.004 + 0.020 * Math.sin(t * Math.PI)) * full(x))); }));
	const back = (row, d) => row.map((p, j) => V.add(p, V.mul(out(cols[j], p[1]), -d)));
	parts.push(sheet([back(rows[0], 0.03), ...rows, back(rows[3], 0.035)], HIDE, (p, i, j) => i === 5 ? [0, 1, 0] : i === 0 ? [0, -1, 0] : out(cols[j], p[1]), { light: (p, i) => i === 0 || i === 5 ? 0.5 : 1 }));
	parts.push(sheet([back(rows[3], 0.035), back(rows[1], 0.045), back(rows[0], 0.03)], MAW, (p, i, j) => V.mul(out(cols[j], p[1]), -1), { light: () => 0.2, hole: () => 1 }));
	for (const [x, long, w, bend] of LOWER) { const y = lipAt(x, -1) + FLAP * full(x) - 0.020, a = x / wide(y); parts.push(tooth(V.add(spot(a, y), V.mul(outward(a, y), -0.012)), V.norm([-x * 0.10, 1, -0.06]), long, w, bend)); }
	const m = join(parts); m.P = m.P.map(p => V.sub(p, JAW)); return m;
}
function head() {
	const around = Array.from({ length: 19 }, (_, j) => -Math.PI + j / 18 * Math.PI * 2), [mx, mz] = middle(NECK), parts = [];
	const chip = (a, y) => 0.085 * Math.pow(Math.max(0, Math.cos(a - 0.80)), 4) * Math.max(0, 1 - Math.pow((y - 1.735) / 0.100, 2));   // (a piece is out of it)
	const up = [1.262, 1.38, 1.47, 1.56, 1.64, 1.70, 1.76, 1.82, 1.87, 1.897];
	parts.push(sheet(up.map(y => around.map(a => V.add(spot(a, y), V.mul(outward(a, y), -chip(a, y))))), HIDE, (p, i, j) => outward(around[j], Math.min(up[i], 1.88)), { turned: true }));
	const ring = [[1.258, 0.002], [1.275, 0.040], [1.350, 0.042], [1.372, 0.004]];
	parts.push(sheet(ring.map(([y, off]) => around.map(a => V.add(spot(a, y + 0.012 * Math.sin(a + 0.6)), V.mul([Math.sin(a), 0, -Math.cos(a)], off)))), RING, (p, i, j) => V.norm([Math.sin(around[j]), (i - 1.5) * 0.6, -Math.cos(around[j])]), { turned: true }));
	const m = join(parts); m.P = m.P.map(p => V.sub(p, [mx, NECK, mz])); return m;
}
exports.HEAD = [middle(NECK)[0], NECK, middle(NECK)[1]];
exports.build = () => ({ belly: belly(), jaw: jaw(), head: head() });

// ---------------------------------------------------------------- its drawing
const BIG = 0.5;
const each = (q, fn) => { for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const a = q.I[q.own[i]]; fn(i, Math.round(q.C[a * 4 + 3] * 10), [q.X[i * 3] / BIG, q.X[i * 3 + 1] / BIG, q.X[i * 3 + 2] / BIG]); } };
// Its cracks, as [how far round, how high] on it: thick where they begin, to nothing.
const CRACKS = [
	{ w: 0.0150, at: [[0.62, 0.98], [0.78, 1.045], [0.72, 1.10], [0.95, 1.155], [0.90, 1.24]] },   // (up from the right eye)
	{ w: 0.0190, at: [[-1.30, 0.02], [-1.44, 0.13], [-1.24, 0.22], [-1.42, 0.34], [-1.30, 0.47]] },
	{ w: 0.0100, at: [[-1.24, 0.22], [-1.05, 0.27], [-0.98, 0.33]] },
	{ w: 0.0210, at: [[2.75, 1.22], [2.52, 1.06], [2.80, 0.93], [2.55, 0.74], [2.74, 0.60], [2.60, 0.47]] },   // (down its back)
	{ w: 0.0120, at: [[2.80, 0.93], [3.05, 0.86], [3.02, 0.78]] },
	{ w: 0.0150, at: [[0.80, 1.66], [0.62, 1.58], [0.84, 1.52], [0.70, 1.44]] },   // (down from where the knob is chipped)
];
const crack = (p, away = [0, 0, 0]) => { let best = -1; const y = p[1] + away[1], [mx, mz] = middle(y), a = Math.atan2(p[0] + away[0] - mx, -(p[2] + away[2] - mz)), w = Math.max(wide(y), 0.05);
	for (const c of CRACKS) { let run = 0; const L = c.at.length - 1; for (let i = 0; i < L; i++) { const [a0, y0] = c.at[i], [a1, y1] = c.at[i + 1], ux = (a1 - a0) * w, uy = y1 - y0, px = (a - a0) * w, py = y - y0, t = clamp((px * ux + py * uy) / (ux * ux + uy * uy), 0, 1), d = Math.hypot(px - ux * t, py - uy * t); best = Math.max(best, c.w * (1 - (i + t) / L * 0.88) - d); } }
	return best; };
const inked = (q, S, T) => {
	const put = (i, v) => { if (v * BIG > q.ink[i]) q.ink[i] = v * BIG; };
	each(q, (i, id, p) => {
		if (id !== HIDE || q.name === 'jaw') return; const rough = T.noise(p[0] * 30, p[1] * 30, p[2] * 30) - 0.5, whole = q.name === 'head' ? exports.HEAD : [0, 0, 0], y = p[1] + whole[1];
		put(i, crack(p, whole) + rough * 0.007);
		if (q.name === 'head') return;
		const [mx, mz] = middle(y), a = Math.atan2(p[0] - mx, -(p[2] - mz)); if (Math.abs(a) > 1.45) return; const x = across(a, y);
		put(i, -eyes(x, y) + 0.012 + rough * 0.008); put(i, -mouth(x, y) + 0.012 + rough * 0.006);
		for (const e of EYES) {   // (the brow: one thick stroke over each eye, down to the nose)
			const s = Math.sign(e.x), t = clamp((x * s - 0.030) / 0.270, 0, 1), up = e.y - 0.024 + 0.165 * t + 0.030 * t * t; if (x * s > 0.02 && x * s < 0.31) put(i, 0.022 * Math.pow(1 - t, 0.55) * clamp((x * s - 0.02) / 0.03, 0, 1) + rough * 0.006 - Math.abs(y - up));
		}
	});
};
// Its flat tones: 0.1 = in the shade (its left as you see it, and under its belly), 0.5 = its own, 0.9 = where light falls on it.
const bone = (p, n, s, T) => {
	const big = T.noise(p[0] * 6, p[1] * 6, p[2] * 6) - 0.5, small = T.noise(p[0] * 24, p[1] * 24, p[2] * 24) - 0.5, side = n[0] * -0.80 + n[1] * 0.30 - n[2] * 0.35 + 0.16 * big + 0.05 * small;
	return side < -0.42 ? 0.1 : side > 0.74 ? 0.92 : 0.5;
};
const HARD = { shut: 0.5, folds: 0.7, forms: 0.5, under: 0.05 };
const plain = { [HIDE]: { ...HARD, tone: bone }, [RING]: { shut: 0.3, folds: 0.2, forms: 0.2, tone: (p, n) => n[0] * -0.7 + n[1] * 0.5 - n[2] * 0.3 > 0.62 ? 0.9 : 0.5 }, [TOOTH]: { shut: 0.2, folds: 0, forms: 0, tone: (p, n) => n[0] > 0.45 ? 0.1 : 0.6 }, [MAW]: { shut: 1.0 } };
exports.comic = {
	big: BIG, texel: 0.0026, ink: { shut: 0.6, black: 0.50 },
	pieces: { belly: { nicks: 0, long: 0.022, hand: inked, mats: plain }, head: { nicks: 0, long: 0.022, hand: inked, mats: plain }, jaw: { nicks: 0, long: 0.012, mats: plain } },
	//        its dark places, its own colour, where it catches light
	paints: [['a38a60', 'e2d5ae', 'fbf3d6'], ['0b0a0d', '19171c', '4a4650'], ['b9a26c', 'f3e8c4', 'fff9e6'], ['0b0908', '13100e', '201b17']],
};
