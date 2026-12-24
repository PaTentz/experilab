// Milk Teeth: human molars as big as a dog, running on their roots. Three kinds of one, each a crown in two halves (they split down the middle: that's its mouth, and how it
// breaks), roots for legs, a nerve for a tongue. Its pieces; metres; it looks along -Z, up is Y. A half hangs on the middle of the neck, a root on its hip.
//   bash tools/comic/make.sh milk_teeth
const { V, BONE, tube, tag, join, clamp, mix } = require('../comic/kit.js');
const ENAMEL = 0, ROOT = 1, GUM = 2, DENTIN = 3, NERVE = 4, TOOTH = 5, GOLD = 6;
const WALL = 0.43;   // how high its sides go, from the neck to where the top begins

// w, d: half as wide and as deep. bumps: [x, z, how high, how wide]. crack: how far the split runs to the side at a height. holes: rotten spots [x, y or z on top, radius, which side of it].
// stain: how much coffee. rag: how far its gum hangs down.
const KINDS = {
	upper: { w: 0.335, d: 0.315, waist: 0.68, bumps: [[-0.175, -0.165, 0.165, 0.092], [0.180, -0.160, 0.135, 0.088], [-0.165, 0.165, 0.130, 0.090], [0.175, 0.165, 0.160, 0.090]], seed: 3, crack: 0.030, stain: 0.0, rag: 0.15,
		holes: [[-0.150, 0.275, 0.060, 'front'], [0.160, 0.225, 0.036, 'front'], [0.10, 0.31, 0.040, 'back']] },
	lower: { w: 0.375, d: 0.300, waist: 0.72, bumps: [[-0.205, -0.150, 0.130, 0.088], [0.195, -0.155, 0.155, 0.092], [-0.20, 0.150, 0.150, 0.090], [0.205, 0.150, 0.125, 0.088]], seed: 11, crack: 0.034, stain: 0.05, rag: 0.12,
		holes: [[0.170, 0.275, 0.064, 'front'], [-0.175, 0.200, 0.030, 'front'], [-0.205, 0.270, 0.026, 'front']] },
	rotten: { w: 0.345, d: 0.325, waist: 0.64, bumps: [[-0.185, -0.170, -0.050, 0.110], [0.185, -0.165, 0.150, 0.095], [-0.175, 0.170, 0.150, 0.090], [0.180, 0.170, 0.115, 0.090]], seed: 23, crack: 0.042, stain: 0.13, rag: 0.19, gold: true,
		holes: [[-0.175, 0.325, 0.098, 'front'], [0.140, 0.180, 0.044, 'front'], [0.205, 0.255, 0.024, 'front'], [-0.12, 0.17, 0.052, 'back']] },
};
const h1 = (i, s) => { const x = Math.sin(i * 127.1 + s * 311.7) * 43758.5453; return x - Math.floor(x); };
const wave = (x, s) => { const i = Math.floor(x), f = x - i, t = f * f * (3 - 2 * f); return mix(h1(i, s), h1(i + 1, s), t) * 2 - 1; };
// where the split is at this height (front and back have their own; over the top it goes from one to the other)
const split = (k, y, z) => k.crack * (wave(y * 9.5 + (z < 0 ? 0 : 40), k.seed) * clamp(y / 0.10, 0, 1) + 0.35 * wave(z * 9 + 90, k.seed) * clamp((y - 0.38) / 0.08, 0, 1));
const round = (v, n) => Math.sign(v) * Math.pow(Math.abs(v), 2 / n);

const BANDS = [0, 0.10, 0.30, 0.55, 0.80, 1], RINGS = [0.88, 0.70, 0.48, 0.24, 0], AROUND = 12;
// a spot on the outside of the half on side s: a = how far round it (0 in front, 1 behind), t = up its side 0..1, r = in over its top 1..0
function spot(k, s, a, t, r, out = 0) {
	const f = a * Math.PI, sx = round(Math.sin(f), 3.0), sz = -round(Math.cos(f), 3.0), belly = mix(k.waist, 1, Math.pow(Math.sin(Math.min(t / 0.62, 1) * Math.PI / 2), 1.1)) - 0.10 * Math.pow(clamp((t - 0.62) / 0.38, 0, 1), 2);
	let x = sx * k.w * belly * s, z = sz * k.d * belly, y = t * WALL; const lump = 1 + 0.045 * wave(x * 6 + z * 5 + y * 4, k.seed + 5);
	x *= lump; z *= lump;
	if (r < 1) {
		const wx = x, wz = z; x = wx * r; z = wz * r;
		y += 0.055 * (1 - Math.pow(r, 3)) - 0.050 * Math.pow(1 - r, 1.5);
		for (const [bx, bz, h, w] of k.bumps) y += h * Math.exp(-(Math.pow(x - bx, 2) + Math.pow(z - bz, 2)) / (w * w));
	} else if (t > 0.6) for (const [bx, bz, h, w] of k.bumps) y += h * Math.exp(-(Math.pow(x - bx, 2) + Math.pow(z - bz, 2)) / (w * w)) * Math.pow((t - 0.6) / 0.4, 2);
	const near = Math.pow(Math.abs(Math.cos(f)), 6) * r + (1 - r);
	const p = [x + split(k, y, z) * near, y, z];
	return out ? V.add(p, V.mul(V.norm([x, (r < 1 ? 0.35 : 0) + (t > 0.9 ? 0.2 : 0), z]), out)) : p;
}
// a sheet of points, rows by columns, with soft normals that look the way `out(p)` says; `turned`: the first and the last column are the same line
function sheet(rows, id, out, o = {}) {
	const n = rows[0].length, m = { P: [], N: [], UV: [], C: [], idx: [] }, at = (i, j) => rows[clamp(i, 0, rows.length - 1)][o.turned ? (j + n - 1) % (n - 1) : clamp(j, 0, n - 1)];
	rows.forEach((row, i) => row.forEach((p, j) => {
		let g = V.cross(V.sub(at(i, j + 1), at(i, j - 1)), V.sub(at(i + 1, j), at(i - 1, j))); const w = out(p, i, j);
		g = V.len(g) < 1e-9 ? w : V.norm(g); if (V.dot(g, w) < 0) g = V.mul(g, -1);
		m.P.push(p); m.N.push(o.flat ? w : g); m.UV.push([0, 0]); m.C.push([0, o.light ? o.light(p, i, j) : 1, 0, id / 10]);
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

function half(k, s) {
	const cols = Array.from({ length: AROUND + 1 }, (_, j) => j / AROUND), parts = [];
	const rows = [...BANDS.map(t => cols.map(a => spot(k, s, a, t, 1))), ...RINGS.map(r => cols.map(a => spot(k, s, a, 1, r)))];
	parts.push(sheet(rows, ENAMEL, (p, i) => V.norm(i > BANDS.length - 1 ? [p[0] * 0.4, 1, p[2] * 0.4] : [p[0] + s * 0.02, 0.05, p[2]]), { light: (p, i) => i === 0 ? 0.55 : i > BANDS.length + 1 ? 0.80 : 1 }));
	// its broken face: a pale rim, then a hollow with plum flesh in it
	const edge = [...BANDS.map(t => spot(k, s, 0, t, 1)), ...RINGS.map(r => spot(k, s, 0, 1, r)), ...RINGS.slice(0, -1).reverse().map(r => spot(k, s, 1, 1, r)), ...BANDS.slice().reverse().map(t => spot(k, s, 1, t, 1))];
	const mid = [0, 0.235, 0], face = (inset, deep) => { const loop = edge.map(p => { const d = V.sub(p, mid), l = Math.hypot(d[1], d[2]), q = Math.max(l - inset, 0.02) / l; return [p[0] * q + s * deep, mid[1] + d[1] * q, mid[2] + d[2] * q]; }); loop.push(loop[0]); return loop; };
	const inward = () => [-s, 0, 0];
	parts.push(sheet([face(0, 0), face(0.055, 0.004)], DENTIN, inward, { turned: true, flat: true }));
	parts.push(sheet([face(0.055, 0.004), face(0.085, 0.065), face(0.150, 0.150), face(0.34, 0.185)], NERVE, inward, { turned: true, light: (p, i) => [0.75, 0.50, 0.22, 0.10][i] }));
	const low = cols.map(a => spot(k, s, a, 0, 1)); parts.push(sheet([low, low.map(p => [split(k, 0, p[2]), 0.02, p[2] * 0.3])], GUM, () => [0, -1, 0], { light: () => 0.3 }));
	// little teeth along both edges, the two sides between each other's
	const lip = face(0.062, 0.006), n = lip.length - 1, count = 6;
	for (let i = 0; i < count; i++) {
		const u = 2.6 + (i + (s > 0 ? 0.25 : 0.75)) / count * (n - 6.0), j = Math.floor(u), c = V.lerp(lip[j], lip[j + 1], u - j), long = 0.080 + 0.035 * h1(i, k.seed + s), way = V.norm([-s, (mid[1] - c[1]) * 0.9, (mid[2] - c[2]) * 0.9]);
		parts.push(tag(tube([V.add(c, [s * 0.02, 0, 0]), V.add(c, V.mul(way, long * 0.55)), V.add(c, V.mul(way, long))], [0.030, 0.021, 0.003], 5, BONE, { ao: 1, up: [0, 0.3, 1] }), TOOTH));
	}
	// the gum it was torn out of, still round its neck
	const rag = (a, i) => { const p = spot(k, s, a, 0, 1), o = V.norm([p[0] + s * 0.001, 0, p[2]]), j = Math.round(a * AROUND), long = k.rag * (j % 2 ? 0.35 + 0.95 * h1(j, k.seed + s * 3) : 0.12 + 0.25 * h1(j, k.seed)), up = 0.060 + 0.030 * h1(j, k.seed + 9);
		return [V.add(spot(k, s, a, up / WALL, 1), V.mul(o, 0.006)), V.add(spot(k, s, a, 0.05, 1), V.mul(o, 0.030)), V.add(p, V.add(V.mul(o, 0.026), [0, -0.030, 0])), V.add(p, V.add(V.mul(o, -0.010 + 0.05 * h1(j, 4)), [0, -0.035 - long, 0]))][i]; };
	parts.push(sheet([0, 1, 2, 3].map(i => cols.map(a => rag(a, i))), GUM, p => V.norm([p[0] + s * 0.01, 0.1, p[2]]), { light: (p, i) => [0.9, 1, 0.85, 0.6][i] }));
	if (k.gold && s > 0) {   // a lump of gold where a bump had a hole
		const c = [1.2, 2.0, 3.0, 4.0, 4.8].map(j => j / AROUND), up = [[0.66, 1], [0.80, 1], [1, 1], [1, 0.88], [1, 0.70], [1, 0.50], [1, 0.36]];
		parts.push(sheet(up.map(([t, r], i) => c.map((a, j) => spot(k, s, a, t, r, i === 0 || j === 0 || i === up.length - 1 || j === c.length - 1 ? -0.012 : 0.024))), GOLD, (p, i) => V.norm([p[0], i > 2 ? 0.5 : 0.1, p[2]])));
	}
	return join(parts);
}
// A root: thick at the hip, bent at its end like a foot.
const root = (pts, rad) => tag(tube(pts, rad, 6, BONE, { up: [1, 0, 0], ao: 1 }), ROOT);
const nerve = () => {
	const pts = [[0, 0, 0], [0.012, 0.10, 0.01], [-0.012, 0.21, -0.006], [0.014, 0.32, -0.02], [0.0, 0.42, -0.05], [-0.02, 0.50, -0.09]];
	return join([tag(tube(pts, [0.075, 0.056, 0.046, 0.040, 0.044, 0.004], 6, BONE, { up: [0, 0, 1], ao: 1 }), NERVE),
		tag(tube([[0.0, 0.41, -0.04], [0.055, 0.47, -0.05], [0.085, 0.56, -0.08]], [0.022, 0.017, 0.004], 5, BONE, { up: [0, 0, 1], ao: 1 }), NERVE), tag(tube([[0, 0.30, -0.01], [-0.055, 0.38, 0.0], [-0.095, 0.47, -0.03]], [0.020, 0.015, 0.004], 5, BONE, { up: [0, 0, 1], ao: 1 }), NERVE)]);
};
exports.build = () => {
	const o = {}; for (const [name, k] of Object.entries(KINDS)) { o[name + '_r'] = half(k, 1); o[name + '_l'] = half(k, -1); }
	o.root = root([[0, 0.035, 0], [0, -0.01, 0.004], [0, -0.09, 0.020], [0, -0.21, 0.032], [0, -0.32, 0.012], [0, -0.395, -0.030], [0, -0.425, -0.085]], [0.030, 0.098, 0.104, 0.084, 0.066, 0.056, 0.005]);
	o.root_bad = root([[0, 0.035, 0], [0, -0.01, 0.006], [0.01, -0.08, 0.03], [0.035, -0.18, 0.02], [0.012, -0.27, -0.02], [-0.02, -0.325, -0.05], [-0.03, -0.350, -0.10]], [0.030, 0.100, 0.092, 0.088, 0.058, 0.060, 0.005]);
	o.nerve = nerve(); return o;
};

// ---------------------------------------------------------------- its drawing
// what this spot is made of, and where it is in metres
const each = (q, big, fn) => { for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const a = q.I[q.own[i]]; fn(i, Math.round(q.C[a * 4 + 3] * 10), [q.X[i * 3] / big, q.X[i * 3 + 1] / big, q.X[i * 3 + 2] / big], [q.N[a * 3], q.N[a * 3 + 1], q.N[a * 3 + 2]]); } };
const BIG = 0.5;
// how far into a rotten spot this is, metres (below 0: that far outside it)
function rot(k, p, n, T) {
	let best = -1; for (const [x, y, r, where] of k.holes) {
		if (where === 'front' ? n[2] > -0.25 || p[2] > 0 : n[2] < 0.25 || p[2] < 0) continue;
		const dx = p[0] - x, dy = p[1] - y, a = Math.atan2(dy, dx); const run = r > 0.05 ? 0.34 * Math.pow(Math.max(0, Math.cos(a * 2 + x * 40 + y * 9)), 22) : 0;
		best = Math.max(best, r * (0.98 + 0.52 * (T.noise(Math.cos(a) * 1.9 + x * 30, Math.sin(a) * 1.9 + y * 30, 5) - 0.5) + 0.22 * (T.noise(dx * 60, dy * 60, x * 9) - 0.5) + run) - Math.hypot(dx, dy * 0.92));
	}
	return best;
}
const drawn = k => (q, S, T) => {
	const put = (i, v) => { if (v * BIG > q.ink[i]) q.ink[i] = v * BIG; };
	each(q, BIG, (i, id, p, n) => {
		const rough = (T.noise(p[0] * 26, p[1] * 26, p[2] * 26) - 0.5);
		if (id === ENAMEL) {
			const off = Math.abs(p[0] - split(k, p[1], p[2])), top = p[1] > WALL - 0.02;
			put(i, 0.0085 + 0.0055 * T.noise(p[1] * 13, p[2] * 13, 2) + rough * 0.004 - off);   // (the crack)
			if (top) put(i, 0.012 * T.clamp(1.15 - Math.abs(p[0]) / (k.w * 0.98), 0, 1) + rough * 0.007 - Math.abs(p[2] + 0.02 * wave(p[0] * 14, k.seed + 2)));   // (between its bumps)
			else if (Math.abs(p[2]) < 0.1) put(i, 0.011 * T.clamp((p[1] - 0.16) / 0.28, 0, 1) - 0.002 + rough * 0.004 - Math.abs(p[2] + 0.02 * wave(p[1] * 12, k.seed + 6)));
			const r = rot(k, p, n, T); put(i, r); if (r > -0.022 - 0.05 * (T.noise(p[0] * 14, p[1] * 14, 7) - 0.3)) q.paint[i] -= 0.6;
		}
	});
};
// flat tones: 0 = its dark paint (coffee), 0.5 = its own, 1 = where it is worn pale
const tone = k => (p, n, s, T) => {
	const [x, y, z] = p, big = T.noise(x * 7 + k.seed, y * 7, z * 7) - 0.5, small = T.noise(x * 23, y * 23 + k.seed, z * 23) - 0.5;
	const a = Math.atan2(x, -z) * 3.4 + k.seed, c = Math.floor(a), long = 0.03 + (0.20 + k.stain) * Math.pow(T.h3(c, k.seed, 1), 1.6), side = Math.abs(a - c - 0.5 + 0.5 * big);
	const neck = 0.055 + k.stain * 0.35 + 0.07 * big + 0.02 * small + (side < 0.34 ? long * (1 - Math.pow(side / 0.34, 2)) : 0);
	if (y < neck) return 0.1;
	if (y > WALL - 0.01 && Math.min(Math.abs(x) * 0.9, Math.abs(z)) + small * 0.06 + big * 0.13 < 0.022 + k.stain * 0.30) return 0.1;   // (coffee in its grooves)
	const lit = n[0] * -0.36 + n[1] * 0.62 + n[2] * -0.62 + 0.25 * big;
	return lit > (y > WALL ? 0.72 : 0.56) - Math.max(0, y - 0.50) * 2 ? 0.9 : 0.5;
};
const plain = f => (p, n, s, T) => f(p, n, s, T);
const crown = name => { const k = KINDS[name]; return { nicks: name === 'rotten' ? 9 : 5, apart: 0.012, long: 0.026, hand: drawn(k), mats: {
	[ENAMEL]: { shut: 0.55, folds: 0.5, forms: 0.35, under: 0.0, tone: tone(k) },
	[GUM]: { shut: 0.6, folds: 1.0, forms: 0.8, tone: (p, n, s, T) => T.noise(p[0] * 9, p[1] * 5, p[2] * 9) > 0.56 && n[1] > -0.3 ? 0.9 : p[1] < -0.07 ? 0.1 : 0.5 },
	[DENTIN]: { plain: false, shut: 0.3, folds: 0, forms: 0, tone: (p, n, s, T) => T.noise(p[1] * 16, p[2] * 16, 3) > 0.62 ? 0.1 : 0.5 },
	[NERVE]: { shut: 1.0, folds: 0.6, forms: 0.4 }, [TOOTH]: { shut: 0.3, folds: 0, forms: 0, tone: (p, n) => n[1] > 0.2 ? 0.9 : 0.5 }, [GOLD]: { shut: 0.3, folds: 0.6, forms: 0.4, tone: (p, n, s, T) => { const l = n[0] * -0.5 + n[1] * 0.7 - n[2] * 0.4 + 0.3 * (T.noise(p[0] * 20, p[1] * 20, p[2] * 20) - 0.5); return l > 0.55 ? 0.95 : l < 0.02 ? 0.1 : 0.5; } } } }; };
const leg = { nicks: 5, long: 0.03, shut: 0.5, folds: 0.6, forms: 0.4, under: 0.1, mats: { [ROOT]: { tone: (p, n, s, T) => { const v = T.noise(p[0] * 12, p[1] * 4.5, p[2] * 12); return p[1] < -0.34 + 0.1 * (v - 0.5) || p[1] > -0.02 ? 0.1 : v > 0.60 && n[2] < 0.3 ? 0.9 : v < 0.30 ? 0.1 : 0.5; } } } };
exports.comic = {
	big: BIG, texel: 0.0024, ink: { shut: 0.6, black: 0.50 },
	pieces: { ...Object.fromEntries(Object.keys(KINDS).flatMap(k => ['_l', '_r'].map(s => [k + s, crown(k)]))), root: leg, root_bad: leg,
		nerve: { nicks: 3, shut: 0.4, folds: 0.8, forms: 0.4, mats: { [NERVE]: { tone: (p, n, s, T) => n[0] * -0.5 + n[1] * 0.5 - n[2] * 0.4 + (T.noise(p[0] * 14, p[1] * 8, p[2] * 14) - 0.5) * 0.9 > 0.42 ? 0.9 : p[1] < 0.08 ? 0.1 : 0.5 } } } },
	//        its dark places, its own colour, where it catches light
	paints: [['6b431d', 'e2ca88', 'fbebb8'], ['55351a', 'a98449', 'd0b176'], ['1f0a18', '45203a', '6d3a5c'], ['8f6a34', 'c9a35c', 'e0c284'], ['240d26', '5a2a56', '95608c'], ['a08c5c', 'efe2b8', 'fff8e2'], ['6e430c', 'd49a22', 'ffe486']],
};
