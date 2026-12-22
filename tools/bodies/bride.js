// The bride of the VOW: a head taller than him, and thin; tallow over long bones, the lace she was married in rotten on her,
// her veil grown into her face. 3.6 m. The ring finger of her left hand has grown out into a bone spike, the ring still on it.
// Round her right wrist his left hand, cut off, still holding. Trunk pieces where they are when she stands; limbs hang down
// from their joints; the spike reaches out along -Z from her fist.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, flipX, rnd } = require('./sculpt.js');
const { solid, clamp, noise } = require('./solid.js');
const { S, reach, cloth, joinCloth, smooth } = require('./wedding.js');

const PIVOT = { Hips: [0, 1.90, 0], Belly: [0, 2.02, 0.01], Chest: [0, 2.42, 0.02], Head: [0, 3.10, -0.01] };
const LEN = { arm: 0.84, forearm: 0.88, thigh: 0.93, shin: 0.90 };
const SHOULDER = [0.275, 2.875, 0.02];

// ---- what she's built from: long bones, a long neck, a long face
const HEAD = [
	S([0, 3.40, 0.045], [0, 3.48, 0.01], [0, 3.41, -0.065], 0.110, 0.135, 0.103, MEAT, { k: 0.05 }),
	S([0, 3.36, -0.07], null, [0, 3.17, -0.10], 0.090, 0.078, 0.055, MEAT, { k: 0.05 }),
	S([0.02, 3.438, -0.158], [0.065, 3.446, -0.147], [0.110, 3.40, -0.075], 0.020, 0.026, 0.022, MEAT, { k: 0.025 }),
	S([0.045, 3.312, -0.142], [0.095, 3.312, -0.105], [0.118, 3.345, -0.015], 0.019, 0.027, 0.024, MEAT, { k: 0.025 }),
	S([0, 3.395, -0.168], null, [0, 3.318, -0.196], 0.012, 0.017, 0.015, MEAT, { k: 0.02 }),
	S([0.100, 3.32, 0.0], [0.100, 3.19, -0.03], [0.055, 3.080, -0.085], 0.026, 0.031, 0.025, MEAT, { k: 0.03 }),
	S([0.060, 3.080, -0.08], null, [0, 3.062, -0.128], 0.025, 0.030, 0.030, MEAT, { k: 0.03 }),
	S([0, 3.00, 0.03], null, [0, 3.32, 0.02], 0.066, 0.062, 0.070, MEAT, { k: 0.05 }),
	hole([0.050, 3.376, -0.115], [0.054, 3.370, -0.26], 0.036, 0.040, 0.02),
	hole([0, 3.205, -0.075], [0, 3.185, -0.27], 0.036, 0.042, 0.02), hole([0, 3.150, -0.075], [0, 3.140, -0.27], 0.030, 0.034, 0.02),   // (her mouth, wide open)
];
const CHEST = [
	S([0.02, 2.40, 0.02], [0.045, 2.66, 0.02], [0.02, 2.93, 0.03], 0.122, 0.158, 0.110, DARK, { k: 0.07 }),
	S([0.03, 2.94, 0.03], [0.16, 2.945, 0.025], [0.27, 2.875, 0.02], 0.060, 0.056, 0.058, DARK, { k: 0.07 }),
	S([0, 2.92, 0.025], null, [0, 3.08, 0.020], 0.082, 0.074, 0.074, DARK, { k: 0.04 }),
];
const BELLY = [S([0.02, 1.98, 0.01], [0.010, 2.20, 0.005], [0.02, 2.44, 0.02], 0.150, 0.100, 0.124, DARK, { k: 0.05 })];
const round = r => (a, y, o = 0) => { const d = r(a, y) + o; return [Math.sin(a) * d, y, -Math.cos(a) * d]; };

function rose(c, o, size) {   // (a dead rose, looking along o)
	const out = [], x = V.norm(V.cross(o, [0.1, 1, 0.2])), y = V.cross(o, x);
	for (let k = 0; k < 11; k++) { const b = k * 2.4, t = k / 10, d = V.add(V.mul(x, Math.cos(b)), V.mul(y, Math.sin(b))), w = size * (0.25 + 0.75 * t), tip = V.add(c, V.add(V.mul(d, w), V.mul(o, size * (0.75 - 0.75 * t)))); out.push(tube(bez(c, V.add(c, V.add(V.mul(d, w * 0.8), V.mul(o, size * 0.35))), tip, 4), [size * 0.15, size * 0.42, size * 0.46, size * 0.30, size * 0.04], 6, GUM, { flat: 0.22, up: o, tendon: 0.45, ao: 0.35 + 0.5 * t })); }
	return out;
}
function head() {
	const parts = [skin(HEAD, 0.0125, true)];
	for (let i = 0; i < 10; i++) {   // (the wreath: dead roses, and thorns that have grown out of it, uneven)
		const a = i / 10 * Math.PI * 2 + 0.2, c = [Math.sin(a) * 0.140, 3.475 + 0.020 * Math.cos(a) + rnd() * 0.012, 0.005 + Math.cos(a) * 0.140];
		parts.push(...rose(c, V.norm([Math.sin(a), 0.75, Math.cos(a)]), 0.052 + rnd() * 0.018));
		const b = a + 0.31, l = 0.10 + rnd() * 0.15; parts.push(tube(bez([Math.sin(b) * 0.142, 3.485, 0.005 + Math.cos(b) * 0.142], [Math.sin(b) * 0.19, 3.50 + l * 0.35, Math.cos(b) * 0.19], [Math.sin(b + 0.35) * (0.155 + l * 0.35), 3.50 + l, Math.cos(b + 0.35) * (0.155 + l * 0.35)], 6), [0.010, 0.0095, 0.009, 0.008, 0.006, 0.004, 0.001], 5, DARK, { dark: 1, ao: 0.8 }));
	}
	parts.push(tube(Array.from({ length: 25 }, (_, i) => { const a = i / 24 * Math.PI * 2; return [Math.sin(a) * 0.138, 3.478 + 0.020 * Math.cos(a), 0.005 + Math.cos(a) * 0.138]; }), Array(25).fill(0.014), 6, DARK, { dark: 1, ao: 0.6 }));
	return join(parts, PIVOT.Head);
}
// The veil, laid over her: down each line round her it lies on whatever sticks out, and falls straight from there.
function drape(slack, long, folds) {
	const TOP = 3.612, under = [...HEAD.filter(s => !s.cut), ...CHEST], full = reach(under), face = reach(HEAD.concat(CHEST)), N = 60, rows = new Map();
	const col = a => {
		const k = Math.round(a * 1000); if (rows.has(k)) return rows.get(k);
		const c = []; let r = 0;
		for (let i = 0; i <= N; i++) { const y = TOP - i / N * 1.45, s = i ? full(a, y) : 0; r = Math.max(s + 0.010, r - slack * 1.45 / N); c.push([r, s]); }
		for (let i = N - 1; i >= 0; i--) if (TOP - i / N * 1.45 < 3.42) c[i][0] = Math.max(c[i][0], c[i + 1][0] - 1.5 * 1.45 / N);   // (from her head out to her shoulders, like a tent)
		rows.set(k, c); return c;
	};
	const f = (a, v) => {
		const y = TOP - Math.pow(v, 1.25) * long, i = Math.min((TOP - y) / 1.45 * N, N - 0.001), c = col(a), j = Math.floor(i), t = i - j, below = smooth((3.12 - y) / 0.5);
		const r = c[j][0] + (c[j + 1][0] - c[j][0]) * t + (0.10 * v * long * 0.6 + folds * Math.sin(a * 9 + 0.7) * 0.8 + folds * Math.sin(a * 17) * 0.4) * below, back = 0.5 - 0.5 * Math.cos(a);
		return [Math.sin(a) * r, y, -Math.cos(a) * (r + 0.10 * back * below * v * long)];
	};
	const light = p => { const a = Math.atan2(p[0], -p[2]), r = Math.hypot(p[0], p[2]); if (p[1] < 3.06 || p[1] > 3.45 || Math.abs(a) > 1.0) return p[1] < 3.06 ? 0.75 + 0.4 * (3.06 - p[1]) : 1; return 1 - 1.6 * smooth((r - face(a, p[1]) - 0.016) / 0.045); };
	return { f, light };
}
function veil() {
	const A = drape(0.10, 1.80, 0.05), B = drape(0.42, 0.90, 0.010), list = [];
	list.push(cloth((u, v) => B.f((u - 0.5) * 2 * (1.12 - 0.62 * smooth((v - 0.45) / 0.35)), v), 64, 60, { hang: (u, v) => clamp((v - 0.60) / 0.40, 0, 1) * 0.25, end: (u, v) => Math.max(0, (v - 0.66) / 0.34) * 0.85, thick: (u, v) => 0.08 * smooth((v - 0.55) / 0.1), dark: B.light }));      // (over her face, down on her chest)
	list.push(cloth((u, v) => A.f(Math.PI + (u - 0.5) * 2 * (Math.PI - 0.80 - 0.92 * smooth((v - 0.24) / 0.20)), v), 70, 44, { hang: (u, v) => clamp((v - 0.26) / 0.74, 0, 1), end: (u, v) => Math.max(0, (v - 0.62) / 0.38) * 0.85, thick: (u, v) => 0.12 + 0.2 * v, dark: A.light }));   // (down her back)
	return joinCloth(list, PIVOT.Head);
}
function chest() {   // (dark, under the lace; bones for buttons)
	const at = round(reach(CHEST)), parts = [skin(CHEST, 0.0195, true)];
	for (let i = 0; i < 11; i++) { const c = at(0, 2.42 + i * 0.056, 0.012); parts.push(tube([-1, -0.6, 0, 0.6, 1].map(t => V.add(c, [0, 0, t * 0.011])), [0.001, 0.011, 0.014, 0.011, 0.001], 7, BONE, { ao: 0.9 })); }
	return join(parts, PIVOT.Chest);
}
// The bones of her corset: pale strips down it, and the laces crossing over in front.
function boning(at, top, low, list) {
	for (let i = 0; i < 12; i++) { const c = (i + 0.5) / 12 * Math.PI * 2, y1 = top + 0.035 * Math.cos(c * 2) - 0.03 * (0.5 - 0.5 * Math.cos(c)); list.push(cloth((u, v) => at(c + (u - 0.5) * 0.10, y1 - v * (y1 - low), 0.020 + 0.008 * Math.sin(Math.PI * u)), 3, 16, { hang: () => 0, end: () => 0, thick: () => 1 })); }
	for (let y = low + 0.03; y < top - 0.06; y += 0.052) for (const q of [1, -1]) list.push(cloth((u, v) => at(q * (-0.22 + 0.44 * u), y + 0.045 * u + (v - 0.5) * 0.011, 0.024 + 0.004 * q), 6, 1, { hang: () => 0, end: () => 0, thick: () => 1 }));
}
function bodice() {   // (a high lace collar, a dark corset with its bones showing, a torn cape of lace over her shoulders in two layers)
	const at = round(reach(CHEST)), list = [];
	list.push(cloth((u, v) => at(u * Math.PI * 2, 3.085 - v * 0.72, 0.010 + (v < 0.06 ? 0.016 * (1 - v / 0.06) : 0)), 72, 40, { hang: () => 0, end: (u, v) => 0.22 * Math.max(0, 0.05 - v) * 20, thick: () => 0.12 }));
	boning(at, 2.80, 2.36, list);
	const wide = reach([...CHEST, S([0.27, 2.875, 0.02], null, [0.33, 2.60, 0.02], 0.075, 0.070, 0.060, DARK, { k: 0.05 })]);
	for (const [y0, long, o, n] of [[3.035, 0.52, 0.020, 13], [3.045, 0.30, 0.040, 11]]) list.push(cloth((u, v) => {
		const c = u * Math.PI * 2, y = y0 - Math.pow(v, 1.15) * long; let r = 0; for (let i = 0; i <= 8; i++) r = Math.max(r, wide(c, y - i * 0.045) - i * 0.045 * 1.25, wide(c, y + i * 0.03) - (y + i * 0.03 > 3.0 ? 1 : 0));
		r += o + (0.035 * v + 0.010) * Math.sin(c * n + o * 90) * v; return [Math.sin(c) * r, y, -Math.cos(c) * r];
	}, 110, 20, { hang: (u, v) => v * 0.22, end: (u, v) => Math.max(0, (v - 0.45) / 0.55) * 0.92, thick: (u, v) => 0.14 + 0.2 * v }));
	return joinCloth(list, PIVOT.Chest);
}
function belly() { return join([skin(BELLY, 0.0205, true)], PIVOT.Belly); }
function waist() {
	const at = round(reach(BELLY)), list = [cloth((u, v) => at(u * Math.PI * 2, 2.42 - v * 0.42, 0.010), 72, 22, { hang: () => 0, end: () => 0, thick: () => 0.12 })];
	boning(at, 2.44, 2.05, list);
	list.push(cloth((u, v) => at(u * Math.PI * 2, 2.10 - v * 0.075, 0.034), 56, 4, { hang: () => 0, end: () => 0, thick: () => 1 }));   // (a sash)
	return joinCloth(list, PIVOT.Belly);
}
function hips() { return join([skin([S([-0.10, 1.92, 0.01], null, [0.10, 1.92, 0.01], 0.130, 0.140, 0.130, DARK, { k: 0.05 }), S([0.08, 1.98, 0.02], null, [0.12, 1.80, 0.02], 0.105, 0.112, 0.085, DARK, { k: 0.05 })], 0.021, true)], PIVOT.Hips); }
function skirt() {   // (dark and whole inside, two layers of lace over it, open up the front where her legs come through, a train behind)
	const ring = (a, v, o, long, wide, folds, deep) => {
		const back = 0.5 - 0.5 * Math.cos(a), y = 2.07 - v * long * (1 + 0.08 * back), t = 0.35 * Math.sqrt(v) + 0.65 * v, f = (Math.sin(a * folds + o * 40) + 0.4 * Math.sin(a * folds * 2.3)) * deep * Math.pow(v, 0.7);
		return [Math.sin(a) * (0.165 + wide * t + f + o), y, -Math.cos(a) * (0.160 + wide * (0.72 + 0.65 * back) * t + f + o)];
	};
	const slit = (u, v, w, s) => Math.max(0, 1 - Math.min(u, 1 - u) / w) * s * v, list = [];
	list.push(cloth((u, v) => ring(0.24 + u * (Math.PI * 2 - 0.48), v, 0.0, 1.78, 0.46, 11, 0.05), 84, 30, { hang: (u, v) => Math.pow(v, 1.1), end: (u, v) => Math.max(0, (v - 0.62) / 0.38) * 0.8 + slit(u, v, 0.10, 0.4), thick: () => 1, dark: p => 0.10 + 0.10 * (2.1 - p[1]) }));
	list.push(cloth((u, v) => ring(0.20 + u * (Math.PI * 2 - 0.40), v, 0.022, 1.88, 0.50, 11, 0.055), 96, 34, { hang: (u, v) => Math.pow(v, 1.1), end: (u, v) => Math.max(0, (v - 0.58) / 0.42) * 0.8 + slit(u, v, 0.10, 0.5), thick: (u, v) => 0.10 + 0.28 * v, dark: p => 0.45 + 0.4 * (2.1 - p[1]) }));
	list.push(cloth((u, v) => ring(0.42 + u * (Math.PI * 2 - 0.84), v, 0.050, 1.02, 0.36, 9, 0.045), 84, 20, { hang: (u, v) => Math.pow(v, 1.1) * 0.58, end: (u, v) => Math.max(0, (v - 0.55) / 0.45) * 0.85 + slit(u, v, 0.12, 0.5), thick: () => 0.30, dark: p => 0.6 + 0.5 * (2.1 - p[1]) }));
	return joinCloth(list, PIVOT.Hips);
}
const ARM = [S([0, 0.03, 0], [0.01, -LEN.arm * 0.35, 0.0], [0, -LEN.arm, 0], 0.060, 0.056, 0.048, DARK, { k: 0.04 }), S([0.008, 0.01, 0], [0.018, -0.07, 0], [0.008, -LEN.arm * 0.35, 0], 0.050, 0.054, 0.040, DARK, { k: 0.05 }), ball([0, -LEN.arm, 0.008], 0.056, DARK, { k: 0.03 })];
const FOREARM = [S([0, 0.0, 0], [0, -LEN.forearm * 0.3, 0.0], [0, -LEN.forearm * 0.72, 0], 0.054, 0.056, 0.044, DARK, { k: 0.03 })];
function arm() { return join([skin(ARM, 0.0175)]); }
function sleeve() { const at = round(reach(ARM, false)); return joinCloth([cloth((u, v) => at(u * Math.PI * 2, 0.068 - v * (LEN.arm + 0.075), 0.009 + 0.006 * Math.sin(v * 40)), 30, 34, { hang: () => 0, end: () => 0, thick: () => 0.22 }), cloth((u, v) => { const a = u * Math.PI * 2; return at(a, 0.045 - v * 0.24, 0.012 + 0.022 * Math.sin(Math.PI * Math.min(v * 1.25, 1)) + 0.014 * Math.sin(a * 8) * v); }, 40, 9, { hang: (u, v) => v * 0.15, end: (u, v) => Math.max(0, (v - 0.55) / 0.45) * 0.7, thick: () => 0.34 })]); }
function forearm() {
	const L = LEN.forearm;
	return join([skin(FOREARM, 0.0165), skin([S([0, -L * 0.60, 0], null, [0, -L, 0], 0.040, 0.034, 0.036, MEAT, { k: 0.012 }), S([0.014, -L * 0.62, -0.022], null, [0.014, -L * 0.98, -0.022], 0.012, 0.012, 0.012, MEAT, { k: 0.012 }), S([-0.016, -L * 0.62, -0.018], null, [-0.014, -L * 0.98, -0.020], 0.011, 0.011, 0.011, MEAT, { k: 0.012 })], 0.0125)]);
}
function cuff() {   // (the lower sleeve, and its end: a bell of lace)
	const L = LEN.forearm, at = round(reach(FOREARM, false));
	return joinCloth([cloth((u, v) => at(u * Math.PI * 2, 0.056 - v * (L * 0.62 + 0.036), 0.009), 28, 24, { hang: () => 0, end: () => 0, thick: () => 0.22 }),
		cloth((u, v) => { const a = u * Math.PI * 2, r = 0.062 + 0.105 * v * v + 0.016 * Math.sin(a * 7) * v; return [Math.sin(a) * r, -L * 0.52 - v * 0.34 - 0.14 * v * Math.max(0, Math.cos(a)), Math.cos(a) * r]; }, 44, 14, { hang: (u, v) => v * 0.35, end: (u, v) => Math.max(0, (v - 0.5) / 0.5) * 0.8, thick: () => 0.32 })]);
}
function finger(s, a, m, b, r) { s.push(S(a, null, m, r * 1.05, r, r, MEAT, { k: 0.010 }), S(m, null, b, r, r * 0.95, r * 0.7, MEAT, { k: 0.010 }), ball(m, r * 1.18, MEAT, { k: 0.010 })); }
function handL() {   // (origin: her wrist; hand along -Y as in the arm, the spike's root under its ring finger; long fingers bent back out of its way)
	const s = [S([0, 0.03, 0], null, [0, -0.13, -0.005], 0.036, 0.050, 0.052, MEAT, { k: 0.025 })];
	finger(s, [-0.055, -0.13, 0.0], [-0.080, -0.225, -0.065], [-0.070, -0.215, -0.150], 0.0165);
	finger(s, [-0.020, -0.145, 0.0], [-0.030, -0.255, -0.070], [-0.030, -0.235, -0.165], 0.0170);
	finger(s, [0.055, -0.12, 0.0], [0.088, -0.200, -0.055], [0.085, -0.190, -0.125], 0.0145);
	finger(s, [-0.045, -0.04, -0.02], [-0.095, -0.105, -0.070], [-0.075, -0.170, -0.115], 0.0170);
	return join([skin(s, 0.0110), ...[[-0.070, -0.215, -0.150], [-0.030, -0.235, -0.165], [0.085, -0.190, -0.125], [-0.075, -0.170, -0.115]].map(p => spike(p, V.norm([0, 0.10, -1]), 0.055, 0.010, [0, 0, 0], 5, { n: 3 }))]);
}
// Her ring finger: a bone lance with a twist in it, a long groove, 1.5 m past her hand; the ring at its root. From her wrist, out along -Z.
function spikeMesh() {
	const long = 1.62, f = p => {
		const z = -p[2] - 0.08, t = clamp(z / long, 0, 1), c = [0.010 * Math.sin(t * 5.0) + 0.012 * t, 0.030 * Math.sin(t * 3.1) - 0.010];
		const x = p[0] - c[0], y = p[1] - c[1], a = t * 5.5, u = x * Math.cos(a) + y * Math.sin(a), v = -x * Math.sin(a) + y * Math.cos(a);
		const r = (0.060 - 0.022 * Math.pow(t, 0.6)) * Math.pow(1 - t, 0.42) + 0.0015 + 0.013 * Math.exp(-Math.pow((t - 0.17) / 0.022, 2)) + 0.007 * Math.exp(-Math.pow((t - 0.36) / 0.022, 2));
		const d = Math.max(Math.hypot(u, v * 1.45) - r, -z, z - long);
		return Math.max(d, -(Math.hypot(u - r * 0.2, v - r * 0.95) - r * 0.42)) - 0.0015 * noise(p[0] * 60, p[1] * 60, p[2] * 14);
	};
	return solid(f, [-0.11, -0.11, -1.74], [0.11, 0.11, -0.05], 0.0125, p => clamp((-p[2] - 0.5) / 0.6, 0, 1) * (0.4 + 0.6 * noise(p[0] * 9, p[1] * 9, p[2] * 7)));
}
function ring() { return solid(p => Math.hypot(Math.hypot(p[0], p[1]) - 0.074, p[2] * 0.7) - 0.017, [-0.105, -0.105, -0.04], [0.105, 0.105, 0.04], 0.0085); }
function handR() {   // (hanging open, long)
	const s = [S([0, 0.03, 0], null, [0, -0.13, -0.005], 0.036, 0.048, 0.050, MEAT, { k: 0.025 })];
	finger(s, [-0.050, -0.13, 0], [-0.068, -0.235, -0.020], [-0.066, -0.325, -0.055], 0.0160);
	finger(s, [-0.018, -0.145, 0], [-0.024, -0.265, -0.022], [-0.022, -0.365, -0.062], 0.0165);
	finger(s, [0.018, -0.145, 0], [0.022, -0.255, -0.022], [0.022, -0.350, -0.060], 0.0160);
	finger(s, [0.050, -0.13, 0], [0.064, -0.215, -0.018], [0.064, -0.290, -0.046], 0.0145);
	finger(s, [-0.045, -0.04, -0.02], [-0.088, -0.120, -0.060], [-0.080, -0.195, -0.085], 0.0170);
	return join([skin(s, 0.0110), ...[[-0.066, -0.325, -0.055], [-0.022, -0.365, -0.062], [0.022, -0.350, -0.060], [0.064, -0.290, -0.046], [-0.080, -0.195, -0.085]].map(p => spike(p, V.norm([0, -1, -0.45]), 0.055, 0.010, [0, 0, 0], 5, { n: 3 }))]);
}
function hisHand() {   // (his left hand, closed round her wrist, big; two bones and a rag of his sleeve where it was cut. Origin: her wrist, along her arm)
	const s = [
		S([-0.075, 0.05, 0.075], null, [-0.115, 0.07, -0.02], 0.055, 0.070, 0.060, MEAT, { k: 0.03 }),                                 // (its palm)
		S([-0.095, 0.075, 0.055], null, [-0.200, 0.155, 0.150], 0.060, 0.055, 0.056, MEAT, { k: 0.03 }),                               // (its wrist, going off from her arm)
		S([-0.205, 0.160, 0.155], null, [-0.275, 0.215, 0.215], 0.021, 0.018, 0.019, BONE, { k: 0.008 }), S([-0.180, 0.185, 0.150], null, [-0.225, 0.240, 0.200], 0.018, 0.016, 0.017, BONE, { k: 0.008 }),
	];
	for (let i = 0; i < 4; i++) { const y = 0.130 - i * 0.046; s.push(S([-0.105, y, -0.035], [-0.062, y - 0.010, -0.082], [0.020, y - 0.016, -0.072], 0.027, 0.028, 0.025, MEAT, { k: 0.010 }), S([0.020, y - 0.016, -0.072], [0.068, y - 0.018, -0.040], [0.066, y - 0.016, 0.022], 0.025, 0.026, 0.021, MEAT, { k: 0.010 })); }
	s.push(S([-0.075, 0.02, 0.080], [-0.010, 0.000, 0.090], [0.055, 0.015, 0.060], 0.030, 0.032, 0.024, MEAT, { k: 0.012 }));
	const rag = cloth((u, v) => { const a = u * Math.PI * 2, d = V.norm([-0.66, 0.50, 0.56]), x = V.norm(V.cross(d, [0, 0, 1])), y = V.cross(d, x), r = 0.068 + 0.014 * v, c = V.add([-0.135, 0.105, 0.09], V.mul(d, v * 0.13)); return V.add(c, V.add(V.mul(x, Math.sin(a) * r), V.mul(y, Math.cos(a) * r))); }, 16, 5, { end: (u, v) => v * 0.6, hang: () => 0 });
	return { hand: join([skin(s, 0.0125)]), rag: Object.assign(rag, { plain: true }) };
}
function thigh() { const L = LEN.thigh, s = [S([0, 0.04, 0], [0.01, -L * 0.35, -0.01], [0, -L, 0], 0.105, 0.088, 0.060, DARK, { k: 0.04 }), ball([0, -L, -0.022], 0.056, MEAT, { k: 0.03 })]; return join([skin(s, 0.0195)]); }
function shin() { const L = LEN.shin, s = [S([0, 0.0, 0], [0, -L * 0.28, 0.018], [0, -L, 0], 0.058, 0.062, 0.036, MEAT, { k: 0.03 }), S([0, -0.02, -0.035], null, [0, -L * 0.95, -0.020], 0.022, 0.018, 0.018, MEAT, { k: 0.02 })]; return join([skin(s, 0.0165)]); }
function foot() {   // (bare; origin: her ankle, 0.12 over the floor)
	const s = [S([0, 0.02, 0.01], [0, -0.020, -0.07], [0, -0.080, -0.190], 0.036, 0.045, 0.034, MEAT, { k: 0.03 }), ball([0, -0.070, 0.045], 0.044, MEAT, { k: 0.03 })];
	for (let i = 0; i < 5; i++) { const x = (i - 2) * 0.024; s.push(S([x, -0.082, -0.185], null, [x * 1.35, -0.098, -0.275 + Math.abs(i - 1) * 0.013], 0.016, 0.015, 0.013, MEAT, { k: 0.008 })); }
	return join([skin(s, 0.0125)]);
}

exports.PIVOT = PIVOT; exports.LEN = LEN; exports.SHOULDER = SHOULDER;
exports.build = () => {
	const his = hisHand(), o = { hips: hips(), belly: belly(), bodice: bodice(), waist: waist(), sleeve_r: sleeve(), chest: chest(), head: head(), veil: veil(), skirt: skirt(), arm_r: arm(), forearm_r: forearm(), cuff_r: cuff(), fist_r: handR(), fist_l: handL(), spike: spikeMesh(), ring: ring(), his_hand: his.hand, his_sleeve: his.rag };
	o.arm_l = flipX(arm()); o.sleeve_l = Object.assign(flipX(sleeve()), { plain: true }); o.forearm_l = flipX(forearm()); o.cuff_l = Object.assign(flipX(cuff()), { plain: true });
	for (const [k, m] of Object.entries({ thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = flipX(m); }
	return o;
};
