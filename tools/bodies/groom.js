// The groom of the VOW: a broad man in the coat he was married in, dead so long that it has grown into him; he is tallow now,
// and has run. 3.2 m. His left arm ends under the elbow (his hand is still on her wrist: bride.js). In his right the clapper
// of their wedding bell, on its chain. Trunk pieces where they are when he stands; limbs hang down from their joints; the
// clapper reaches out along -Z from his fist.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, flipX, rnd } = require('./sculpt.js');
const { solid, clamp, noise } = require('./solid.js');
const { S, reach, run, cloth, plate, joinCloth, smooth } = require('./wedding.js');
const flipS = s => ({ ...s, pts: s.pts.map(p => [-p[0], p[1], p[2]]), lo: [-s.hi[0], s.lo[1], s.lo[2]], hi: [-s.lo[0], s.hi[1], s.hi[2]], out: s.out && [-s.out[0], s.out[1], s.out[2]] });

const PIVOT = { Hips: [0, 1.50, 0], Belly: [0, 1.62, 0.01], Chest: [0, 2.02, 0.02], Head: [0, 2.62, -0.06] };
const LEN = { arm: 0.76, forearm: 0.74, thigh: 0.72, shin: 0.68 };
const SHOULDER = [0.56, 2.48, 0.02];

// ---- what he's built from: a barrel of a man, his head sunk between his shoulders
const CHEST = [
	S([0.10, 1.98, 0.03], [0.13, 2.26, 0.05], [0.08, 2.52, 0.04], 0.30, 0.33, 0.24, DARK, { k: 0.10 }),
	S([0.10, 2.56, 0.05], [0.36, 2.60, 0.04], [0.58, 2.49, 0.02], 0.140, 0.140, 0.150, DARK, { k: 0.09 }),
	S([0.10, 2.12, 0.20], [0.16, 2.44, 0.20], [0.30, 2.56, 0.08], 0.17, 0.20, 0.15, DARK, { k: 0.10 }),      // (his back, bowed)
	S([0, 2.50, -0.02], null, [0, 2.68, -0.05], 0.175, 0.150, 0.140, DARK, { k: 0.06 }),
];
const BELLY = [S([0.07, 1.58, 0.01], [0.09, 1.80, 0.0], [0.09, 2.06, 0.03], 0.27, 0.315, 0.30, DARK, { k: 0.09 })];
const HEAD = [
	S([0, 2.92, 0.00], [0, 3.02, -0.04], [0, 2.95, -0.14], 0.130, 0.158, 0.120, MEAT, { k: 0.05 }),
	S([0, 2.88, -0.13], null, [0, 2.70, -0.19], 0.112, 0.105, 0.085, MEAT, { k: 0.05 }),
	S([0.015, 2.975, -0.255], [0.075, 2.990, -0.240], [0.135, 2.93, -0.15], 0.030, 0.038, 0.032, MEAT, { k: 0.028 }),     // (brow, heavy)
	S([0.055, 2.835, -0.245], [0.112, 2.835, -0.205], [0.145, 2.86, -0.08], 0.028, 0.036, 0.032, MEAT, { k: 0.028 }),     // (cheekbone)
	S([0, 2.92, -0.268], null, [0, 2.84, -0.298], 0.018, 0.025, 0.021, MEAT, { k: 0.02 }),
	S([0.128, 2.83, -0.05], [0.135, 2.70, -0.09], [0.085, 2.605, -0.17], 0.042, 0.050, 0.044, MEAT, { k: 0.035 }),        // (jaw)
	S([0.09, 2.605, -0.16], null, [0, 2.590, -0.235], 0.042, 0.050, 0.050, MEAT, { k: 0.03 }),
	S([0, 2.52, -0.01], null, [0, 2.82, -0.05], 0.145, 0.130, 0.13, MEAT, { k: 0.06 }),
];

function head() {   // (a skull under wax that ran down from the top of it: one eye left open, the mouth strung shut)
	const holes = [hole([0.070, 2.905, -0.205], [0.074, 2.898, -0.36], 0.042, 0.046, 0.022), ...[-0.050, 0, 0.050].map(x => hole([x, 2.728 - Math.abs(x) * 0.55, -0.165], [x * 1.1, 2.705 - Math.abs(x) * 0.7, -0.40], 0.036, 0.042, 0.020))];
	const both_ = HEAD.flatMap(s => [s, flipS(s)]), all = [...both_, ...holes], over = both_;
	const w = [];
	const R = (x, y, z, l, r, o) => w.push(...run(over, [x, y, z], l, r, { mirror: false, k: 0.030, hang: 2, ...o }));
	w.push(S([-0.03, 3.09, -0.07], [-0.10, 3.02, -0.185], [-0.105, 2.88, -0.235], 0.080, 0.072, 0.042, MEAT, { k: 0.06 }), S([-0.045, 3.03, -0.20], [-0.062, 2.95, -0.250], [-0.056, 2.87, -0.262], 0.040, 0.034, 0.030, MEAT, { k: 0.05 }));   // (thick, over his right eye)
	for (const [x, z, l, r] of [[-0.03, -0.20, 0.52, 0.024], [-0.075, -0.20, 0.60, 0.028], [-0.120, -0.14, 0.52, 0.026], [-0.150, -0.06, 0.46, 0.024], [-0.150, 0.03, 0.44, 0.024], [0.030, -0.20, 0.30, 0.017], [0.150, -0.08, 0.44, 0.020], [0.160, 0.00, 0.50, 0.024], [0.12, 0.09, 0.44, 0.024], [0.04, 0.13, 0.46, 0.026], [-0.06, 0.13, 0.42, 0.024], [-0.12, 0.10, 0.50, 0.024]]) R(x * 0.7, 3.12, -0.04 + (z + 0.04) * 0.7, l, r, { way: [x * 4, 0, (z + 0.04) * 4] });
	const strings = [];   // (strings of it over his mouth)
	for (const [x, y0, y1, z, r] of [[-0.088, 2.76, 2.61, -0.262, 0.012], [-0.062, 2.785, 2.60, -0.282, 0.0085], [-0.030, 2.79, 2.60, -0.300, 0.0095], [0.006, 2.785, 2.61, -0.303, 0.0075], [0.036, 2.785, 2.605, -0.292, 0.0095], [0.066, 2.775, 2.61, -0.278, 0.0065]]) strings.push(S([x, y0, z], [x * 1.05, (y0 + y1) / 2, z + 0.004], [x, y1, z + 0.006], r * 1.8, r * 0.7, r * 1.9, MEAT, { k: 0.018 }));
	const parts = [skin([...all, ...w], 0.0125), skin(strings, 0.0070)];
	for (let i = 0; i < 11; i++) {   // (what hair he had, stuck to him)
		const a = (i / 10 - 0.5) * 2.7 + 0.25, x = Math.sin(a), z = Math.cos(a);
		parts.push(tube(bez([x * 0.06, 3.145, -0.03 + z * 0.03], [x * 0.175, 3.12, -0.03 + z * 0.18], [x * 0.19, 2.74 - rnd() * 0.14, -0.02 + z * 0.205], 6), [0.010, 0.013, 0.013, 0.011, 0.009, 0.006, 0.002], 5, DARK, { dark: 1, ao: 0.7, flat: 0.4 }));
	}
	parts.push(tube([-1, -0.7, 0, 0.7, 1].map(t => [0.071, 2.902, -0.232 + t * 0.022]), [0.002, 0.016, 0.022, 0.016, 0.002], 10, BONE, { ao: 1 }));   // (the eye that's left, deep in)
	return join(parts, PIVOT.Head);
}
function chest() {
	const r = reach(CHEST), at = (a, y, o = 0) => { const d = r(a, y) + o; return [Math.sin(a) * d, y, -Math.cos(a) * d]; };
	const parts = [skin(CHEST, 0.024, true)];
	parts.push(plate((u, v) => { const a = (u - 0.5) * 1.1 * (0.75 + 0.25 * v); return at(a, 2.66 - v * 0.70, 0.012); }, 14, 16, 0.03, GUM));   // (his shirt)
	for (const q of [1, -1]) {
		parts.push(plate((u, v) => { const y = 2.60 - v * 0.62, e = 0.44 - 0.36 * smooth(v); return at(q * (e + u * (1.9 - e)), y, 0.030 + 0.010 * Math.sin(v * 9 + u * 5) * v); }, 20, 18, 0.05, DARK));   // (the coat's front, over it)
		parts.push(plate((u, v) => { const y = 2.66 - v * 0.62, e = 0.40 - 0.33 * smooth(v), w = 0.52 * Math.sin(Math.PI * (0.10 + 0.86 * (1 - v))) + (v < 0.30 ? 0.10 : 0); return at(q * (e + u * w), y - 0.05 * u * (v < 0.30 ? 1 : 0), 0.048 + 0.030 * Math.sin(Math.PI * (0.25 + 0.6 * u))); }, 8, 20, 0.022, DARK));   // (lapels)
	}
	parts.push(plate((u, v) => { const a = 0.62 + u * (Math.PI * 2 - 1.24), back = 0.5 - 0.5 * Math.cos(a), R0 = 0.215 + 0.055 * v; return [Math.sin(a) * R0, 2.60 + v * (0.12 + 0.14 * back) + 0.02 * back, -0.045 - Math.cos(a) * (R0 * 1.02) + 0.03 * v * back]; }, 26, 6, 0.026, DARK));   // (its collar, standing up)
	const under = CHEST.flatMap(s => [s, flipS(s)]), w = [];
	const R = (x, z, l, r, o) => w.push(...run(under, [x, 2.78, z], l, r, { mirror: false, k: 0.030, way: [x * 3, 0, z * 4], hang: 2, ...o }));
	w.push(S([-0.10, 2.70, 0.0], [-0.34, 2.725, 0.03], [-0.60, 2.60, 0.02], 0.090, 0.095, 0.105, MEAT, { k: 0.06 }), S([0.10, 2.70, 0.0], [0.26, 2.705, 0.03], [0.40, 2.66, 0.03], 0.085, 0.075, 0.055, MEAT, { k: 0.06 }), S([-0.20, 2.68, 0.12], null, [0.16, 2.68, 0.12], 0.09, 0.10, 0.08, MEAT, { k: 0.06 }));   // (what ran off his head lies on his shoulders)
	for (const [x, z, l, r] of [[-0.14, -0.17, 0.62, 0.032], [-0.22, -0.16, 0.44, 0.030], [-0.30, -0.13, 0.56, 0.034], [-0.38, -0.12, 0.36, 0.030], [-0.46, -0.11, 0.50, 0.032], [-0.55, -0.09, 0.34, 0.030], [0.16, -0.16, 0.36, 0.028], [0.24, -0.14, 0.48, 0.028], [0.33, -0.10, 0.28, 0.026], [-0.62, 0.05, 0.40, 0.032], [-0.50, 0.14, 0.44, 0.032], [-0.38, 0.19, 0.62, 0.034], [-0.26, 0.22, 0.44, 0.032], [-0.12, 0.24, 0.70, 0.034], [0.02, 0.24, 0.42, 0.030], [0.14, 0.23, 0.56, 0.032], [0.28, 0.19, 0.36, 0.028]]) R(x, z, l, r);
	w.push(...run(under, [-0.05, 2.62, -0.30], 0.50, 0.026, { mirror: false }), ...run(under, [0.05, 2.62, -0.30], 0.30, 0.022, { mirror: false }));
	const wax = skin(w, 0.0165); wax.P = wax.P.map(p => { const d = Math.hypot(p[0], p[2]), k = 1 + 0.050 * smooth((2.68 - p[1]) / 0.16) * smooth((2.3 - Math.abs(Math.atan2(p[0], -p[2]))) / 0.5) / Math.max(d, 0.1); return [p[0] * k, p[1], p[2] * k]; });   // (out over the coat's front)
	parts.push(wax);
	for (let i = 0; i < 3; i++) parts.push(tube([at(0.02, 2.08 + i * 0.12, 0.012), at(0.02, 2.08 + i * 0.12, 0.034)], [0.016, 0.012], 8, BONE, { ao: 0.9 }));   // (studs)
	const c = at(0.62, 2.40, 0.10); for (let k = 0; k < 11; k++) { const b = k * 2.4, l = 0.030 + 0.030 * (k / 11), o = V.norm([Math.cos(b), Math.sin(b), -0.9 + 0.06 * k]); parts.push(tube(bez(c, V.add(c, V.add(V.mul(o, l), [0, 0, -0.012])), V.add(c, V.mul(o, l * 1.5)), 4), [0.008, 0.022, 0.026, 0.018, 0.003], 6, GUM, { flat: 0.3, tendon: 0.45, ao: 0.5 + 0.045 * k })); }   // (the flower in his coat)
	return join(parts, PIVOT.Chest);
}
function belly() {
	const r = reach(BELLY), at = (a, y, o = 0) => { const d = r(a, y) + o; return [Math.sin(a) * d, y, -Math.cos(a) * d]; };
	const parts = [skin(BELLY, 0.026, true)];
	for (let i = 0; i < 4; i++) parts.push(plate((u, v) => at((u - 0.5) * 2.0, 1.90 - i * 0.075 - v * 0.095, 0.040 - 0.018 * v), 16, 3, 0.02, GUM));   // (a sash, pleated)
	for (const q of [1, -1]) parts.push(plate((u, v) => { const y = 2.12 - v * 0.52, e = 0.10 + 0.22 * smooth(v); return at(q * (e + u * (2.0 - e)), y, 0.050 + 0.012 * v); }, 18, 10, 0.05, DARK));
	return join(parts, PIVOT.Belly);
}
function hips() { return join([skin([S([0.06, 1.50, 0.01], null, [0.16, 1.48, 0.01], 0.20, 0.21, 0.20, DARK, { k: 0.06 }), S([0.10, 1.60, 0.10], null, [0.17, 1.38, 0.08], 0.14, 0.16, 0.12, DARK, { k: 0.06 })], 0.026, true)], PIVOT.Hips); }
function tails() {   // (the skirts of the coat, down over his knees: open in front, slit behind, two layers, torn)
	const at = (a, v, o, long, folds) => { const y = 1.84 - v * long, t = Math.pow(v, 0.8), f = 0.045 * Math.sin(a * folds + 0.6) * t; return [Math.sin(a) * (0.385 + 0.17 * t + f + o), y, 0.02 - Math.cos(a) * (0.355 + 0.20 * t + f + o)]; };
	const list = [], dark = p => clamp(0.35 + 0.7 * (1.84 - p[1]), 0.35, 1);
	for (const q of [1, -1]) {
		list.push(cloth((u, v) => at(q * (0.10 + 0.22 * v * v + u * (Math.PI - 0.14 - 0.24 * v * v)), v, 0.0, 1.22 + 0.12 * u, 7), 34, 26, { hang: (u, v) => Math.pow(v, 1.2) * 0.75, end: (u, v) => Math.max(0, (v - 0.62) / 0.38) * 0.85, dark }));
		list.push(cloth((u, v) => at(q * (0.30 + u * 2.45), v, 0.030, 0.62, 6), 28, 14, { hang: (u, v) => v * 0.35, end: (u, v) => Math.max(0, (v - 0.55) / 0.45) * 0.8, dark }));
	}
	return joinCloth(list, PIVOT.Hips);
}
function sleeveAt(L, r0, r1, cut) {   // (a wide sleeve: creases at the bend)
	const s = [S([0, 0.03, 0], [0.01, -L * 0.4, 0.005], [0, -L * cut, 0], r0, (r0 + r1) * 0.52, r1, DARK, { k: 0.05 })];
	return s;
}
function arm() { const L = LEN.arm, s = [...sleeveAt(L, 0.165, 0.135, 1), S([0.03, 0.08, 0], [0.10, -0.06, 0], [0.05, -L * 0.45, 0], 0.11, 0.125, 0.08, DARK, { k: 0.06 }), ...[0.60, 0.74, 0.90].map(t => S([-0.11, -L * t, -0.06], [0, -L * t - 0.035, -0.135], [0.12, -L * t - 0.01, -0.05], 0.018, 0.028, 0.018, DARK, { k: 0.025 }))]; return join([skin(s, 0.0235)]); }
function forearm() {
	const L = LEN.forearm, s = [...sleeveAt(L, 0.140, 0.120, 0.80)];
	const parts = [skin(s, 0.0225), plate((u, v) => { const a = u * Math.PI * 2, r = 0.140 + 0.016 * v; return [Math.sin(a) * r, -L * 0.62 - v * 0.16, Math.cos(a) * r]; }, 22, 4, 0.025, DARK, { round: true }), plate((u, v) => { const a = u * Math.PI * 2, r = 0.098 + 0.010 * v; return [Math.sin(a) * r, -L * 0.78 - v * 0.10, Math.cos(a) * r]; }, 18, 3, 0.015, GUM, { round: true }), skin([S([0, -L * 0.74, 0], null, [0, -L * 1.0, 0], 0.074, 0.068, 0.066, MEAT, { k: 0.02 })], 0.017)];
	for (let i = 0; i < 6; i++) parts.push(...wrap(-0.14 - i * 0.055, 0.150 - 0.002 * i, i));   // (the chain, round and round his sleeve)
	return join(parts);
}
// One turn of chain round an arm, links standing and lying by turns.
function wrap(y, r, k) {
	const out = [], n = 11;
	for (let i = 0; i < n; i++) {
		const a = (i / n + k * 0.13) * Math.PI * 2, c = [Math.sin(a) * r, y + (i / n) * 0.055, Math.cos(a) * r], t = [Math.cos(a), 0.12, -Math.sin(a)], u = i % 2 ? [Math.sin(a), 0, Math.cos(a)] : [0, 1, 0];
		out.push(link(c, V.norm(t), u, 0.044, 0.024, 0.0085));
	}
	return out;
}
function link(c, t, u, l, w, r) {   // (one link: an oval ring along t, flat in t and u)
	return tube(Array.from({ length: 11 }, (_, k) => { const a = k / 10 * Math.PI * 2; return V.add(c, V.add(V.mul(t, Math.cos(a) * l), V.mul(u, Math.sin(a) * w))); }), Array(11).fill(r), 5, DARK, { dark: 1, ao: 0.85, up: V.cross(t, u) });
}
const drop = (x, z, y0, y1, r) => [S([x, y0, z], [x * 1.1, (y0 + y1) / 2, z * 1.05], [x, y1, z], r * 0.8, r * 0.75, r * 1.2, MEAT, { k: 0.02 })];
function stump() {   // (his left forearm: a sleeve in rags, and two bones that somebody cut through)
	const s = [
		S([0, 0.02, 0], [0, -0.14, 0.0], [0, -0.30, 0], 0.140, 0.130, 0.112, DARK, { k: 0.04 }),
		S([0, -0.26, 0], null, [0, -0.42, 0], 0.096, 0.090, 0.074, MEAT, { k: 0.015 }),
		S([0.040, -0.36, 0], null, [0.046, -0.555, -0.008], 0.031, 0.025, 0.028, BONE, { k: 0.008 }),
		S([-0.040, -0.36, 0.01], null, [-0.044, -0.500, 0.010], 0.028, 0.023, 0.025, BONE, { k: 0.008 }),
		...drop(0.055, -0.055, -0.36, -0.56, 0.018), ...drop(-0.03, -0.075, -0.36, -0.64, 0.017), ...drop(-0.065, 0.045, -0.36, -0.53, 0.018), ...drop(0.02, 0.075, -0.36, -0.50, 0.016), ...drop(0.0, -0.02, -0.40, -0.60, 0.014),
	];
	const rags = cloth((u, v) => { const a = u * Math.PI * 2, r = 0.136 + 0.02 * v + 0.012 * Math.sin(a * 5) * v; return [Math.sin(a) * r, -0.24 - v * 0.27, Math.cos(a) * r]; }, 26, 8, { end: (u, v) => v * 0.95, hang: () => 0 });
	return { flesh: join([skin(s, 0.0155)]), rags };
}
function fist() {   // (origin: its wrist; closed round something that runs along X)
	const s = [S([0, 0.03, 0], null, [0, -0.11, 0], 0.062, 0.078, 0.078, MEAT, { k: 0.03 })];
	for (let i = 0; i < 4; i++) {
		const x = (i - 1.5) * 0.052;
		s.push(S([x, -0.085, -0.055], [x, -0.140, -0.110], [x, -0.205, -0.045], 0.032, 0.036, 0.030, MEAT, { k: 0.012 }), S([x, -0.205, -0.045], [x, -0.225, 0.01], [x, -0.170, 0.055], 0.030, 0.030, 0.024, MEAT, { k: 0.012 }), ball([x, -0.128, -0.092], 0.033, MEAT, { k: 0.012 }));
	}
	s.push(S([0.08, -0.06, 0.03], [0.112, -0.14, 0.045], [0.02, -0.185, 0.080], 0.034, 0.037, 0.027, MEAT, { k: 0.014 }));
	return join([skin(s, 0.0145)]);
}
function thigh() {
	const L = LEN.thigh, s = [S([0, 0.04, 0], [0.02, -L * 0.4, -0.01], [0, -L, 0], 0.165, 0.158, 0.120, DARK, { k: 0.05 }), ...[0.80, 0.92].map(t => S([-0.08, -L * t, -0.05], [0, -L * t - 0.03, -0.11], [0.08, -L * t, -0.05], 0.014, 0.022, 0.014, DARK, { k: 0.02 }))];
	return join([skin(s, 0.0235)]);
}
function shin() {
	const L = LEN.shin, s = [S([0, 0.01, 0], [0, -L * 0.3, 0.025], [0, -L * 0.96, 0.0], 0.120, 0.122, 0.112, DARK, { k: 0.04 }), ...[0.10, 0.80, 0.90].map(t => S([-0.07, -L * t, -0.05], [0, -L * t - 0.03, -0.10], [0.07, -L * t, -0.05], 0.014, 0.022, 0.014, DARK, { k: 0.02 }))];
	return join([skin(s, 0.0225)]);
}
function foot() {   // (origin: his ankle, 0.12 over the floor: a dress shoe, wax grown over its toe)
	const s = [
		S([0, 0.03, 0.02], null, [0, -0.05, 0.05], 0.070, 0.072, 0.066, DARK, { k: 0.04 }),
		S([0, -0.045, 0.03], [0, -0.040, -0.12], [0, -0.082, -0.300], 0.066, 0.070, 0.042, DARK, { k: 0.04 }),
		S([0.0, -0.068, 0.07], null, [0, -0.090, 0.075], 0.048, 0.050, 0.046, DARK, { k: 0.02 }),
	];
	return join([skin(s, 0.0165)]);
}
// The clapper of a bell: an eye at the top, a square shank swelling to a ball, a short tail past it. From his fist, out along -Z.
const BALL = -1.52;
function clapper() {
	const f = p => {
		const z = -p[2], r = Math.hypot(p[0], p[1]);
		const t = clamp((z - 0.12) / 1.25, 0, 1), wide = 0.034 + 0.030 * t * t, sq = Math.max(Math.abs(p[0]), Math.abs(p[1])), shank = Math.max(sq * 0.55 + r * 0.45 - wide, 0.12 - z, z - 1.42);
		const b = Math.hypot(p[0] / 1.0, p[1] / 1.0, (p[2] - BALL) / 1.12) - 0.235 - 0.010 * (noise(p[0] * 14 + 3, p[1] * 14, p[2] * 14) - 0.5);
		const band = Math.max(Math.hypot(p[0], p[1]) - 0.248, Math.abs(p[2] - BALL) - 0.030);
		const tail = Math.max(r - (0.075 - 0.16 * clamp(z - 1.74, 0, 0.30)), 1.60 - z, z - 2.02);
		const eye = Math.max(Math.hypot(Math.hypot(p[1], p[2] + 0.055) - 0.062, p[0]) - 0.022);
		const k = 0.05, mix = (a, c) => { const h = Math.max(k - Math.abs(a - c), 0) / k; return Math.min(a, c) - h * h * k * 0.25; };
		return mix(mix(mix(shank, b), tail), eye) < band ? mix(mix(mix(shank, b), tail), eye) : band;
	};
	const hot = p => clamp((-p[2] - 0.9) / 0.5, 0, 1) * (0.35 + 0.65 * noise(p[0] * 9, p[1] * 9, p[2] * 9));
	return solid(f, [-0.27, -0.27, -2.05], [0.27, 0.27, 0.03], 0.0185, hot);
}
function chainLink() { return solid(p => { const z = clamp(p[2], -0.036, 0.036); return Math.hypot(Math.hypot(p[0], p[2] - z) - 0.034, p[1]) - 0.0125; }, [-0.05, -0.02, -0.09], [0.05, 0.02, 0.09], 0.0095); }

exports.PIVOT = PIVOT; exports.LEN = LEN; exports.SHOULDER = SHOULDER;
exports.build = () => {
	const st = stump(), o = { hips: hips(), belly: belly(), chest: chest(), head: head(), tails: tails(), arm_r: arm(), forearm_r: forearm(), fist_r: fist(), stump: flipX(st.flesh), sleeve: Object.assign(flipX(st.rags), { plain: true }), clapper: clapper(), link: chainLink() };
	o.arm_l = flipX(arm());
	for (const [k, m] of Object.entries({ thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = flipX(m); }
	return o;
};
