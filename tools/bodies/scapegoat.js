// Scapegoat: a white goat that stands up like a priest, its wool stiff with old blood. Its pieces; metres; it looks along -Z, up is Y.
//   bash tools/comic/make.sh scapegoat
const { V, MEAT, BONE, DARK, muscle, ball, hole, tube, bez, both, join, tag, skin, bar, eye, mirrored, clamp, mix } = require('../comic/kit.js');
const WOOL = 0, SOAKED = 1, FACE = 2, LEG = 3, HORN = 4, EYE = 5, PUPIL = 6, BRASS = 7;   // (wool and soaked wool, face and leg run into each other on one skin: they have to be neighbours)
// Where its pieces turn when it stands, and how long its bones are (the rig has the same numbers).
const PIVOT = { hips: [0, 1.42, 0], chest: [0, 1.80, 0], neck: [0, 2.34, -0.02], head: [0, 2.68, -0.12] };
const L = { arm: 0.50, forearm: 0.50, thigh: 0.62, shin: 0.60, foot: 0.52 };
const BIG = 1.14, JAW = [0, -0.075, -0.13].map(x => x * BIG), CHIN = [0, -0.115, -0.40].map(x => x * BIG);   // (its head is made this much bigger)

// A soft noise, 0..1, the same every time.
const h = (x, y, z) => { const s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return s - Math.floor(s); };
function soft(x, y, z) {
	const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), e = t => t * t * (3 - 2 * t), a = e(x - i), b = e(y - j), c = e(z - k), r = (u, v) => mix(h(i, u, v), h(i + 1, u, v), a);
	return mix(mix(r(j, k), r(j + 1, k), b), mix(r(j, k + 1), r(j + 1, k + 1), b), c);
}
// Old blood in its wool: `much(point)` over 0.5 is soaked. Its edge runs along the strands.
const soak = (m, much) => { m.C = m.C.map((c, i) => { const p = m.P[i]; return [c[0], c[1], c[2], clamp(much(p) + (soft(p[0] * 13, p[1] * 2.6, p[2] * 13) - 0.5) * 0.9, 0, 1) / 10]; }); return m; };
// Other materials for some of its points.
const paint = (m, way) => { m.C = m.C.map((c, i) => { const id = way(m.P[i], m.N[i]); return id === undefined ? c : [c[0], c[1], c[2], id / 10]; }); return m; };

// A lock of wool from a, down through m to its point b.
const lock = (a, m, b, r, k = 0.03, tip = 0.006) => muscle(a, m, b, r * 0.80, r, tip, MEAT, { k, tendon: 0 });
// The points of these locks, sharp: the skin melted out of them ends blunt.
const points = locks => locks.map(s => tag(tube(s.pts.slice(-4), [0.96, 1.0, 0.92].map((k, i) => s.rad[s.rad.length - 4 + i] * k).concat(0.002), 5, MEAT, { ao: 1, up: [0, 0, 1] }), WOOL));

// ---------------------------------------------------------------- its trunk
function hips() {
	const s = [
		muscle([0, 1.22, 0.02], [0, 1.46, 0.03], [0, 1.78, 0.0], 0.23, 0.31, 0.25, MEAT, { k: 0.10, tendon: 0 }),
		muscle([0.10, 1.30, 0.05], null, [0.20, 1.38, 0.05], 0.22, 0.23, 0.21, MEAT, { k: 0.09, tendon: 0 }),
	];
	for (let i = 0; i < 7; i++) { const a = (i + 0.5) / 7 * Math.PI, d = [Math.sin(a), 0, -Math.cos(a)], w = 0.30; s.push(lock([d[0] * 0.20, 1.70, d[2] * 0.20], [d[0] * w * 1.02, 1.46, d[2] * w * 1.02], [d[0] * w * 1.05, 1.10 - (i % 3) * 0.05, d[2] * w * 1.05], 0.085, 0.030)); }
	s.push(lock([0, 1.40, 0.28], [0, 1.44, 0.44], [0, 1.24, 0.52], 0.08, 0.04));   // (its tail)
	return join([soak(skin(s, 0.073, { mirror: true, id: WOOL }), p => p[1] < 1.2 ? 0.45 : 0.05)], PIVOT.hips);
}
function chest() {
	const s = [
		muscle([0, 1.76, 0.0], [0, 2.02, 0.02], [0, 2.34, 0.0], 0.25, 0.31, 0.21, MEAT, { k: 0.10, tendon: 0 }),
		muscle([0.04, 2.24, 0.02], null, [0.30, 2.22, 0.0], 0.17, 0.17, 0.16, MEAT, { k: 0.08, tendon: 0 }),
		muscle([0, 2.20, -0.16], [0, 2.02, -0.30], [0, 1.78, -0.24], 0.14, 0.15, 0.10, MEAT, { k: 0.08, tendon: 0 }),   // (its breast)
	];
	// its coat hangs off it in locks, the ones in front the longest
	const down = [[0.0, 2.24, -0.24, 0.0, 1.98, -0.42, 0.02, 1.50, -0.37, 0.080], [0.12, 2.26, -0.22, 0.15, 2.00, -0.37, 0.12, 1.60, -0.35, 0.080], [0.23, 2.28, -0.16, 0.27, 2.02, -0.29, 0.25, 1.56, -0.30, 0.080], [0.33, 2.26, -0.08, 0.38, 2.04, -0.17, 0.37, 1.66, -0.18, 0.080],
		[0.07, 2.12, -0.32, 0.075, 1.86, -0.41, 0.07, 1.40, -0.36, 0.070], [0.20, 2.08, -0.29, 0.22, 1.84, -0.35, 0.19, 1.44, -0.32, 0.070],
		[0.36, 2.26, 0.06, 0.42, 2.00, 0.07, 0.40, 1.62, 0.07, 0.085], [0.26, 2.28, 0.16, 0.31, 2.02, 0.25, 0.29, 1.60, 0.27, 0.085], [0.10, 2.30, 0.20, 0.13, 2.04, 0.31, 0.12, 1.56, 0.33, 0.085]];
	for (const [a, b, c, d, e, f, g, i, j, r] of down) s.push(lock([a, b, c], [d, e, f], [g, i, j], r, 0.026));
	return join([soak(skin(s, 0.060, { mirror: true, id: WOOL }), p => p[2] < -0.2 ? 0.80 - (p[1] - 1.42) * 0.62 - Math.abs(p[0]) * 0.6 : 0.05 + clamp(1.75 - p[1], 0, 0.3))], PIVOT.chest);
}
function neck() {   // a thick ruff of wool
	const s = [muscle([0, 2.26, 0.0], [0, 2.50, -0.03], [0, 2.76, -0.09], 0.20, 0.17, 0.13, MEAT, { k: 0.08, tendon: 0 })];
	for (const [n, y, out, long, r, turn] of [[8, 2.66, 0.13, 0.36, 0.062, 0.0], [9, 2.50, 0.17, 0.42, 0.074, 0.5]]) for (let i = 0; i < n; i++) {
		const a = (i + turn) / (n - 1 + turn) * Math.PI, d = [Math.sin(a), 0, -Math.cos(a)], l = long * (0.88 + (i * 5 % 3) * 0.12), z = -0.10 + (2.70 - y) * 0.35;
		s.push(lock([d[0] * out * 0.7, y + 0.03, d[2] * out * 0.7 + z], [d[0] * (out + 0.10), y - l * 0.34, d[2] * (out + 0.10) + z * 0.8], [d[0] * (out + 0.15), y - l, d[2] * (out + 0.15) + z * 0.6], r, 0.024));
	}
	return join([soak(skin(s, 0.054, { mirror: true, id: WOOL }), p => 0.06 + clamp(-0.18 - p[2], 0, 0.3) * 1.9 - Math.abs(p[0]) * 0.8)], PIVOT.neck);
}
// Its wool in long stiff locks: a panel of it, hanging along -Y from its root; -Z is its outside. A lock: [x, z at its root, how long, x and z of its point, how far it bends sideways, how thick]
function panel(locks, r, soaked, cell = 0.067) {
	const lo = Math.max(...locks.map(l => l[2])), s = locks.map(([x, z, long, x1, z1, bend, w = 1]) => muscle([x, 0.05, z], [mix(x, x1, 0.5) + bend, -long * 0.46, mix(z, z1, 0.5) - 0.025], [x1, -long, z1], r * w * 0.80, r * w * 1.12, 0.010, MEAT, { k: 0.026, tendon: 0 }));
	return soak(join([skin(s, cell, { id: WOOL }), ...points(s)]), p => soaked(-p[1] / lo, p));
}
// (how soaked it is: from this far down it, higher up along some locks than others)
const hem = (from, more = 0.14) => (t, p) => 0.5 + (t - from - more * Math.sin(p[0] * 19 + 1)) * 2.4;
const skirt_a = () => panel([[-0.18, 0.00, 0.84, -0.27, -0.01, -0.02], [-0.10, -0.03, 1.06, -0.13, -0.04, 0.02, 1.1], [-0.01, 0.0, 0.94, -0.04, 0.01, -0.02], [0.08, -0.03, 1.12, 0.10, -0.05, 0.02, 1.1], [0.17, 0.00, 0.88, 0.25, 0.0, 0.02], [0.03, -0.07, 0.70, 0.04, -0.12, -0.02, 0.85], [-0.15, -0.05, 0.62, -0.20, -0.09, 0.0, 0.8]], 0.066, hem(0.62));
const skirt_b = () => panel([[-0.15, 0.00, 0.98, -0.21, -0.01, -0.02], [-0.05, -0.03, 1.12, -0.05, -0.05, 0.02, 1.1], [0.05, -0.01, 0.92, 0.08, -0.02, -0.02, 1.05], [0.15, -0.02, 1.05, 0.20, -0.02, 0.02], [0.0, -0.07, 0.72, 0.02, -0.12, 0.02, 0.85]], 0.070, hem(0.34, 0.12));
const cape = () => panel([[-0.16, 0.00, 0.60, -0.23, -0.01, -0.02], [-0.06, -0.03, 0.82, -0.09, -0.05, 0.02, 1.1], [0.05, -0.02, 0.66, 0.06, -0.02, -0.02, 1.05], [0.15, 0.00, 0.76, 0.21, -0.02, 0.02], [0.0, -0.06, 0.48, -0.01, -0.11, 0.01, 0.85]], 0.068, hem(0.80));

// ---------------------------------------------------------------- its head: origin where the neck holds it, its nose along -Z
const EYES = [0.104, 0.074, -0.232], LOOKS = V.norm([0.66, 0.06, -0.75]);
function head() {
	const s = [
		muscle([0, 0.02, 0.04], [0, 0.085, -0.08], [0, 0.080, -0.22], 0.125, 0.145, 0.112, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0, 0.085, -0.20], [0, 0.070, -0.38], [0, -0.022, -0.555], 0.088, 0.066, 0.052, MEAT, { k: 0.05, tendon: 0 }),     // (its nose, bent like a hook)
		muscle([0.03, -0.01, -0.16], [0.035, -0.022, -0.36], [0.028, -0.062, -0.545], 0.082, 0.060, 0.052, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.045, -0.035, -0.52], null, [0.022, -0.080, -0.582], 0.046, 0.046, 0.036, MEAT, { k: 0.028, tendon: 0 }),         // (its lip)
		muscle([0.04, 0.155, -0.12], [0.112, 0.135, -0.19], [0.104, 0.112, -0.31], 0.045, 0.047, 0.024, MEAT, { k: 0.030, tendon: 0 }),   // (its brow, low over its eyes)
		muscle([0.105, 0.012, -0.12], [0.112, 0.000, -0.21], [0.066, 0.000, -0.35], 0.042, 0.040, 0.020, MEAT, { k: 0.030, tendon: 0 }),   // (its cheek bone)
		muscle([0.055, 0.19, -0.02], null, [0.09, 0.235, -0.03], 0.075, 0.075, 0.07, MEAT, { k: 0.05, tendon: 0 }),                       // (where its horns come out)
		hole(V.add(EYES, V.mul(LOOKS, 0.004)), V.add(EYES, V.mul(LOOKS, 0.12)), 0.052, 0.062, 0.014),
		hole([0.036, -0.020, -0.590], [0.058, 0.004, -0.560], 0.012, 0.010, 0.010),
		Object.assign(muscle([0.0, -0.050, -0.625], [0.010, -0.058, -0.612], [0.022, -0.078, -0.610], 0.007, 0.006, 0.006, DARK), { cut: true, k: 0.008 }),
	];
	// its forelock, between the horns
	for (const [x, l, r] of [[0.0, 0.20, 0.040], [0.045, 0.15, 0.034]]) s.push(lock([x, 0.215, -0.02], [x * 1.1, 0.225, -0.13], [x * 0.9, 0.225 - l * 0.6, -0.13 - l * 0.55], r, 0.018));
	const f = skin(s, 0.0245, { mirror: true, id: FACE });
	paint(f, p => p[2] < -0.505 - p[1] * 0.55 + 0.02 * Math.sin(p[0] * 60) ? LEG : undefined);
	const m = [f, ...both(horn())], T = V.norm(V.cross([0, 1, 0], LOOKS)), up = V.cross(LOOKS, T);
	m.push(...both(eye(EYES, 0.0560, EYE, { n: 12, m: 9 })));
	const slot = eye([0, 0, 0], [0.034, 0.0125, 0.006], PUPIL, { n: 10, m: 6 }), at = V.add(EYES, V.mul(LOOKS, 0.0540)), turn = p => V.add(V.add(V.mul(T, p[0]), V.mul(up, p[1])), V.mul(LOOKS, p[2]));
	slot.P = slot.P.map(p => V.add(at, turn(p))); slot.N = slot.N.map(turn); m.push(...both(slot));
	// its lids: heavy
	const lid = (from, to, r) => { const pts = []; for (let i = 0; i <= 10; i++) { const a = mix(from, to, i / 10); pts.push(V.add(EYES, V.add(V.mul(LOOKS, 0.034), V.add(V.mul(T, Math.cos(a) * 0.052), V.mul(up, Math.sin(a) * 0.026 + 0.010))))); } return tag(tube(pts, pts.map((_, i) => r * (0.35 + 0.65 * Math.sin(Math.PI * i / 10))), 7, MEAT, { ao: 1 }), FACE); };
	m.push(...both(lid(0.0, Math.PI, 0.021)), ...both(lid(Math.PI + 0.25, Math.PI * 2 - 0.25, 0.012)));
	const all = join(m); all.P = all.P.map(p => V.mul(p, BIG)); return all;
}
const HORNS = [[0.078, 0.20, -0.035], [0.100, 0.36, -0.050], [0.140, 0.54, -0.010], [0.195, 0.70, 0.100], [0.265, 0.80, 0.270], [0.345, 0.815, 0.460], [0.430, 0.735, 0.625], [0.505, 0.590, 0.715], [0.565, 0.430, 0.715], [0.600, 0.300, 0.650]];
function horn() {   // rings all the way up it
	const at = t => { const k = clamp(t, 0, 1) * (HORNS.length - 1), i = Math.min(Math.floor(k), HORNS.length - 2), u = k - i, p = j => HORNS[clamp(j, 0, HORNS.length - 1)], [a, b, c, d] = [p(i - 1), p(i), p(i + 1), p(i + 2)]; return [0, 1, 2].map(q => 0.5 * (2 * b[q] + (c[q] - a[q]) * u + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * u * u + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * u * u * u)); };
	const pts = [], rad = [], lit = [], n = 15;
	for (let i = 0; i < n; i++) for (const [u, k, l] of [[0.0, 0.88, 0.15], [0.30, 1.10, 1], [0.72, 1.02, 0.9]]) { const t = (i + u) / n * 0.97; pts.push(at(t)); rad.push((0.092 * Math.pow(1 - t, 0.62) + 0.004) * mix(k, 1, t * t)); lit.push(mix(l, 1, t * t * t)); }
	pts.push(at(1)); rad.push(0.003); lit.push(1);
	const sides = 10, m = tag(tube(pts, rad, sides, BONE, { flat: 1.25, up: [1, 0, 0], ao: 1 }), HORN);
	m.C = m.C.map((c, i) => [0, lit[Math.floor(i / (sides + 1))], 0, HORN / 10]); return m;
}
function jaw() {   // origin: its hinge
	const j = p => V.sub(p, V.mul(JAW, 1 / BIG)), s = [
		muscle(j([0.075, -0.060, -0.13]), j([0.062, -0.105, -0.26]), j([0.018, -0.118, -0.42]), 0.040, 0.046, 0.036, MEAT, { k: 0.035, tendon: 0 }),
		muscle(j([0, -0.100, -0.22]), null, j([0, -0.115, -0.54]), 0.050, 0.044, 0.034, MEAT, { k: 0.035, tendon: 0 }),
		ball(j([0, -0.122, -0.545]), 0.036, MEAT, { k: 0.03 }),
	];
	const m = paint(skin(s, 0.026, { mirror: true, id: FACE }), p => p[2] - 0.13 < -0.50 ? LEG : undefined); m.P = m.P.map(p => V.mul(p, BIG)); return m;
}
function beard() {   // origin: its chin; long, its end soaked
	const s = [];
	for (const [x, z, l, r, w] of [[0, -0.045, 0.62, 0.040, 0.03], [0.030, 0.0, 0.50, 0.036, -0.02], [0.0, 0.035, 0.56, 0.040, 0.02], [0.022, 0.065, 0.36, 0.032, 0.0]]) s.push(lock([x, 0.03, z], [x * 1.5 + w * 0.3, -l * 0.45, z + w * 0.8], [x * 0.6 + w * 0.4, -l, z * 0.5 + w], r, 0.018, 0.005));
	return soak(join([skin(s, 0.035, { mirror: true, id: WOOL }), ...points(s).flatMap((m, i) => s[i].pts[7][0] > 0.012 ? both(m) : [m])]), p => 0.5 + (-p[1] - 0.26) * 2.6);
}
function ear() {   // origin: its root; along +X, hanging; its opening forward (-Z)
	const pts = [], rad = []; for (let i = 0; i <= 8; i++) { const t = i / 8; pts.push([0.30 * t, 0.030 * Math.sin(t * 3) - 0.16 * t * t, 0.03 * t]); rad.push(0.012 + 0.060 * Math.pow(Math.sin(Math.PI * (0.14 + 0.84 * t)), 0.85)); }
	const m = tag(tube(pts, rad, 10, MEAT, { flat: 0.34, up: [0, 0, 1], ao: 1 }), FACE); m.C = m.C.map((c, i) => [0, m.N[i][2] < -0.45 && m.P[i][0] > 0.03 && m.P[i][0] < 0.25 ? 0.18 : 1, 0, FACE / 10]); return m;
}
function bell() {   // it hangs from the end of one horn. Origin: where its cord goes round the horn
	const m = [tag(tube([[0, -0.170, 0], [0, -0.176, 0], [0, -0.200, 0], [0, -0.285, 0], [0, -0.345, 0], [0, -0.368, 0], [0, -0.360, 0]], [0.004, 0.046, 0.068, 0.084, 0.104, 0.126, 0.100], 14, BONE, { ao: 1, up: [0, 0, 1] }), BRASS), tag(tube([[0, -0.354, 0], [0, -0.358, 0]], [0.100, 0.002], 14, BONE, { ao: 0.1, up: [0, 0, 1] }), PUPIL)];
	m.push(eye([0, -0.372, 0], 0.032, LEG, { n: 10, m: 6 }), bar([[0, 0.02, 0], [0.006, -0.08, 0], [0, -0.175, 0]], 0.011, LEG, { sides: 5 }), bar(Array.from({ length: 11 }, (_, i) => { const a = i / 10 * Math.PI * 2; return [Math.sin(a) * 0.036, 0.034 + Math.cos(a) * 0.030, 0]; }), 0.012, LEG, { sides: 5 }));
	return join(m);
}

// ---------------------------------------------------------------- its limbs: each hangs from its joint; its shin side is -Z
function arm() {   // a sleeve of wool
	const s = [ball([0, 0, 0], 0.135, MEAT, { k: 0.06 }), muscle([0, 0, 0], [0.01, -0.24, 0], [0, -L.arm, 0], 0.125, 0.105, 0.060, MEAT, { k: 0.05, tendon: 0 })];
	for (const [a, y, l, r] of [[0.2, -0.06, 0.50, 0.058], [1.3, -0.02, 0.54, 0.062], [2.4, -0.08, 0.58, 0.062], [3.5, -0.10, 0.66, 0.062], [4.6, -0.06, 0.52, 0.060], [5.6, -0.10, 0.44, 0.055]]) { const d = [Math.sin(a), 0, -Math.cos(a)]; s.push(lock([d[0] * 0.07, y, d[2] * 0.07], [d[0] * 0.13, y - l * 0.5, d[2] * 0.13], [d[0] * 0.145, y - l, d[2] * 0.145], r, 0.022)); }
	return soak(skin(s, 0.048, { id: WOOL }), p => 0.16 + clamp(-0.36 - p[1], 0, 1) * 2.4);
}
const bone = (long, r0, r1, knob, up) => [muscle([0, 0, 0], [0, -long * 0.5, -0.004], [0, -long, 0], r0, mix(r0, r1, 0.5) * 0.92, r1, MEAT, { k: 0.03, tendon: 0 }), ball([0, 0, -0.006], knob, MEAT, { k: 0.035 }), ball([0, -long, 0], knob * 0.86, MEAT, { k: 0.035 }), muscle([0, -0.06, up], [0, -long * 0.5, up * 1.15], [0, -long * 0.92, up * 0.8], 0.013, 0.015, 0.012, MEAT, { k: 0.010 })];
const forearm = () => skin(bone(L.forearm, 0.056, 0.040, 0.062, 0.040), 0.030, { id: LEG });
function hoof(k) {   // a split hoof: its middle at 0, its sole at -0.115 * k, its toes along -Z
	const s = [muscle([0.030, 0.050, 0.020], [0.040, -0.010, -0.010], [0.046, -0.070, -0.030], 0.034, 0.046, 0.056, BONE, { k: 0.015, tendon: 0 }), muscle([0.042, -0.045, -0.030], null, [0.034, -0.095, -0.150], 0.052, 0.046, 0.012, BONE, { k: 0.02, tendon: 0 }), Object.assign(muscle([0, 0.02, -0.20], null, [0, -0.14, 0.05], 0.013, 0.014, 0.010, BONE), { cut: true, k: 0.008 })];
	const m = skin(s, 0.025, { mirror: true, id: LEG }); m.P.forEach((p, i) => { if (p[1] < -0.115) { p[1] = -0.115; m.N[i] = [0, -1, 0]; } }); m.P = m.P.map(p => V.mul(p, k)); return m;
}
const move = (m, by) => { m.P = m.P.map(p => V.add(p, by)); return m; };
function hand() {   // origin: its wrist; it goes on along -Y, the front of the hoof is -Z; its sole 0.225 under it
	return join([skin([ball([0, 0, 0], 0.042, MEAT, { k: 0.02 }), muscle([0, 0, 0], [0, -0.05, -0.004], [0, -0.11, -0.012], 0.034, 0.031, 0.044, MEAT, { k: 0.03, tendon: 0 }), muscle([0.018, -0.07, 0.040], null, [0.020, -0.10, 0.052], 0.016, 0.017, 0.010, MEAT, { k: 0.012, tendon: 0 })], 0.025, { mirror: true, id: LEG }), move(hoof(1.0), [0, -0.11, -0.012])]);
}
function thigh() {
	const s = [ball([0, 0, 0], 0.17, MEAT, { k: 0.06 }), muscle([0, 0, 0.0], [0.01, -0.28, 0.0], [0, -L.thigh, 0], 0.165, 0.150, 0.070, MEAT, { k: 0.06, tendon: 0 })];
	for (const [a, y, l, r] of [[0.0, -0.10, 0.56, 0.062], [1.2, -0.06, 0.60, 0.070], [2.4, -0.10, 0.62, 0.070], [3.6, -0.08, 0.60, 0.070], [4.9, -0.12, 0.54, 0.064]]) { const d = [Math.sin(a), 0, -Math.cos(a)]; s.push(lock([d[0] * 0.10, y, d[2] * 0.10], [d[0] * 0.17, y - l * 0.5, d[2] * 0.17], [d[0] * 0.15, y - l, d[2] * 0.15], r, 0.024)); }
	return soak(skin(s, 0.058, { id: WOOL }), p => 0.15 + clamp(-0.40 - p[1], 0, 1) * 2.0);
}
const shin = () => skin(bone(L.shin, 0.070, 0.042, 0.074, 0.048), 0.033, { id: LEG });
function foot() {   // origin: its hock; its sole 0.52 under it, a little in front
	return join([skin([...bone(0.40, 0.046, 0.036, 0.058, 0.040), muscle([0, 0.04, 0.03], null, [0, -0.03, 0.045], 0.026, 0.034, 0.02, MEAT, { k: 0.02, tendon: 0 }), muscle([0, -0.40, 0], null, [0, -0.45, -0.03], 0.036, 0.036, 0.044, MEAT, { k: 0.03, tendon: 0 }), muscle([0.022, -0.37, 0.045], null, [0.024, -0.41, 0.062], 0.018, 0.019, 0.011, MEAT, { k: 0.012, tendon: 0 })], 0.030, { mirror: true, id: LEG }), move(hoof(1.18), [0, -L.foot + 0.115 * 1.18, -0.035])]);
}

exports.build = () => {
	const o = { hips: hips(), chest: chest(), neck: neck(), head: head(), jaw: jaw(), beard: beard(), bell: bell(), skirt_a_r: skirt_a(), skirt_b: skirt_b(), cape_r: cape(), skirt_a_l: mirrored('skirt_a_r'), cape_l: mirrored('cape_r') };
	for (const [k, m] of Object.entries({ ear: ear(), arm: arm(), forearm: forearm(), hand: hand(), thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};
Object.assign(exports, { PIVOT, L, JAW, CHIN, BELL: V.mul(HORNS[8], BIG) });
exports.comic = {
	big: 0.5, texel: 0.0030,
	ink: { shut: 0.75, black: 0.50, nicks: 3, under: 0.06, light: 0.05, mats: { [SOAKED]: { light: -0.02 }, [FACE]: { shut: 0.65, light: 0.06 }, [LEG]: { shut: 0.5 }, [HORN]: { shut: 0.6 }, [EYE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true }, [BRASS]: { shut: 0.4, light: 0.05 } } },
	pieces: { neck: { shut: 0.45, nicks: 2 }, chest: { shut: 0.6 }, head: { apart: 0.006, long: 0.014, nicks: 2 }, jaw: { nicks: 0 }, bell: { nicks: 0 }, ear_r: { nicks: 0 }, forearm_r: { nicks: 0 }, shin_r: { nicks: 0 }, hand_r: { nicks: 0 }, foot_r: { nicks: 0 } },
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['8b8071', 'd6cfbd', 'f5f0e2'], ['170c0b', '33201b', '5c4034'], ['8f8576', 'dcd6c6', 'f7f3e8'], ['0d0c0f', '232128', '4d4a55'], ['0a090c', '1f1d25', '565362'], ['b8720c', 'f0a824', 'ffd978', 0.55], ['0c0804', '0c0804', '0c0804'], ['5a3a12', 'c08a2c', 'f0cd6a']],
};
