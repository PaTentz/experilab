// Parts of people, for enemies made of them: a face, an arm, an open hand. Each at the origin, human
// size times `size`; place() puts one where it goes.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, flipX, rnd } = require('./sculpt.js');

function turn(r) {   // (rotation round X, then Y, then Z)
	const [a, b, c] = r, [cx, sx, cy, sy, cz, sz] = [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b), Math.cos(c), Math.sin(c)];
	return v => { let [x, y, z] = v; [y, z] = [y * cx - z * sx, y * sx + z * cx]; [x, z] = [x * cy + z * sy, -x * sy + z * cy]; [x, y] = [x * cz - y * sz, x * sz + y * cz]; return [x, y, z]; };
}
function place(m, at = [0, 0, 0], rot = [0, 0, 0], size = 1) {
	const t = turn(rot);
	return { P: m.P.map(p => V.add(V.mul(t(p), size), at)), N: m.N.map(t), UV: m.UV.map(u => [u[0] * size, u[1] * size]), C: m.C, idx: m.idx };
}
// Looks along -Z, its middle at the origin, about 0.30 tall. open: how far its mouth gapes (0..1).
function face({ open = 0.7, cell = 0.0155, long = 1, hair = 0, eyes = true } = {}) {
	const d = open * 0.075, s = [
		muscle([0, 0.045, 0.045], [0, 0.09, 0.0], [0, 0.02, -0.06], 0.092, 0.108, 0.085, MEAT, { tendon: 0.7 }),
		muscle([0, 0.01, -0.07], null, [0, -0.065 * long, -0.095], 0.066, 0.062, 0.045, BONE, { k: 0.02 }),
		muscle([0.012, 0.07, -0.105], [0.05, 0.078, -0.10], [0.095, 0.035, -0.045], 0.02, 0.026, 0.018, BONE, { k: 0.014 }),
		muscle([0.03, -0.008, -0.11], [0.08, -0.016, -0.08], [0.095, 0.0, 0.0], 0.015, 0.020, 0.017, BONE, { k: 0.012 }),
		muscle([0.083, -0.012, -0.02], [0.078, -0.08 - d * 0.5, -0.035], [0.06, -0.13 - d, -0.05], 0.018, 0.023, 0.012, MEAT, { k: 0.012 }),
		muscle([0.045, -0.02, -0.105], [0.052, -0.07 - d * 0.5, -0.095], [0.04, -0.125 - d, -0.095], 0.010, 0.013, 0.008, MEAT, { k: 0.01 }),
		muscle([0, 0.02, -0.125], null, [0, -0.02, -0.14], 0.012, 0.018, 0.013, MEAT, { k: 0.012 }),
		muscle([0.072, -0.12 - d, 0.0], [0.066, -0.155 - d, -0.055], [0.0, -0.158 - d, -0.115], 0.018, 0.025, 0.022, BONE, { k: 0.012 }),
		muscle([0.015, -0.05, 0.05], null, [0.03, -0.16, 0.05], 0.05, 0.05, 0.035),
		hole([0.044, 0.028, -0.095], [0.052, 0.026, -0.16], 0.026, 0.024, 0.011),
		hole([0, -0.09 - d * 0.55, -0.02], [0, -0.10 - d * 0.6, -0.17], 0.034 + d * 0.25, 0.034 + d * 0.35, 0.014),
	];
	const parts = [skin(s, cell, true)];
	for (let i = 0; i < 4; i++) parts.push(...both(spike([0.007 + i * 0.0125, -0.058 * long - 0.005, -0.122 + i * i * 0.0035], [0.04, -1, 0], 0.030, 0.0068, [0, 0, 0], 5, { n: 2 })), ...both(spike([0.007 + i * 0.012, -0.142 - d, -0.122 + i * i * 0.0035], [0.04, 1, 0], 0.027, 0.0064, [0, 0, 0], 5, { n: 2 })));
	for (let i = 0; i < hair; i++) { const a = (i / hair - 0.5) * 4.4, r = 0.10; parts.push(tatter([Math.sin(a) * r, 0.075 + rnd() * 0.04, Math.cos(a) * r * 0.9], 0.18 + rnd() * 0.22, 0.016, [Math.sin(a) * 0.04, 0, 0.04])); }
	if (eyes) parts.push(...both(ballMesh([0.046, 0.026, -0.105], 0.0155)));
	return join(parts);
}
function ballMesh(c, r) { return tube([-1, -0.7, 0, 0.7, 1].map(t => V.add(c, [0, 0, t * r])), [0.002, 0.72 * r, r, 0.72 * r, 0.002], 8, BONE, { ao: 0.9 }); }
// Hangs straight down from its shoulder, `l` long, thin.
function upperArm(l, w = 1, cell = 0.024) {
	const s = [
		muscle([0, 0.01, 0], null, [0, -l, 0], 0.050 * w, 0.042 * w, 0.036 * w, DARK),
		ball([0, 0, 0], 0.075 * w), muscle([0.03 * w, 0.05 * w, 0], [0.055 * w, -l * 0.2, 0], [0.02, -l * 0.6, 0], 0.045 * w, 0.058 * w, 0.02 * w),
		...fan(2, [-0.03 * w, 0.02, -0.035 * w], [0.03 * w, 0.02, -0.035 * w], [-0.012 * w, -l * 0.96, -0.026 * w], [0.015 * w, -l * 0.96, -0.02 * w], [0, 0, -0.03 * w], 0.032 * w, 0.048 * w, 0.018 * w, { out: [0, 0, -1], k: 0.02 }),
		...fan(2, [-0.03 * w, 0.02, 0.035 * w], [0.03 * w, 0.02, 0.035 * w], [-0.012 * w, -l * 0.98, 0.03 * w], [0.015 * w, -l * 0.98, 0.028 * w], [0, 0.02, 0.03 * w], 0.032 * w, 0.050 * w, 0.018 * w, { out: [0, 0, 1], k: 0.02 }),
		ball([0, -l, 0.018 * w], 0.038 * w, BONE, { k: 0.016 }),
	];
	return skin(s, cell);
}
function foreArm(l, w = 1, cell = 0.021) {
	const s = [
		muscle([0, 0, 0], null, [0, -l, 0], 0.036 * w, 0.030 * w, 0.026 * w, DARK),
		muscle([0, 0.01, 0.022 * w], null, [0, -l, 0.008 * w], 0.026 * w, 0.017 * w, 0.02 * w, BONE, { k: 0.01 }),
		...fan(3, [-0.035 * w, 0.01, -0.015 * w], [0.038 * w, 0.01, -0.015 * w], [-0.018 * w, -l * 0.98, -0.012 * w], [0.02 * w, -l * 0.98, -0.012 * w], [0, l * 0.14, -0.026 * w], 0.027 * w, 0.040 * w, 0.009 * w, { out: [0, 0, -1], tendon: 0.45, k: 0.014 }),
	];
	return skin(s, cell);
}
// An open hand, its fingers on along -Y from its wrist, a little curled toward -Z. tips: where they end.
function openHand(w = 1, curl = 0.35, claw = 0.07, cell = 0.0165) {
	const s = [muscle([0, 0.01, 0], null, [0, -0.085 * w, 0], 0.030 * w, 0.042 * w, 0.035 * w, MEAT, { k: 0.02 }), muscle([-0.03 * w, -0.075 * w, 0], null, [0.034 * w, -0.08 * w, 0], 0.026 * w, 0.028 * w, 0.026 * w, MEAT, { k: 0.02 })], parts = [], tips = [];
	const one = (k, way, l, th) => {
		const a = V.add(k, V.mul(way, l * 0.48)), b = V.add(a, V.mul(V.norm(V.add(way, [0, 0, -curl * 1.5])), l * 0.52));
		s.push(muscle(k, null, a, th * 1.1, th, th * 0.95, MEAT, { k: 0.009, tendon: 0.5, out: [0, 0, 1] }), muscle(a, null, b, th * 0.95, th * 0.85, th * 0.7, MEAT, { k: 0.008, tendon: 0.5, out: [0, 0, 1] }), ball(a, th * 1.06, BONE, { k: 0.008 }));
		if (claw > 0) parts.push(spike(b, V.norm(V.add(way, [0, 0, -curl * 2])), claw * w, th * 0.7, [0, 0, -claw * 0.4], 6, { n: 3 }));
		tips.push(b);
	};
	for (let i = 0; i < 4; i++) { const t = (i - 1.5) / 1.5; one([t * 0.037 * w, -0.092 * w, 0], V.norm([t * 0.30, -1, -curl * 0.35]), (0.15 - Math.abs(t - 0.1) * 0.028) * w, 0.0135 * w); }
	one([-0.04 * w, -0.035 * w, -0.005], V.norm([-0.85, -0.6, -curl * 0.6]), 0.115 * w, 0.0155 * w);
	const m = join([skin(s, cell), ...parts]);
	m.tips = tips;
	return m;
}
// A short flame standing on each of `at` (candle_flame.gdshader turns them to you): x, y of UV = which corner.
function flames(at, size) {
	const m = { P: [], N: [], UV: [], C: [], idx: [] };
	for (const p of at) { const b = m.P.length, k = rnd(); for (const [u, v] of [[-1, 0], [1, 0], [1, 1], [-1, 1]]) { m.P.push(p); m.N.push([0, 1, 0]); m.UV.push([u, v]); m.C.push([k, size, 0, 1]); } m.idx.push(b, b + 1, b + 2, b, b + 2, b + 3); }
	return m;
}
module.exports = { turn, place, face, ballMesh, upperArm, foreArm, openHand, flames };
