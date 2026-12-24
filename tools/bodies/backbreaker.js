// Backbreaker: a body out of the bog, dried to leather, its back snapped so far that it is a bow; its own tendon the string, its ribs the arrows. Its pieces; metres;
// each as it is when the body stands up straight: its front along -Z, up is Y. Legs and arms hang down from their joint, the trunk goes up from its own.
//   bash tools/comic/make.sh backbreaker
const { V, MEAT, BONE, DARK, muscle, ball, hole, spike, tube, bez, both, join, tag, skin, bar, band, mirrored } = require('../comic/kit.js');
const L = { shin: 1.10, thigh: 1.12, hips: 0.30, waist: 0.19, chest: 0.62, neck: 0.17, arm: 0.74, forearm: 0.72, string: 0.36, lock: 0.17, bone: 1.15 };
const SKIN = 0, HOLLOW = 1, RIB = 2, TENDON = 3, HAIR = 4, EYE = 5, PUPIL = 6, DRY = 7;
exports.L = L;
// how fine each piece is, metres
const CELL = { hips: 0.036, waist: 0.033, chest: 0.036, neck: 0.030, head: 0.023, jaw: 0.025, limb: 0.036, thin: 0.031, hand: 0.0205, foot: 0.024 };
// the same shape on both sides
const two = f => [f(1), f(-1)];
// a bone with knobs at its ends, along -Y from 0
const cream = (pts, r, o = {}) => bar(pts, r, RIB, { sides: 9, ...o });

function hips() {
	const s = [
		muscle([0, 0.03, 0.03], null, [0.13, 0.0, 0.0], 0.13, 0.13, 0.12, MEAT, { k: 0.06, tendon: 0 }), ball([0.155, 0.0, 0.0], 0.115, MEAT, { k: 0.05 }),
		muscle([0.05, 0.10, 0.10], [0.24, 0.24, 0.05], [0.215, 0.20, -0.12], 0.045, 0.045, 0.045, MEAT, { k: 0.035 }),   // (the hip bone, through the skin)
		muscle([0, -0.02, 0.10], [0, 0.14, 0.12], [0, 0.32, 0.07], 0.075, 0.075, 0.075, MEAT, { k: 0.05 }),
		muscle([0, 0.02, -0.06], [0.0, 0.15, -0.03], [0, 0.31, 0.02], 0.085, 0.10, 0.09, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0.11, 0.14, 0.03], [0.12, 0.22, 0.03], [0.05, 0.31, 0.04], 0.06, 0.05, 0.05, MEAT, { k: 0.05 }),
	];
	const m = [skin(s, CELL.hips, { mirror: true, id: SKIN }), band(s, 0.075, 0.034, DRY, { mirror: true, n: 22, off: 0.004, thick: 0.016 })];
	for (const y of [0.05, 0.17, 0.28]) m.push(tag(spike([0, y, 0.15], [0, -0.35, 1], 0.13, 0.034, [0, -0.02, 0], 6, { root: 0 }), RIB));
	return join(m);
}
// One stretch of its broken back: the skin still holds behind, in front the bone is bare. Three of them, end over end.
function waist() {
	const l = L.waist, s = [
		muscle([0, -0.05, 0.055], null, [0, l + 0.05, 0.055], 0.075, 0.062, 0.075, MEAT, { k: 0.04, tendon: 0 }),
		muscle([0.075, -0.05, 0.02], [0.062, l / 2, 0.02], [0.075, l + 0.05, 0.02], 0.050, 0.036, 0.050, MEAT, { k: 0.03 }),
	];
	const m = [skin(s, CELL.waist, { mirror: true, id: DRY })];
	m.push(cream([[0, 0.012, -0.045], [0, 0.035, -0.045], [0, l / 2, -0.04], [0, l - 0.035, -0.045], [0, l - 0.012, -0.045]], [0.070, 0.092, 0.070, 0.092, 0.070], { sides: 12 }));
	for (const q of both(tag(spike([0.05, l * 0.5, -0.03], [1, 0.12, -0.15], 0.17, 0.034, [0, -0.03, 0.02], 6, { root: 0 }), RIB))) m.push(q);
	m.push(tag(spike([0, l * 0.5, 0.10], [0, -0.3, 1], 0.12, 0.032, [0, -0.02, 0], 6, { root: 0 }), RIB));
	return join(m);
}
// where its ribs are hinged (right side; the left ones mirrored)
const ROOT = [[0.245, 0.15, -0.085], [0.305, 0.29, -0.095], [0.285, 0.43, -0.085]];
exports.ROOT = ROOT;
function chest() {
	const s = [
		muscle([0, -0.05, 0.05], [0, 0.06, 0.06], [0, 0.20, 0.08], 0.085, 0.105, 0.14, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0, 0.12, 0.07], [0, 0.32, 0.09], [0, 0.60, 0.04], 0.16, 0.20, 0.10, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0.06, 0.08, 0.02], [0.27, 0.28, 0.0], [0.20, 0.53, 0.0], 0.09, 0.105, 0.10, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0.05, 0.55, 0.03], null, [0.33, 0.50, 0.02], 0.10, 0.09, 0.085, MEAT, { k: 0.05 }), ball([0.345, 0.50, 0.02], 0.112, MEAT, { k: 0.04 }),
		muscle([0.09, 0.51, 0.20], [0.27, 0.38, 0.19], [0.13, 0.14, 0.18], 0.045, 0.060, 0.035, MEAT, { k: 0.03 }),
		muscle([0.02, 0.56, -0.115], [0.15, 0.635, -0.165], [0.345, 0.54, -0.045], 0.040, 0.034, 0.042, MEAT, { k: 0.025 }),   // (collar bones)
		Object.assign(muscle([0, 0.13, -0.20], [0.0, 0.30, -0.13], [0, 0.44, -0.18], 0.12, 0.19, 0.11, DARK), { cut: true, k: 0.02 }),
		Object.assign(muscle([0.10, 0.17, -0.20], [0.16, 0.30, -0.15], [0.12, 0.42, -0.18], 0.085, 0.125, 0.085, DARK), { cut: true, k: 0.02 }),
	];
	const m = [skin(s, CELL.chest, { mirror: true, id: SKIN })];
	for (let i = 0; i < 4; i++) { const y = 0.10 + i * 0.105, z = 0.030 + (i === 1 || i === 2 ? 0.015 : 0); m.push(cream([[0, y - 0.036, z], [0, y, z - 0.012], [0, y + 0.036, z]], [0.040, 0.057, 0.040], { sides: 9 })); }   // (its spine, at the back of the hollow)
	for (const r of ROOT) m.push(...both(cream([V.add(r, [-0.05, 0.0, 0.06]), V.add(r, [0, 0, 0.0]), V.add(r, [0.006, 0, -0.04])], [0.045, 0.056, 0.034], { sides: 8 })));
	for (let i = 0; i < 4; i++) m.push(tag(spike([0, 0.08 + i * 0.14, 0.24 - Math.abs(i - 1.3) * 0.025], [0, -0.35, 1], 0.13, 0.036, [0, -0.02, 0], 6, { root: 0 }), RIB));
	// (its tendon, wound round the root of its neck)
	for (let i = 0; i < 2; i++) m.push(tag(tube(Array.from({ length: 13 }, (_, k) => { const a = k / 12 * Math.PI * 2; return [Math.sin(a) * 0.118, 0.590 + i * 0.045 + Math.cos(a) * 0.012, 0.035 + Math.cos(a) * 0.118]; }), Array(13).fill(0.027), 6, BONE, { ao: 1 }), TENDON));
	return join(m);
}
// A rib, the right side, from its hinge round to the front.
const rib = () => cream(bez([0, 0, 0.02], [0.20, -0.02, -0.42], [-0.29, -0.09, -0.33], 11), [0.036, 0.040, 0.044, 0.047, 0.048, 0.047, 0.045, 0.041, 0.035, 0.027, 0.016, 0.003], { sides: 8, flat: 0.72, up: [0, 1, 0] });
function neck() {
	const l = L.neck, s = [muscle([0, -0.05, 0.0], null, [0, l + 0.05, 0.0], 0.062, 0.055, 0.062, MEAT, { k: 0.03, tendon: 0 })];
	for (const a of [0.5, 1.9, 3.14]) s.push(muscle([Math.sin(a) * 0.058, -0.05, -Math.cos(a) * 0.058], [Math.sin(a) * 0.050, l / 2, -Math.cos(a) * 0.05], [Math.sin(a) * 0.058, l + 0.05, -Math.cos(a) * 0.058], 0.026, 0.020, 0.026, MEAT, { k: 0.012 }));
	return skin(s, CELL.neck, { mirror: true, id: SKIN });
}
const BIG = 1.28;
function head() {   // origin: where its neck goes in; one eye shut, one wide open
	const s = [
		muscle([0, 0.31, 0.09], [0, 0.37, 0.0], [0, 0.30, -0.08], 0.150, 0.165, 0.145, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0, 0.02, 0.06], null, [0, 0.20, 0.05], 0.070, 0.09, 0.11, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0, 0.17, -0.10], null, [0, 0.13, -0.155], 0.09, 0.08, 0.065, MEAT, { k: 0.04, tendon: 0 }),
		muscle([0, 0.285, -0.205], [0, 0.225, -0.245], [0, 0.185, -0.25], 0.022, 0.028, 0.034, MEAT, { k: 0.022 }),
	];
	for (const x of [1, -1]) s.push(
		muscle([x * 0.015, x > 0 ? 0.300 : 0.285, -0.205], [x * 0.085, x > 0 ? 0.352 : 0.300, -0.205], [x * 0.165, 0.275, -0.10], 0.032, 0.036, 0.028, MEAT, { k: 0.022 }),
		muscle([x * 0.045, 0.175, -0.185], [x * 0.125, 0.180, -0.175], [x * 0.165, 0.225, -0.03], 0.034, 0.040, 0.030, MEAT, { k: 0.025 }),
		muscle([x * 0.155, 0.235, 0.0], [x * 0.185, 0.25, 0.025], [x * 0.175, 0.31, 0.045], 0.022, 0.03, 0.014, MEAT, { k: 0.015 }),
		muscle([x * 0.03, 0.125, -0.195], null, [x * 0.085, 0.13, -0.155], 0.036, 0.036, 0.034, MEAT, { k: 0.03 }));
	s.push(hole([0.082, 0.245, -0.13], [0.092, 0.245, -0.32], 0.052, 0.054, 0.012), ball([-0.082, 0.236, -0.175], 0.052, MEAT, { k: 0.02 }),
		Object.assign(muscle([-0.035, 0.222, -0.225], [-0.085, 0.205, -0.236], [-0.138, 0.232, -0.200], 0.006, 0.010, 0.006, DARK), { cut: true, k: 0.006 }));
	const m = [skin(s, CELL.head, { id: SKIN })];
	const ball2 = tag(tube([-1, -0.86, -0.5, 0, 0.5, 0.86, 1].map(t => [0.084, 0.246, -0.165 + t * 0.058]), [0.002, 0.030, 0.050, 0.058, 0.050, 0.030, 0.002], 14, BONE, { ao: 1 }), EYE); ball2.N = ball2.P.map(p => V.norm(V.sub(p, [0.084, 0.246, -0.165])));
	m.push(ball2, tag(tube([[0.082, 0.244, -0.205], [0.082, 0.244, -0.226], [0.082, 0.244, -0.2275]], [0.026, 0.020, 0.0], 12, BONE, { ao: 1 }), PUPIL));
	for (let i = 0; i < 6; i++) { const t = (i - 2.5) / 2.5, a = t * 1.05, c = [Math.sin(a) * 0.098, 0.105, -0.115 - Math.cos(a) * 0.105], h = [0.045, 0.062, 0.05, 0.058, 0.066, 0.04][i]; m.push(tag(tube([V.add(c, [0, 0.022, 0]), c, V.add(c, [t * 0.004, -h, -0.006])], [0.017, 0.0195, 0.007], 7, BONE, { flat: 0.75, up: [0, 0, 1], ao: 1 }), RIB)); }
	// its hair: what's left of it, stiff, all to the back
	for (const [x, y, z, l, r, bx] of [[0.0, 0.50, -0.05, 0.34, 0.060, 0.02], [0.07, 0.49, -0.03, 0.30, 0.052, 0.06], [-0.07, 0.485, -0.02, 0.32, 0.054, -0.06], [0.12, 0.44, 0.0, 0.25, 0.044, 0.08], [-0.12, 0.43, 0.02, 0.24, 0.044, -0.08], [0.03, 0.47, 0.08, 0.30, 0.058, 0.0], [-0.04, 0.44, 0.13, 0.26, 0.055, -0.02], [0.05, 0.40, 0.16, 0.22, 0.046, 0.03]])
		m.push(tag(tube(bez([x, y - 0.055, z - 0.02], [x + bx * 0.6, y + 0.10, z + l * 0.45], [x + bx * 1.6, y - 0.02, z + l], 6), [0.55, 1, 1, 0.85, 0.62, 0.34, 0.03].map(k => k * r), 7, BONE, { flat: 0.55, up: [0, 1, 0], ao: 1 }), HAIR));
	const h = join(m); h.P = h.P.map(p => V.mul(p, BIG)); return h;
}
const HINGE = [0, 0.165, 0.0];
exports.HINGE = V.mul(HINGE, BIG);
function jaw() {   // origin: its hinge
	const s = [muscle([0.135, 0.02, 0.01], [0.145, -0.075, -0.02], [0.085, -0.115, -0.13], 0.032, 0.036, 0.034, MEAT, { k: 0.03 }), muscle([0.085, -0.115, -0.13], [0.05, -0.125, -0.21], [0, -0.125, -0.215], 0.036, 0.038, 0.044, MEAT, { k: 0.03 }), muscle([0, -0.10, -0.06], null, [0, -0.115, -0.16], 0.05, 0.05, 0.05, MEAT, { k: 0.04, tendon: 0 })];
	const m = [skin(s, CELL.jaw, { mirror: true, id: SKIN })];
	for (let i = 0; i < 5; i++) { const t = (i - 2) / 2, a = t * 0.95, c = [Math.sin(a) * 0.092, -0.085, -0.105 - Math.cos(a) * 0.105], h = [0.045, 0.036, 0.055, 0.04, 0.05][i]; m.push(tag(tube([V.add(c, [0, -0.02, 0]), c, V.add(c, [0, h, -0.004])], [0.017, 0.018, 0.006], 7, BONE, { flat: 0.75, up: [0, 0, 1], ao: 1 }), RIB)); }
	const h = join(m); h.P = h.P.map(p => V.mul(p, BIG)); return h;
}
// A limb of dry leather over bone: knobs at the joints, cords along it; it bends out to its front by `bow`.
function limb(l, r0, r1, r2, bow, knob, end) {
	const at = t => [0, -l * t, -bow * 4 * t * (1 - t)], s = [muscle(at(0.02), [0, -l * 0.5, -bow * 2], at(0.98), r0, r1, r2, MEAT, { k: 0.04, tendon: 0 }), ball([0, 0, 0], knob, MEAT, { k: 0.035 }), ball([0, -l, 0], end, MEAT, { k: 0.035 })];
	for (const [x, z, a, b] of [[1, -0.35, 0.05, 0.90], [-1, -0.2, 0.08, 0.95], [0.15, 1, 0.04, 0.96]]) {
		const o = [x * r1 * 0.62, 0, z * r1 * 0.62];
		s.push(muscle(V.add(at(a), V.mul(o, 0.9)), V.add([0, -l * (a + b) / 2, -bow * 1.9], V.mul(o, 1.25)), V.add(at(b), V.mul(o, 0.6)), r1 * 0.42, r1 * 0.50, r1 * 0.26, MEAT, { k: 0.016 }));
	}
	return s;
}
const thigh = () => { const s = limb(L.thigh, 0.108, 0.090, 0.068, 0.075, 0.130, 0.105); s.push(muscle([0, -L.thigh + 0.05, -0.05], null, [0, -L.thigh - 0.04, -0.075], 0.075, 0.080, 0.070, MEAT, { k: 0.03 })); return skin(s, CELL.limb, { id: SKIN }); };
function shin() {   // (the skin split along it: the bone shows)
	const s = limb(L.shin, 0.078, 0.080, 0.050, 0.07, 0.092, 0.078);
	const m = [skin(s, CELL.thin, { id: SKIN }), bar([[0, -0.20, -0.108], [0, -0.30, -0.132], [0, -0.46, -0.150], [0, -0.62, -0.143], [0, -0.74, -0.118]], [0.004, 0.034, 0.046, 0.030, 0.004], HOLLOW, { sides: 8, flat: 0.35, up: [1, 0, 0] }), cream([[0, -0.27, -0.110], [0, -0.34, -0.140], [0, -0.46, -0.154], [0, -0.58, -0.147], [0, -0.66, -0.118]], [0.015, 0.023, 0.025, 0.021, 0.012], { sides: 7 })];
	for (let i = 0; i < 4; i++) m.push(tag(tube(Array.from({ length: 13 }, (_, k) => { const a = k / 12 * Math.PI * 2; return [Math.sin(a) * 0.080, -L.shin + 0.05 + i * 0.047 + Math.sin(a + i) * 0.010, Math.cos(a) * 0.080 - 0.012]; }), Array(13).fill(0.025), 6, BONE, { ao: 1 }), TENDON));   // (the end of its tendon, wound round its ankle)
	return join(m);
}
function foot() {   // origin: the ankle, toes along -Z, the sole 0.10 under it
	const s = [muscle([0, 0.0, 0.03], [0, -0.03, -0.06], [0, -0.055, -0.19], 0.062, 0.058, 0.055, MEAT, { k: 0.04 }), ball([0, -0.045, 0.065], 0.058, MEAT, { k: 0.035 }), muscle([-0.05, -0.065, -0.17], null, [0.045, -0.065, -0.19], 0.040, 0.042, 0.042, MEAT, { k: 0.03 })];
	for (const [x, dx, l, r] of [[0.050, 0.015, 0.17, 0.027], [0.018, 0.012, 0.18, 0.022], [-0.010, 0.0, 0.165, 0.020], [-0.036, -0.014, 0.145, 0.019], [-0.060, -0.030, 0.115, 0.018]]) s.push(muscle([x, -0.055, -0.18], [x + dx * 0.5, -0.030, -0.18 - l * 0.55], [x + dx, -0.082, -0.18 - l], r, r * 0.95, r * 0.9, MEAT, { k: 0.008 }), muscle([x * 0.5, -0.005, -0.02], null, [x, -0.03, -0.18], 0.014, 0.014, 0.014, MEAT, { k: 0.01 }));
	return skin(s, CELL.foot, { id: SKIN });
}
const arm = () => skin(limb(L.arm, 0.070, 0.060, 0.050, 0.02, 0.100, 0.085), CELL.thin, { id: SKIN });
const forearm = () => skin(limb(L.forearm, 0.056, 0.055, 0.036, -0.01, 0.082, 0.052), CELL.thin, { id: SKIN });
function hand() {   // origin: the wrist; it hangs down, its fingers curled to the front round whatever it holds (0.19 under its wrist, 0.05 before it)
	const s = [muscle([0, 0.0, 0], [0, -0.05, 0.012], [0, -0.12, 0.010], 0.038, 0.042, 0.040, MEAT, { k: 0.03 }), muscle([-0.052, -0.125, 0.008], null, [0.052, -0.125, 0.008], 0.032, 0.034, 0.032, MEAT, { k: 0.025 })];
	for (const [x, l] of [[-0.066, 0.86], [-0.023, 1.02], [0.022, 1.0], [0.066, 0.90]]) {
		const p = [[x, -0.13, 0.008], [x * 1.25, -0.13 - 0.105 * l, 0.022], [x * 1.3, -0.13 - 0.165 * l, -0.055], [x * 1.15, -0.13 - 0.105 * l, -0.135]];
		for (let i = 0; i < 3; i++) s.push(muscle(p[i], null, p[i + 1], [0.020, 0.018, 0.015][i], [0.017, 0.015, 0.012][i], [0.020, 0.017, 0.007][i], MEAT, { k: 0.007 }));
	}
	s.push(muscle([0.045, -0.05, 0.0], [0.105, -0.085, -0.02], [0.110, -0.125, -0.065], 0.022, 0.021, 0.018, MEAT, { k: 0.012 }), muscle([0.110, -0.125, -0.065], null, [0.075, -0.165, -0.120], 0.018, 0.015, 0.007, MEAT, { k: 0.007 }));
	return skin(s, CELL.hand, { id: SKIN });
}
// A stretch of its string, hanging down from its top: three cords twisted together, the twist meets up at both ends.
function string() {
	const n = 10, sides = 12, l = L.string, pts = Array.from({ length: n + 1 }, (_, i) => [0, 0.015 - (l + 0.03) * i / n, 0]), m = tube(pts, Array(n + 1).fill(0.036), sides, MEAT, { up: [0.3, 0.2, 1], ao: 1 });
	for (let i = 0; i <= n; i++) for (let k = 0; k <= sides; k++) { const q = i * (sides + 1) + k, c = Math.cos(k / sides * Math.PI * 6 + i / n * Math.PI * 4), d = V.sub(m.P[q], pts[i]); m.P[q] = V.add(pts[i], V.mul(d, 1 + 0.20 * c)); m.C[q] = [0, Math.min(1, Math.max(0.15, 0.62 + 0.45 * c)), 0, TENDON / 10]; }
	return m;
}
// The bone it shoots: a rib, sharpened by the bog, straight enough to fly. Hanging down: its end on the string on top, its point below.
const bone = () => join([cream([[0, 0.02, 0], [0, 0, 0], [0, -0.06, 0.004], [0, -0.20, 0.014], [0, -0.44, 0.024], [0, -0.70, 0.022], [0, -0.92, 0.010], [0, -1.06, -0.003], [0, -L.bone, -0.014]], [0.034, 0.060, 0.056, 0.040, 0.044, 0.047, 0.041, 0.026, 0.002], { sides: 9, flat: 0.8, up: [1, 0, 0] }), tag(tube([[-0.045, 0.014, 0], [0, 0.032, 0], [0.045, 0.014, 0]], [0.031, 0.026, 0.031], 7, BONE, { ao: 1 }), RIB)]);
// Its long hair behind its head: a stretch of a lock, hanging down; and its end.
const lock = tip => tag(tube([[0, 0.03, 0], [0, -L.lock * 0.35, 0.01], [0, -L.lock * 0.7, 0], [0, -L.lock - (tip ? 0.05 : 0.02), 0]], tip ? [0.044, 0.046, 0.032, 0.002] : [0.050, 0.056, 0.054, 0.046], 7, BONE, { flat: 0.5, up: [1, 0, 0], ao: 1 }), HAIR);

exports.build = () => {
	const o = { hips: hips(), waist: waist(), chest: chest(), neck: neck(), head: head(), jaw: jaw(), string: string(), bone: bone(), lock: lock(false), lock_tip: lock(true) };
	for (const [k, m] of Object.entries({ rib: rib(), arm: arm(), forearm: forearm(), hand: hand(), thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};
const rings = long => ({ rings: [[-0.06, 4, 0.10], [-long * 0.95, 4, 0.10]] });
exports.comic = {
	big: 0.5, texel: 0.0030,
	ink: { shut: 0.8, black: 0.54, nicks: 7, mats: { [HOLLOW]: { shut: 0.2 }, [RIB]: { shut: 0.45, folds: 1.0, light: 0.10 }, [TENDON]: { shut: 0.5, light: 0.10 }, [HAIR]: { shut: 0.6 }, [EYE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true, light: 0.1 } } },
	pieces: { chest: { nicks: 10 }, head: { apart: 0.006, long: 0.016, nicks: 4 }, jaw: { apart: 0.006, long: 0.016, nicks: 2 }, hand_r: { apart: 0.006, long: 0.014, nicks: 3 }, foot_r: { apart: 0.006, long: 0.014, nicks: 3 }, arm_r: rings(L.arm), forearm_r: rings(L.forearm), thigh_r: rings(L.thigh), shin_r: rings(L.shin), string: { nicks: 0 }, rib_r: { nicks: 1 }, bone: { nicks: 2 } },
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['20261a', '4f5a38', '8f986a'], ['0b0c09', '16160f', '2a2a1c'], ['8a7a55', 'dccb9c', 'f8f0d4'], ['93815a', 'e4d6ac', 'fff8e2'], ['6a2a0c', 'c4591a', 'f0913c'], ['c9c4b2', 'f6f1e2', 'fffdf4', 0.5], ['14110c', '1d1912', '1d1912', 0.0], ['191c14', '343a28', '626848']],
};
