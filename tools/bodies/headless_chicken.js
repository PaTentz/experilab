// Headless Chicken: a plucked, starved man on a chicken's legs, with a head far too big for his neck (not for long). His pieces; metres; he runs along -Z, up is Y.
//   bash tools/comic/make.sh headless_chicken
const { V, MEAT, BONE, DARK, muscle, ball, hole, tube, join, field, tag, skin, bar, mirrored } = require('../comic/kit.js');
const L = { arm: 0.44, forearm: 0.43, thigh: 0.45, shin: 0.52 };
const SKIN = 0, YOLK = 1, CLAW = 2, HAIR = 3, EYE = 4, PUPIL = 5, MOUTH = 6, PALE = 7;   // (PALE: teeth, feathers)
const PIVOT = { chest: [0, 1.02, 0.02], head: [0, 1.79, -0.085] };
const SHOULDER = [0.205, 1.585, -0.01], HIP = [0.105, 1.00, 0.03];   // (as his chest is drawn)

// the spot on what `s` makes, nearest to p; off = this far over it
function on(s, p, off = 0) {
	let q = p.slice(); const h = 0.006;
	for (let k = 0; k < 40; k++) { const d = field(s, q, true) - off; if (Math.abs(d) < 0.0006) break; const g = V.norm([0, 1, 2].map(a => { const x = q.slice(), y = q.slice(); x[a] += h; y[a] -= h; return field(s, x, true) - field(s, y, true); })); q = V.sub(q, V.mul(g, Math.max(-0.05, Math.min(0.05, d)) * 0.9)); }
	return q;
}
// a limb: [how far down it, how thick, x, z]...
const limb = (list, sides, id, o = {}) => tag(tube(list.map(([y, , x, z]) => [x ?? 0, y, z ?? 0]), list.map(q => q[1]), sides, BONE, { up: [0, 0, 1], ao: 1, ...o }), id);
const feather = (a, way, long, w, up) => { const d = V.norm(way), at = t => V.add(a, V.add(V.mul(d, long * t), V.mul(up, -0.30 * long * t * t))); return tag(tube([0, 0.20, 0.55, 0.85, 1].map(at), [0.012, w * 0.7, w, w * 0.66, 0.004], 4, BONE, { flat: 0.16, up, ao: 1 }), PALE); };

function chest() {   // from his hips to the stub of his neck
	const s = [
		muscle([0, 1.03, 0.02], null, [0.075, 1.01, 0.03], 0.105, 0.115, 0.105, MEAT, { k: 0.05, tendon: 0 }),
		ball([0.072, 0.960, 0.118], 0.088, MEAT, { k: 0.018 }),   // (his backside)
		muscle([0, 1.09, -0.055], [0, 1.145, -0.165], [0, 1.27, -0.075], 0.125, 0.182, 0.115, MEAT, { k: 0.050, tendon: 0 }),   // (his belly)
		muscle([0, 1.06, 0.055], [0, 1.25, 0.080], [0, 1.50, 0.075], 0.085, 0.074, 0.085, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.040, 1.34, 0.005], [0.065, 1.47, 0.010], [0.040, 1.60, 0.015], 0.105, 0.128, 0.080, MEAT, { k: 0.04, tendon: 0 }),
		muscle([0.055, 1.630, -0.040], null, [0.185, 1.605, -0.015], 0.034, 0.036, 0.052, MEAT, { k: 0.025 }),   // (collar bones, shoulders)
		ball([0.195, 1.590, -0.005], 0.066, MEAT, { k: 0.035 }),
		muscle([0.055, 1.625, 0.095], [0.120, 1.545, 0.135], [0.095, 1.430, 0.110], 0.034, 0.044, 0.022, MEAT, { k: 0.020 }),   // (shoulder blades)
		muscle([0, 1.60, 0.030], null, [0, 1.690, 0.005], 0.082, 0.070, 0.050, MEAT, { k: 0.05, tendon: 0 }),
	];
	const m = [skin(s, 0.055, { mirror: true, id: SKIN })];
	m.push(tag(tube([[0, 1.64, 0.025], [0, 1.705, 0.000], [0, 1.735, -0.022], [0, 1.775, -0.058], [0, 1.805, -0.088], [0, 1.812, -0.095]], [0.066, 0.056, 0.063, 0.052, 0.056, 0.02], 10, BONE, { up: [1, 0, 0], ao: 1 }), SKIN));   // (the stub: rings of loose skin)
	for (const [x, y, z, l, w] of [[0.02, 0.80, 0.90, 0.40, 0.060], [-0.60, 0.50, 0.85, 0.32, 0.052], [0.66, 0.36, 0.85, 0.26, 0.048]]) m.push(feather(on(s, [x * 0.05, 1.065, 0.17], -0.02), [x, y, z], l, w, V.norm([-x * 0.5, -0.62, 0.85])));
	return join(m, PIVOT.chest);
}
const C = [0, 0.20, -0.085], BIG = 1.16;   // (his head is drawn a man's size, then blown up round here)
const EYE_AT = [0.093, 0.412, -0.272], LOOK = x => V.norm([x > 0 ? 0.52 : -0.18, x > 0 ? 0.20 : -0.02, -1]);
function head() {   // from where his neck is cut: the rest of the neck, bent, and the head on it
	const s = [
		muscle([0, 0.400, -0.01], [0, 0.440, -0.10], [0, 0.375, -0.185], 0.188, 0.212, 0.170, MEAT, { k: 0.05, tendon: 0 }),   // (skull)
		muscle([0.05, 0.300, -0.13], null, [0.066, 0.200, -0.212], 0.125, 0.115, 0.084, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.110, 0.315, -0.250], [0.160, 0.295, -0.190], [0.180, 0.310, -0.09], 0.034, 0.040, 0.028, MEAT, { k: 0.022 }),   // (cheek bones)
		muscle([0.10, 0.215, -0.10], [0.080, 0.105, -0.170], [0, 0.056, -0.262], 0.052, 0.054, 0.056, MEAT, { k: 0.030 }),   // (jaw)
		Object.assign(muscle([0, 0.225, -0.23], null, [0, 0.115, -0.23], 0.046, 0.050, 0.042, DARK), { cut: true, k: 0.012 }), Object.assign(muscle([0, 0.215, -0.36], null, [0, 0.115, -0.35], 0.050, 0.055, 0.046, DARK), { cut: true, k: 0.012 }),
	];
	const m = [skin(s, 0.047, { mirror: true, id: SKIN })], face = s.filter(x => !x.cut), hug = (pts, r, off, sides = 6, o = {}) => tag(tube(pts.map(p => on(face, p, off)), r, sides, BONE, { up: [0, 0, 1], ao: 1, ...o }), SKIN);
	m.push(tag(tube([[0, -0.030, 0.026], [0, 0.030, -0.030], [0, 0.085, -0.062], [0, 0.150, -0.075], [0, 0.235, -0.070], [0, 0.300, -0.060]], [0.050, 0.044, 0.041, 0.043, 0.056, 0.07], 9, BONE, { up: [1, 0, 0], ao: 1 }), SKIN));   // (neck)
	const ring = n => Array.from({ length: n + 1 }, (_, i) => i / n * Math.PI * 2);
	m.push(hug(ring(10).map(a => [Math.sin(a) * 0.076, 0.165 + Math.cos(a) * 0.092, -0.30]), Array(11).fill(0.021), 0.002));   // (lips)
	for (const x of [1, -1]) {
		const c = [EYE_AT[0] * x, EYE_AT[1], EYE_AT[2]], look = LOOK(x), a = V.norm(V.cross([0, 1, 0], look)), b = V.cross(look, a), R = 0.077, out = V.norm([0.45 * x, 0.06, -1]), oa = V.norm(V.cross([0, 1, 0], out)), ob = V.cross(out, oa);
		// (the front of an eye, its pupil, the lids round it)
		const dome = tag(tube([-0.10, 0.34, 0.66, 0.90, 1].map(t => V.add(c, V.mul(out, t * R))), [0.995, 0.94, 0.75, 0.436, 0.0].map(t => t * R), 12, BONE, { up: oa, ao: 1 }), EYE); dome.N = dome.P.map(p => V.norm(V.sub(p, c))); m.push(dome);
		m.push(bar([V.add(c, V.mul(look, R * 0.96)), V.add(c, V.mul(look, R * 1.02)), V.add(c, V.mul(look, R * 1.03))], [0.023, 0.020, 0.0], PUPIL, { sides: 8, up: a }));
		m.push(tag(tube(ring(11).map(t => V.add(c, V.add(V.mul(out, 0.020), V.add(V.mul(oa, Math.sin(t) * R * 1.03), V.mul(ob, Math.cos(t) * R * 1.03))))), ring(11).map(t => 0.017 + 0.007 * Math.cos(t)), 5, BONE, { up: out, ao: 1 }), SKIN));
		m.push(tag(tube([[0.170 * x, 0.270, -0.050], [0.205 * x, 0.300, -0.040], [0.238 * x, 0.375, -0.012], [0.252 * x, 0.430, 0.004], [0.250 * x, 0.452, 0.008]], [0.012, 0.030, 0.052, 0.036, 0.006], 6, BONE, { up: V.norm([0.45 * x, 0, -1]), flat: 0.36, ao: 1 }), SKIN));   // (ears)
		m.push(tag(tube([[0.020 * x, 0.060, -0.200], [0.026 * x, 0.012, -0.212], [0.034 * x, -0.045, -0.206], [0.034 * x, -0.085, -0.200], [0.032 * x, -0.095, -0.198]], [0.020, 0.026, 0.040, 0.030, 0.004], 6, BONE, { up: [1, 0, 0], flat: 0.6, ao: 1 }), SKIN));   // (wattles)
	}
	m.push(tag(tube([[0, 0.470, -0.262], [0, 0.440, -0.325], [0, 0.395, -0.385], [0, 0.335, -0.425], [0, 0.275, -0.428], [0, 0.262, -0.424]], [0.026, 0.034, 0.041, 0.034, 0.015, 0.002], 8, BONE, { up: [1, 0, 0], flat: 1.25, ao: 1 }), SKIN));   // (the beak of a nose)
	for (const x of [1, -1]) m.push(hug([[0.020 * x, 0.360, -0.40], [0.040 * x, 0.322, -0.37], [0.030 * x, 0.292, -0.36]], [0.012, 0.021, 0.004], 0.018, 5));
	for (const [x, up, h, w, t] of [[-0.022, 1, 0.044, 0.021, 0.005], [0.024, 1, 0.034, 0.021, -0.003], [0.026, 0, 0.036, 0.018, 0.003]]) { const d = up ? -1 : 1, [, y, z] = on(face, [x, up ? 0.246 : 0.086, -0.30], -0.014); m.push(tag(tube([[x, y, z], [x + t, y + d * h, z - 0.004], [x + t, y + d * h * 1.05, z]], [w * 0.9, w, w * 0.4], 5, BONE, { flat: 0.5, up: [0, 0, 1], ao: 1 }), PALE)); }
	m.push(bar([[0, 0.120, -0.205], [0.004, 0.125, -0.275], [0.014, 0.090, -0.330], [0.022, 0.030, -0.345], [0.023, 0.020, -0.345]], [0.030, 0.036, 0.034, 0.024, 0.004], MOUTH, { sides: 6, flat: 0.4, up: [0, 1, -0.6] }));   // (tongue)
	for (const [z, l, r, x, a] of [[-0.235, 0.115, 0.026, 0.012, 0.65], [-0.170, 0.175, 0.029, -0.020, 0.30], [-0.100, 0.165, 0.029, 0.026, -0.05], [-0.035, 0.130, 0.026, -0.018, -0.45], [0.030, 0.090, 0.023, 0.012, -0.9]]) { const p = on(s, [0, 0.68, z], -0.014); m.push(bar([p, V.add(p, [x * 0.5, l * 0.5, -a * l * 0.30]), V.add(p, [x * 2.6, l, -a * l * 1.1])], [r, r * 0.9, 0.002], HAIR, { sides: 4, flat: 0.45, up: [1, 0, 0] })); }
	const h = join(m); h.P = h.P.map(p => { const t = Math.min(Math.max((p[1] - 0.08) / 0.12, 0), 1), k = p[2] > -0.13 && p[1] < 0.2 ? t : 1; return V.add(C, V.mul(V.sub(p, C), 1 + (BIG - 1) * k)); }); return h;
}
const arm = () => join([limb([[0.055, 0.010], [0.040, 0.050], [0, 0.062], [-0.06, 0.047], [-0.17, 0.043, 0.004, 0.012], [-0.33, 0.029], [-0.40, 0.045, 0, 0.010], [-0.45, 0.050, 0, 0.010], [-0.485, 0.030], [-0.495, 0.004]], 8, SKIN)]);
function forearm() {   // with his hand: its palm to -Z, the thumb to -X
	const w = -L.forearm, m = [limb([[0.03, 0.006], [0.02, 0.034], [-0.03, 0.040], [-0.13, 0.040, 0.003], [-0.30, 0.027], [w + 0.03, 0.026], [w - 0.01, 0.039], [w - 0.05, 0.030]], 7, SKIN)];
	m.push(limb([[w - 0.02, 0.030], [w - 0.06, 0.052], [w - 0.12, 0.074, 0.002], [w - 0.165, 0.070, 0.002], [w - 0.185, 0.030, 0.002]], 8, SKIN, { flat: 0.52 }));
	const finger = (x, z, dx, l, r) => m.push(limb([[w - 0.145, r * 0.8, x, z], [w - 0.165 - l * 0.10, r * 1.15, x + dx * 0.15, z + 0.012], [w - 0.165 - l * 0.32, r * 0.85, x + dx * 0.45, z + 0.018], [w - 0.165 - l * 0.52, r * 1.12, x + dx * 0.70, z + 0.012], [w - 0.165 - l * 0.80, r * 0.80, x + dx * 0.92, z - 0.030], [w - 0.165 - l, r * 0.25, x + dx, z - 0.072]], 5, SKIN));
	finger(-0.052, -0.002, -0.070, 0.235, 0.0245); finger(0.000, -0.004, -0.004, 0.270, 0.0255); finger(0.050, -0.002, 0.066, 0.230, 0.0240);
	m.push(limb([[w - 0.045, 0.020, -0.020, -0.008], [w - 0.085, 0.030, -0.075, -0.016], [w - 0.125, 0.023, -0.115, -0.022], [w - 0.150, 0.027, -0.135, -0.030], [w - 0.215, 0.006, -0.160, -0.070]], 5, SKIN));
	return join(m);
}
const thigh = () => join([limb([[0.085, 0.012, 0, 0.004], [0.05, 0.078, 0, 0.004], [-0.02, 0.100, 0, 0.004], [-0.12, 0.090, 0.006, 0.010], [-0.27, 0.058, 0.006, 0.010], [-0.37, 0.040], [-0.42, 0.058, 0, -0.008], [-0.465, 0.069, 0, -0.012], [-0.505, 0.050, 0, -0.006], [-0.525, 0.008]], 9, SKIN)]);
const TOES = [[-0.170, 0.225], [0, 0.300], [0.170, 0.225]];
function shin() {   // a scrap of his own skin at the knee, then a chicken's shank and foot; the floor is L.shin under his knee
	const f = -L.shin, m = [limb([[0.050, 0.008], [0.035, 0.046], [-0.02, 0.056], [-0.07, 0.048, 0, 0.006], [-0.115, 0.062, 0, 0.010], [-0.135, 0.040, 0, 0.012]], 8, SKIN)];
	m.push(limb([[-0.10, 0.040, 0, 0.012], [-0.16, 0.041, 0, 0.012], [-0.30, 0.033, 0, 0.014], [f + 0.13, 0.035, 0, 0.012], [f + 0.070, 0.050, 0, 0.006], [f + 0.028, 0.046, 0, -0.004], [f + 0.012, 0.018]], 8, YOLK));
	for (const [x, l] of [...TOES, [0, -0.150]]) {
		const at = (t, y) => [x * t, f + y, -l * t], long = l > 0 ? 1 : 0.86, d = V.norm([x, 0, -l]), e = at(1, 0.026);
		m.push(tag(tube([at(0.02, 0.040), at(0.22, 0.050), at(0.42, 0.036), at(0.62, 0.046), at(0.84, 0.032), at(1.03, 0.026)], [0.032, 0.040, 0.030, 0.034, 0.025, 0.010].map(r => r * long), 6, BONE, { up: [0, 1, 0], ao: 1 }), YOLK));
		m.push(tag(tube([V.sub(e, V.mul(d, 0.02)), V.add(e, V.add(V.mul(d, 0.035), [0, 0.014, 0])), V.add(e, V.add(V.mul(d, 0.090), [0, -0.022, 0]))], [0.018 * long, 0.019 * long, 0.002], 4, BONE, { up: [0, 1, 0], ao: 1 }), CLAW));
	}
	m.push(tag(tube([[0, f + 0.180, 0.030], [0, f + 0.180, 0.095], [0, f + 0.225, 0.155]], [0.027, 0.020, 0.002], 5, BONE, { up: [0, 1, 0], ao: 1 }), CLAW));   // (the spur)
	return join(m);
}

exports.L = L; exports.PIVOT = PIVOT; exports.SHOULDER = SHOULDER; exports.HIP = HIP;
exports.build = () => {
	const o = { chest: chest(), head: head() };
	for (const [k, m] of Object.entries({ arm: arm(), forearm: forearm(), thigh: thigh(), shin: shin() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};

// ---- how it is drawn: ribs, a backbone, a frown, the scales of his shanks
const INK = 0.5;   // (it is drawn half as big as he is)
const mat = (q, i) => Math.round(q.C[i * 4 + 3] * 10);
// lines by hand on both sides of him, places in metres from the piece's joint. [through, how thick (half), {back}]
const lines = (q, list) => { for (const [pts, w, o] of list) for (const s of pts.every(p => p[0] === 0) ? [1] : [1, -1]) q.line(pts.map(p => [p[0] * s * INK, p[1] * INK]), w, o); };
const ribs = [0, 1, 2, 3].map(i => [[[0.022, 0.408 + i * 0.049], [0.070, 0.372 + i * 0.052], [0.125, 0.372 + i * 0.053], [0.165 - i * 0.004, 0.402 + i * 0.050]], 0.0036 - i * 0.0004]);
const spine = Array.from({ length: 8 }, (_, i) => [[[0.002, 0.150 + i * 0.056], [0.017, 0.138 + i * 0.056], [0.013, 0.114 + i * 0.056]], 0.0030, { back: true }]);
// His skin is calm: where the light ends on it, the edge only wavers a little, instead of breaking up into brush strokes (make.js draws those from where a spot is: here all of
// his skin is told to be on one stretch of one stroke).
let calm_at = null;
function calm(q, T) {
	if (!calm_at) {
		const g = y => { const a = y + (T.noise(0, y * 14, 0) - 0.5) * 0.03 + (T.noise(y * 34, 3.3, 1.7) - 0.5) * 0.026, k = a / 0.0135, row = Math.floor(k), f = Math.abs(k - row - 0.5) * 2; return 0.5 + (f - 0.5) * (0.35 + 0.65 * T.h3(row, 9, 1)) + (T.h3(row, 7, 3) - 0.5) * 0.45; };
		let best = [0, 0], from = 0; for (let y = 0; y < 3; y += 0.0002) { if (Math.abs(g(y) - 0.5) > 0.11) from = y + 0.0002; else if (y - from > best[1] - best[0]) best = [from, y]; } calm_at = best;
	}
	for (let i = 0; i < q.w * q.h; i++) {
		if (q.own[i] < 0 || mat(q, q.I[q.own[i]]) !== SKIN) continue; const [x, y, z] = [0, 1, 2].map(k => q.X[i * 3 + k] / INK);
		q.X[i * 3] = q.X[i * 3 + 2] = 0; q.X[i * 3 + 1] = calm_at[0] + (calm_at[1] - calm_at[0]) * T.noise(x * 9 + 3, y * 9, z * 9);
	}
}
const trunk = q => { lines(q, [...ribs, ...spine, [[[0, 0.108], [0, 0.078]], 0.0058], [[[0.030, 0.128], [0.012, 0.136], [0.001, 0.132]], 0.0026], [[[0.045, 0.300], [0.100, 0.290], [0.140, 0.312]], 0.0028], [[[0, -0.015], [0, -0.075], [0, -0.120]], 0.0048, { back: true }], [[[0.120, 0.330], [0.100, 0.300], [0.050, 0.290]], 0.0026, { back: true }]]); };
const up = ([x, y]) => [x * BIG, C[1] + (y - C[1]) * BIG];
const face = q => lines(q, [[[[0.004, 0.545], [0.070, 0.578], [0.150, 0.548]], 0.0032], [[[0.012, 0.590], [0.070, 0.614], [0.120, 0.598]], 0.0025], [[[0.040, 0.318], [0.095, 0.306], [0.150, 0.335]], 0.0030], [[[0.050, 0.292], [0.098, 0.240], [0.112, 0.165]], 0.0036], [[[0.150, 0.262], [0.142, 0.210], [0.112, 0.130]], 0.0028]].map(([p, w]) => [p.map(up), w]));
// a chicken's shank: broad scales one over the other, down its front and along its toes
const scales = (q, S, T) => {
	for (let i = 0; i < q.w * q.h; i++) {
		if (q.own[i] < 0) continue; const a = q.I[q.own[i]]; if (mat(q, a) !== YOLK) continue;
		const [x, y, z] = [0, 1, 2].map(k => q.X[i * 3 + k] / INK), n = q.nor(a), foot = y < -L.shin + 0.062, front = foot ? n[1] > 0.05 : n[2] < 0.25; if (!front) continue;
		const far = foot ? Math.hypot(x, z) : y, bow = foot ? 0 : 0.30 * Math.abs(x), k = (far + bow) / (foot ? 0.040 : 0.036), off = Math.abs(k - Math.round(k)) * (foot ? 0.040 : 0.036), wide = 0.0030 * T.clamp(foot ? (n[1] - 0.05) * 1.6 : (0.25 - n[2]) * 1.4, 0, 1) * (0.7 + 0.6 * T.noise(x * 60, far * 20, z * 60));
		if (foot && far < 0.05) continue; const v = (wide - off) * INK; if (v > q.ink[i]) q.ink[i] = v;
	}
};
const MATS = { [SKIN]: { blotch: 0.10 }, [YOLK]: { shut: 0.4, folds: 1.0, forms: 0.7, light: 0.02 }, [EYE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true }, [PALE]: { shut: 0.4, light: 0.06 }, [CLAW]: { shut: 0.3 } };
const ROUND = { ...MATS, [SKIN]: { blotch: 0.05, ridge: 0, light: -0.02 } };   // (his skull and his belly are big and round: one flat tone, nothing that follows the little faces they're made of)
exports.comic = {
	big: INK, texel: 0.0027,
	ink: { shut: 0.6, black: 0.50, nicks: 2, folds: 1.7, forms: 1.3, mats: MATS },
	pieces: {
		chest: { nicks: 0, mats: ROUND, hand: (q, S, T) => { trunk(q); calm(q, T); } }, head: { apart: 0.006, long: 0.016, nicks: 0, mats: ROUND, hand: (q, S, T) => { face(q); calm(q, T); } },
		arm_r: { nicks: 1, rings: [[-0.42, 3, 0.05]] }, forearm_r: { apart: 0.006, long: 0.014, nicks: 1, rings: [[-0.43, 2, 0.04], [-0.02, 2, 0.05]] },
		thigh_r: { nicks: 1, rings: [[-0.46, 3, 0.07], [-0.36, 2, 0.05]] }, shin_r: { apart: 0.006, nicks: 0, hand: scales, rings: [[-0.03, 2, 0.05]] },
	},
	//        its dark places, its own colour, where it catches light, (how much it shines by itself): skin, yolk, claw, hair, eye, pupil, mouth, teeth and feathers
	paints: [['5a5872', 'b4b2ba', 'e6e4e0'], ['a35e0a', 'f2ab17', 'ffd84f'], ['1c1720', '3b323b', '6f6268'], ['0d0c13', '24212d', '4a4657'], ['c8c5b0', 'f7f4e4', 'fffef5', 0.5], ['08070b', '0f0d13', '0f0d13'], ['0c060d', '3a1c2e', '6b4460'], ['8d7b50', 'dccd9c', 'f5edcf']],
};
