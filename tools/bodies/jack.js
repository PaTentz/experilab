// Jack: a jack-in-the-box without the box. Half a man in a poison green jacket, torn off at the waist, on his own backbone, wound up like a spring. His pieces; metres; he looks along -Z, up is Y.
// Standing at ease the foot of his spring is at 0, his waist at SPRING, the joint of his neck at NECK. A piece hangs on the joint it turns round.
//   bash tools/comic/make.sh jack
const { V, MEAT, BONE, DARK, muscle, ball, hole, tube, spike, bez, both, join, field, tag, skin, bar, eye, mirrored, clamp, mix } = require('../comic/kit.js');
const GREEN = 0, LINEN = 1, FACE = 2, SPINE = 3, GUT = 4, TOOTH = 5, EYE = 6, BLACK = 7;
const SPRING = 0.95, NECK = 1.58, L = { arm: 0.46, forearm: 0.44 }, JAW = [0, 0.235, -0.03], SHOULDER = [0.285, 1.475, 0.01];
const h1 = (i, s) => { const x = Math.sin(i * 127.1 + s * 311.7) * 43758.5453; return x - Math.floor(x); };

// A sheet of points, rows by columns, that goes all the way round; its normals look the way out(p) says.
function sheet(rows, id, out, light) {
	const n = rows[0].length, m = { P: [], N: [], UV: [], C: [], idx: [] }, at = (i, j) => rows[clamp(i, 0, rows.length - 1)][(j + n - 1) % (n - 1)];
	rows.forEach((row, i) => row.forEach((p, j) => {
		let g = V.cross(V.sub(at(i, j + 1), at(i, j - 1)), V.sub(at(i + 1, j), at(i - 1, j))); const w = out(p, i, j);
		g = V.len(g) < 1e-9 ? w : V.norm(g); if (V.dot(g, w) < 0) g = V.mul(g, -1);
		m.P.push(p); m.N.push(g); m.UV.push([0, 0]); m.C.push([0, light ? light(p, i, j) : 1, 0, id / 10]);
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
// The same skin with only `to` triangles left: the ones that matter least for its shape go first, and never one between a black spot and a painted one.
function fewer(m, to) {
	const n = m.P.length, Q = Array.from({ length: n }, () => new Float64Array(10)), tris = [], of = Array.from({ length: n }, () => new Set()), age = new Int32Array(n), gone = new Uint8Array(n);
	const face = (a, b, c) => V.cross(V.sub(b, a), V.sub(c, a));
	for (let i = 0; i < m.idx.length; i += 3) {
		const k = [m.idx[i], m.idx[i + 1], m.idx[i + 2]], g = face(...k.map(j => m.P[j])), w = V.len(g); if (w < 1e-12) continue;
		const [a, b, c] = V.norm(g), d = -V.dot([a, b, c], m.P[k[0]]), q = [a * a, a * b, a * c, a * d, b * b, b * c, b * d, c * c, c * d, d * d];
		for (const j of k) { for (let x = 0; x < 10; x++) Q[j][x] += q[x] * w; of[j].add(tris.length); } tris.push(k);
	}
	const cost = (u, v) => { const [x, y, z] = m.P[v], q = Q[u].map((e, i) => e + Q[v][i]); return q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y + 2 * q[5] * y * z + 2 * q[6] * y + q[7] * z * z + 2 * q[8] * z + q[9] + 1e-7 * V.dot(V.sub(m.P[u], m.P[v]), V.sub(m.P[u], m.P[v])) + (Math.abs(m.C[u][2] - m.C[v][2]) > 0.4 ? 1e-7 : 0); };
	const heap = [], up = e => { let i = heap.push(e) - 1; while (i > 0) { const p = (i - 1) >> 1; if (heap[p][0] <= heap[i][0]) break; [heap[p], heap[i]] = [heap[i], heap[p]]; i = p; } };
	const pop = () => { const e = heap[0], l = heap.pop(); if (heap.length) { heap[0] = l; for (let i = 0; ;) { let k = 2 * i + 1; if (k >= heap.length) break; if (k + 1 < heap.length && heap[k + 1][0] < heap[k][0]) k++; if (heap[i][0] <= heap[k][0]) break; [heap[k], heap[i]] = [heap[i], heap[k]]; i = k; } } return e; };
	const next = u => new Set([...of[u]].flatMap(k => tris[k]).filter(j => j !== u)), offer = u => { for (const v of next(u)) { up([cost(u, v), u, v, age[u], age[v]]); up([cost(v, u), v, u, age[v], age[u]]); } };
	for (let u = 0; u < n; u++) offer(u);
	let left = tris.length;
	while (left > to && heap.length) {
		const [, u, v, a, b] = pop(); if (gone[u] || gone[v] || age[u] !== a || age[v] !== b) continue;
		const near = next(v); if ([...next(u)].filter(j => near.has(j)).length !== 2) continue;
		if ([...of[u]].some(k => { const q = tris[k]; if (q.includes(v)) return false; const f = face(...q.map(j => m.P[j])), g = face(...q.map(j => m.P[j === u ? v : j])); return V.dot(V.norm(f), V.norm(g)) < 0.35; })) continue;
		for (const k of of[u]) { const q = tris[k]; if (q.includes(v)) { for (const j of q) if (j !== u) of[j].delete(k); tris[k] = null; left--; } else { tris[k] = q.map(j => j === u ? v : j); of[v].add(k); } }
		for (let x = 0; x < 10; x++) Q[v][x] += Q[u][x]; gone[u] = 1; age[v]++; offer(v);
	}
	const o = { P: [], N: [], UV: [], C: [], idx: [] }, id = new Int32Array(n).fill(-1);
	for (const q of tris) if (q) for (const j of q) { if (id[j] < 0) { id[j] = o.P.length; o.P.push(m.P[j]); o.N.push(m.N[j]); o.UV.push(m.UV[j]); o.C.push(m.C[j]); } o.idx.push(id[j]); }
	return o;
}
const round = (a, rx, rz, y) => [Math.sin(a) * rx, y, -Math.cos(a) * rz];

// ---------------------------------------------------------------- his spring
const TURNS = 3.5, PER_TURN = 8, PRESSED = 0.42;
// where the bone runs: t = 0 in his waist, 1 at its foot; long: how long the whole spring is
function wound(t, long) {
	const a = t * TURNS * Math.PI * 2 + 0.4, r = mix(0.02, mix(0.235, 0.345, t), clamp(t / 0.10, 0, 1)) * (t > 0.95 ? mix(1, 0.62, (t - 0.95) / 0.05) : 1);
	return [Math.sin(a) * r, 0.06 - (long - 0.03) * Math.pow(t, 0.94), -Math.cos(a) * r];
}
// (two of them: at ease, and pressed together, its turns one on the other; the rig takes the one that's nearer to how long it is)
function spring(long) {
	const n = Math.round(TURNS * PER_TURN), pts = [], rad = [], m = [], flat = long < 0.6 ? 0.70 : 1;
	for (let i = 0; i < n; i++) for (const [f, r] of [[0.00, 0.040], [0.20, 0.078], [0.68, 0.074]]) { const t = (i + f) / n; pts.push(wound(t, long)); rad.push(r * mix(0.86, 1.04, t)); }
	const end = wound(1, long); for (const [d, r] of [[0, 0.046], [0.05, 0.056], [0.095, 0.034], [0.125, 0.004]]) { pts.push(V.add(end, [-end[0] * d * 5, -d * 0.52 * flat, -end[2] * d * 5])); rad.push(r); }
	rad[0] = 0.004;
	const bone = tag(tube(pts, rad, 6, BONE, { up: [0, 1, 0], flat, ao: 1 }), SPINE); bone.C = bone.C.map((c, i) => { const row = Math.floor(i / 7); return row % 3 === 0 && row < n * 3 ? [c[0], 0.12, c[2], c[3]] : c; }); m.push(bone);   // (black between two of them)
	for (let i = 3; i < n; i += 2) {   // (the spikes on its back, outwards)
		const t = (i + 0.42) / n, p = wound(t, long), o = V.norm([p[0], 0.10, p[2]]), l = i % 4 === 1 ? 0.105 : 0.075;
		m.push(tag(tube([V.add(p, V.mul(o, 0.036)), V.add(p, V.add(V.mul(o, 0.045 + l), [0, -0.030, 0]))], [0.034, 0.003], 4, BONE, { up: [0, 1, 0], ao: 1 }), SPINE));
	}
	return join(m);
}

// ---------------------------------------------------------------- his jacket, ruff and what hangs out of him
const TRUNK = [
	muscle([0, 1.06, 0.0], [0, 1.27, -0.035], [0, 1.47, 0.0], 0.150, 0.215, 0.165, MEAT, { k: 0.06, tendon: 0 }),
	muscle([0, 1.46, 0.015], null, [0.225, 1.455, 0.015], 0.125, 0.125, 0.105, MEAT, { k: 0.06 }),
	muscle([0.06, 1.42, 0.13], [0.09, 1.36, 0.165], [0.05, 1.16, 0.10], 0.085, 0.105, 0.060, MEAT, { k: 0.05 }),   // (a bit of a hump)
	muscle([0.02, 1.40, -0.17], [0.105, 1.36, -0.185], [0.19, 1.44, -0.10], 0.060, 0.080, 0.055, MEAT, { k: 0.04 }),
];
function on(shapes, d, y, off, mirror = true) { let r = 0.03; while (r < 0.7 && field(shapes, [d[0] * r, y, d[2] * r], mirror) < 0) r += 0.004; r += off; return [d[0] * r, y, d[2] * r]; }
function chest() {
	const m = [fewer(skin(TRUNK, 0.030, { mirror: true, id: GREEN }), 380)];
	// the skirt of it: points like a fool's, some torn long, some torn off
	const points = 9, cols = Array.from({ length: points * 4 + 1 }, (_, j) => j / (points * 4)), long = i => [0.17, 0.27, 0.15, 0.25, 0.36, 0.20, 0.30, 0.13, 0.24][i % points];
	const hem = j => { const k = j % (points * 4), i = Math.floor(k / 4), f = [0, 0.52, 1, 0.52][k % 4]; return 0.035 + long(i) * f; };
	m.push(sheet([0, 1, 2, 3].map(row => cols.map((c, j) => {
		const a = c * Math.PI * 2, d = [Math.sin(a), 0, -Math.cos(a)], w = Math.sin(a * points + 0.4) * 0.018;
		if (row === 0) return on(TRUNK, d, 1.12, -0.004);
		if (row === 1) return on(TRUNK, d, 1.075, 0.030);
		const h = hem(j), y = 1.045 - h * (row === 2 ? 0.45 : 1), out = 0.205 + (row === 2 ? 0.040 : 0.078) * (0.8 + h * 1.6) + w;
		return [d[0] * out, y, d[2] * out];
	})), GREEN, p => V.norm([p[0], 0.1, p[2]]), (p, i) => [0.75, 1, 1, 1][i]));
	// under it he ends: dark meat, and rags of gut round the bone
	m.push(tag(eye([0, 1.055, 0], [0.165, 0.085, 0.160], GUT, { n: 8, m: 4 }), GUT));
	for (const [a, l, r, s] of [[0.5, 0.30, 0.034, 0.05], [1.9, 0.22, 0.028, -0.04], [3.3, 0.40, 0.036, 0.06], [4.4, 0.19, 0.030, -0.05], [5.5, 0.33, 0.030, 0.04]]) {
		const p = i => { const t = i / 5; return [Math.sin(a + s * 6 * t) * (0.095 + 0.05 * t), 1.02 - l * t, -Math.cos(a + s * 6 * t) * (0.095 + 0.05 * t) + Math.sin(t * 7 + a) * 0.018]; };
		m.push(tag(tube([0, 1, 2, 3, 4, 5].map(p), [r, r * 1.15, r * 0.82, r * 1.2, r * 0.9, 0.004], 4, BONE, { up: [0, 0, 1], ao: 0.9 }), GUT));
	}
	// where it closes, its bone buttons, its two lapels
	for (const [x, y] of [[0.004, 1.335], [0.0, 1.235], [0.004, 1.140]]) { const p = on(TRUNK, [x, 0, -1], y, 0.004); m.push(tag(tube([V.add(p, [0, 0, 0.02]), V.add(p, [0, 0, -0.016]), V.add(p, [0, 0, -0.026])], [0.036, 0.036, 0.004], 9, BONE, { up: [0, 1, 0], ao: 1 }), SPINE)); }
	for (const q of both(tag(tube([[0.055, 1.50], [0.125, 1.455], [0.105, 1.385], [0.022, 1.375]].map(([x, y]) => { const l = Math.hypot(x, 0.2); return on(TRUNK, [x / l, 0, -0.2 / l], y, 0.008); }), [0.010, 0.046, 0.040, 0.006], 6, MEAT, { flat: 0.42, up: [0, 0, 1], ao: 1 }), BLACK))) m.push(q);
	// the ruff: two layers of pleats
	const waves = 10, rim = Array.from({ length: waves * 4 + 1 }, (_, j) => j / (waves * 4) * Math.PI * 2), ruff = (y, r, up, tall, turn) => {
		const w = j => [0, 1, 0, -1][(j + turn) % 4], put = (a, k, h) => round(a, r * k, r * k * 0.95, y + h);
		m.push(sheet([0, 1, 2, 3].map(row => rim.map((a, j) => row === 0 ? put(a, 0.30, 0.045) : row === 1 ? put(a, 0.92, up + 0.026 + w(j) * tall) : row === 2 ? put(a, 1.0, up + w(j) * tall) : put(a, 0.40, -0.025))), LINEN, (p, i) => i < 2 ? [0, 1, 0] : i === 2 ? V.norm([p[0], 0.4, p[2]]) : [0, -1, 0], (p, i, j) => [0.45, 1, 1, 0.35][i]));
	};
	ruff(1.485, 0.360, -0.005, 0.045, 0); ruff(1.550, 0.285, 0.010, 0.038, 2);
	return join(m, [0, SPRING, 0]);
}

// ---------------------------------------------------------------- his head: a mask of paint, Punch's nose, a fool's cap
const GRIN = t => { const u = 1 - t, a = [0, 0.150, -0.270], b = [0.150, 0.110, -0.275], c = [0.236, 0.292, -0.120]; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * b[k] + t * t * c[k]); };
const EYES = [0.098, 0.372, -0.205];
function head() {   // (origin: the joint of his neck)
	const s = [
		muscle([0, 0.34, 0.045], [0, 0.42, 0.01], [0, 0.35, -0.075], 0.205, 0.225, 0.185, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0, 0.21, 0.03], null, [0, 0.21, -0.05], 0.155, 0.16, 0.15, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0.085, 0.270, -0.215], [0.155, 0.262, -0.215], [0.205, 0.315, -0.105], 0.060, 0.086, 0.055, MEAT, { k: 0.045 }),   // (cheeks, pushed up by the grin)
		muscle([0.030, 0.445, -0.225], [0.105, 0.488, -0.205], [0.200, 0.420, -0.090], 0.030, 0.040, 0.026, MEAT, { k: 0.028 }),
		muscle([0, 0.42, -0.235], [0, 0.40, -0.400], [0, 0.215, -0.455], 0.034, 0.064, 0.020, MEAT, { k: 0.030 }),   // (the nose: down to his chin)
		ball([0.030, 0.285, -0.300], 0.034, MEAT, { k: 0.03 }),
		muscle([0, 0.03, 0.03], null, [0, 0.16, 0.01], 0.085, 0.075, 0.10, MEAT, { k: 0.05, tendon: 0 }),
		Object.assign(muscle(V.add(GRIN(0), [0, -0.035, -0.02]), V.add(GRIN(0.5), [0.008, -0.034, -0.02]), V.add(GRIN(1), [0.012, 0.002, -0.02]), 0.092, 0.082, 0.016, DARK), { cut: true, k: 0.014 }),
		Object.assign(muscle([0, 0.105, -0.16], null, [0.085, 0.115, -0.14], 0.095, 0.10, 0.07, DARK), { cut: true, k: 0.02 }),
		hole([EYES[0], EYES[1], -0.205], [EYES[0] + 0.012, EYES[1], -0.285], 0.066, 0.072, 0.014),
	];
	const m = [fewer(skin(s, 0.0205, { mirror: true, id: FACE }), 790)];
	for (let i = 0; i < 5; i++) { const t = 0.075 + i * 0.185, q = GRIN(t), g = 0.052 * (1 - t * 0.55), w = 0.0295 * (1 - t * 0.22); m.push(...both(tag(tube([V.add(q, [0, g * 0.9, 0.034]), V.add(q, [0, g * 0.1, 0.018]), V.add(q, [(i % 2 - 0.5) * 0.006, -g * (0.80 + 0.35 * h1(i, 3)), 0.022])], [w * 0.96, w, w * 0.62], 5, BONE, { flat: 0.55, up: [0, 0, 1], ao: 1 }), TOOTH))); }
	for (const q of both(eye(EYES, 0.062, EYE, { n: 9, m: 6 }))) m.push(q);
	for (const [q, r] of [[1, 0.020], [-1, 0.027]]) m.push(tag(tube([[q * (EYES[0] - 0.006), EYES[1] - 0.004, EYES[2] - 0.045], [q * (EYES[0] - 0.006), EYES[1] - 0.004, EYES[2] - 0.0655], [q * (EYES[0] - 0.006), EYES[1] - 0.004, EYES[2] - 0.0675]], [r, r * 0.86, 0.001], 9, BONE, { ao: 1 }), BLACK));
	// the cap: tight round his skull, two horns that hang over, a bone bell on each
	const cap = [
		muscle([0, 0.445, 0.085], [0, 0.515, 0.02], [0, 0.545, -0.055], 0.190, 0.200, 0.150, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0, 0.42, 0.10], null, [0, 0.20, 0.115], 0.180, 0.170, 0.105, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.06, 0.56, 0.02], [0.20, 0.775, 0.02], [0.395, 0.715, 0.0], 0.150, 0.108, 0.062, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.385, 0.720, 0.0], [0.460, 0.675, -0.004], [0.478, 0.560, -0.012], 0.062, 0.046, 0.020, MEAT, { k: 0.03, tendon: 0 }),
	];
	m.push(fewer(skin(cap, 0.030, { mirror: true, id: GREEN }), 240), ...both(eye([0.482, 0.515, -0.014], 0.054, SPINE, { n: 8, m: 5 })));
	return join(m);
}
function jaw() {   // (origin: its hinge)
	const s = [
		muscle([0.192, 0.250, -0.055], [0.178, 0.108, -0.150], [0.040, 0.050, -0.265], 0.036, 0.052, 0.056, MEAT, { k: 0.04 }),
		muscle([0, 0.045, -0.262], null, [0.045, 0.047, -0.262], 0.058, 0.058, 0.056, MEAT, { k: 0.04 }),
		muscle([0, 0.035, -0.275], [0, -0.005, -0.370], [0, 0.075, -0.440], 0.058, 0.060, 0.022, MEAT, { k: 0.04 }),   // (his chin: up to his nose)
		muscle([0, 0.045, -0.12], null, [0.075, 0.060, -0.12], 0.060, 0.062, 0.055, MEAT, { k: 0.05, tendon: 0 }),
	];
	const f = skin(s, 0.0205, { mirror: true, id: FACE });
	f.C = f.C.map((c, i) => { const [x, y, z] = f.P[i], in_ = Math.hypot(x / 0.150, (z + 0.03) / 0.215) < 1 && f.N[i][1] > -0.2; return in_ ? [0, 0.1, 1, c[3]] : c; });   // (in his mouth: black)
	const m = [fewer(f, 256)];
	for (let i = 0; i < 5; i++) { const t = 0.075 + i * 0.185, q = V.add(GRIN(t), [-0.010 * t, -0.034 * (1 - t * 0.55), 0.036]), g = 0.054 * (1 - t * 0.5), w = 0.0275 * (1 - t * 0.22); m.push(...both(tag(tube([V.add(q, [0, -g * 0.9, 0.004]), V.add(q, [0, 0, 0]), V.add(q, [(0.5 - i % 2) * 0.006, g * (0.42 + 0.35 * h1(i, 8)), 0.004])], [w * 0.96, w, w * 0.62], 5, BONE, { flat: 0.55, up: [0, 0, 1], ao: 1 }), TOOTH))); }
	return join(m, JAW);
}

// ---------------------------------------------------------------- his arms
function arm() {   // (origin: his shoulder) a puffed sleeve, tight at the elbow
	const s = [ball([0.035, -0.035, 0], 0.142, MEAT, { k: 0.05 }), muscle([0.03, -0.04, 0], [0.018, -0.23, 0], [0, -L.arm, 0], 0.125, 0.088, 0.060, MEAT, { k: 0.05, tendon: 0 })];
	return join([fewer(skin(s, 0.030, { id: GREEN }), 168)]);
}
function forearm() {   // (origin: his elbow) a sleeve that opens wide and torn, a frill, a glove with long fingers
	const W = -L.forearm, s = [ball([0, 0, 0], 0.066, MEAT, { k: 0.03 }), muscle([0, 0.0, 0], [0, -0.17, 0.0], [0, -0.33, 0], 0.062, 0.070, 0.082, MEAT, { k: 0.03, tendon: 0 })];
	const m = [fewer(skin(s, 0.026, { id: GREEN }), 80)], n = 12;
	const ring = (r, y, saw, w = 0) => Array.from({ length: n + 1 }, (_, j) => { const J = j % n, a = j / n * Math.PI * 2, k = J % 2 ? 1 : 0; return round(a, r + k * w, r + k * w, y - k * saw * (0.6 + 0.7 * h1(J, 5))); });
	m.push(sheet([ring(0.060, -0.235, 0), ring(0.108, -0.335, 0.0), ring(0.128, -0.375, 0.085)], GREEN, p => V.norm([p[0], 0.1, p[2]])));
	m.push(sheet([ring(0.052, W + 0.075, 0), ring(0.098, W + 0.030, 0, 0.012), ring(0.108, W - 0.012, 0.030, 0.012), ring(0.050, W + 0.02, 0)], LINEN, (p, i) => i < 3 ? V.norm([p[0], 0.2, p[2]]) : [0, -1, 0], (p, i) => [0.4, 1, 1, 0.35][i]));
	const h = [muscle([0, W + 0.06, 0], null, [0, W - 0.02, 0], 0.040, 0.042, 0.050, MEAT, { k: 0.03, tendon: 0 }), muscle([-0.032, W - 0.055, 0], null, [0.034, W - 0.055, 0], 0.052, 0.056, 0.052, MEAT, { k: 0.03, tendon: 0 })];
	for (const [x, dx, l] of [[-0.050, -0.052, 0.225], [0.0, 0.0, 0.255], [0.050, 0.055, 0.225]]) h.push(muscle([x, W - 0.075, 0], [x + dx * 0.9, W - 0.080 - l * 0.55, 0.030], [x + dx * 1.15, W - 0.075 - l, -0.050], 0.036, 0.034, 0.015, MEAT, { k: 0.012, tendon: 0 }));
	h.push(muscle([-0.045, W - 0.03, -0.02], [-0.115, W - 0.075, -0.045], [-0.120, W - 0.150, -0.085], 0.032, 0.031, 0.014, MEAT, { k: 0.018, tendon: 0 }));
	m.push(fewer(skin(h, 0.0170, { id: LINEN }), 236));
	return join(m);
}

exports.build = () => ({ chest: chest(), head: head(), jaw: jaw(), arm_r: arm(), arm_l: mirrored('arm_r'), forearm_r: forearm(), forearm_l: mirrored('forearm_r'), spring: spring(SPRING), spring_low: spring(PRESSED) });
exports.AT = { SPRING, PRESSED, NECK, L, JAW, SHOULDER };

// ---------------------------------------------------------------- his drawing
const BIG = 0.5;
const each = (q, fn) => { for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const a = q.I[q.own[i]]; fn(i, Math.round(q.C[a * 4 + 3] * 10), [q.X[i * 3] / BIG, q.X[i * 3 + 1] / BIG, q.X[i * 3 + 2] / BIG], [q.N[a * 3], q.N[a * 3 + 1], q.N[a * 3 + 2]]); } };
const inks = fn => (q, S, T) => each(q, (i, id, p, n) => { const v = fn(id, p, n, T); if (v !== undefined && v * BIG > q.ink[i]) q.ink[i] = v * BIG; });
const lit = n => n[0] * -0.36 + n[1] * 0.62 + n[2] * -0.62;
// what's painted on his face: a black diamond over each eye, a brow far up, the grin drawn on past its corners
const mask = inks((id, p, n, T) => {
	if (id !== FACE) return;
	const x = Math.abs(p[0]); if (x < 0.040 && p[2] < -0.24) return;
	const rough = (T.noise(p[0] * 40, p[1] * 40, p[2] * 40) - 0.5) * 0.006, front = n[2] < 0.25 && p[2] < 0;
	if (!front) return;
	const dx = Math.abs(x - EYES[0]) / 0.060, dy = (p[1] - EYES[1]) / (p[1] > EYES[1] ? 0.112 : 0.128);
	const diamond = (1 - Math.pow(dx, 0.85) - Math.pow(Math.abs(dy), 0.85)) * 0.045 + rough;
	return diamond;
});
// a line from a to b as seen from the front or the back (x, y), with stitches across it
const sewn = (p, a, b, every) => { const d = [b[0] - a[0], b[1] - a[1]], l = Math.hypot(...d), t = ((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / l, off = Math.abs((p[0] - a[0]) * d[1] - (p[1] - a[1]) * d[0]) / l; if (t < -0.01 || t > l + 0.01) return -1; const k = Math.abs(((t / every) % 1 + 1) % 1 - 0.5) * every; return Math.max(0.0045 * Math.sin(clamp(t / l, 0, 1) * Math.PI) + 0.001 - off, Math.min(0.0032 - k, 0.024 - off)); };
const coat = inks((id, p, n) => {
	if (id !== GREEN || p[1] < 0.085) return;
	if (n[2] < -0.25) return Math.max(p[1] < 0.42 ? 0.0042 - Math.abs(p[0] - 0.045 + 0.012 * Math.sin(p[1] * 19)) : -1, sewn(p, [-0.055, 0.20], [-0.165, 0.33], 0.036));
	if (n[2] > 0.25) return Math.max(0.0035 - Math.abs(p[0]), sewn(p, [0.05, 0.42], [0.13, 0.17], 0.040));
});
// two greens: every other point of the skirt and every other pleat of a sleeve is the dark one
const cloth = (p, n, T) => 0.5 + clamp((lit(n) - 0.52) * 3, 0, 0.42) - clamp((-0.20 - lit(n)) * 2.4, 0, 0.4) + (T.noise(p[0] * 9, p[1] * 6, p[2] * 9) - 0.5) * 0.22;
const skirt = (p, n, s, T) => p[1] < 0.108 && Math.floor((Math.atan2(p[0], -p[2]) / (Math.PI * 2) * 9 + 9.0)) % 2 === 1 ? 0.12 : cloth(p, n, T);
const puff = (p, n, s, T) => p[1] > -0.155 + 0.018 * Math.sin(p[0] * 60) && Math.floor(Math.atan2(p[0] - 0.035, -p[2]) / (Math.PI * 2) * 10 + 10) % 2 === 1 ? 0.12 : cloth(p, n, T);
exports.comic = {
	big: BIG, texel: 0.0030,
	ink: { shut: 0.75, black: 0.53, nicks: 6, mats: {
		[GREEN]: { light: 0.0 }, [LINEN]: { shut: 0.65, folds: 1.4, forms: 1.2 }, [FACE]: { shut: 0.6, folds: 1.6, forms: 1.2, under: 0.06 }, [SPINE]: { shut: 0.75, folds: 0.8, forms: 0.5 }, [GUT]: { light: 0.02 },
		[TOOTH]: { shut: 0.4, folds: 0.8, under: 0, light: 0.1 }, [EYE]: { plain: true, light: 0.2 }, [BLACK]: { plain: true, light: 0.0 } } },
	pieces: { chest: { nicks: 8, hand: coat, mats: { [GREEN]: { tone: skirt }, [BLACK]: { plain: true }, [LINEN]: { shut: 0.7, folds: 1.2, forms: 1.0 }, [GUT]: { light: 0.02 }, [SPINE]: { shut: 0.4 } } }, head: { apart: 0.007, long: 0.018, nicks: 3, hand: mask }, jaw: { apart: 0.007, long: 0.014, nicks: 2 }, arm_r: { nicks: 4, mats: { [GREEN]: { tone: puff } } }, spring: { nicks: 0, long: 0.02 }, spring_low: { nicks: 0, long: 0.02 }, forearm_r: { apart: 0.007, long: 0.016, nicks: 4 } },
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['1f6a12', '5fd214', 'c4ff4a'], ['8a7a66', 'e6dbc2', 'fffaea'], ['8b86a0', 'eee9ee', 'ffffff'], ['8a6530', 'e8cf92', 'fff2c4'], ['10060b', '33101b', '5b2130'], ['8f6a1e', 'edcf66', 'fff4b4'], ['c9b84a', 'fbf3a8', 'fffbd8', 0.55], ['07070b', '14141c', '34343f']],
};
