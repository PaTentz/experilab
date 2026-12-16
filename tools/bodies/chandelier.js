// The Chandelier: somebody's upper half hanging head down from the ceiling by its own guts, eight arms
// round its ribs, the fingertips burning. The middle of its ribs is the origin.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, rnd } = require('./sculpt.js');
const { place, face, ballMesh, upperArm, foreArm, openHand, flames } = require('./people.js');

const W = 1.75;   // (how much bigger than a person)
function core() {
	const s = [
		muscle([0, 0.60, 0], [0, 0.20, 0], [0, -0.34, 0], 0.25, 0.33, 0.28, DARK, { k: 0.05 }),
		muscle([0.05, 0.62, 0.27], null, [0.05, -0.40, 0.25], 0.06, 0.075, 0.06),   // (beside its spine)
	];
	for (let i = 0; i < 9; i++) {   // (a torn skirt of meat round its open waist, and the muscles that hold its arms)
		const a = i / 8 * Math.PI, x = Math.sin(a), z = Math.cos(a);
		s.push(muscle([x * 0.30, 0.50, z * 0.29], [x * 0.36, 0.64, z * 0.35], [x * 0.33, 0.80 + rnd() * 0.10, z * 0.32], 0.07, 0.06, 0.03, MEAT, { out: [x, 0, z] }));
		s.push(muscle([x * 0.24, -0.46, z * 0.22], [x * 0.42, -0.30, z * 0.40], [x * 0.35, 0.02, z * 0.33], 0.06, 0.10, 0.045, MEAT, { out: [x, 0, z] }));
	}
	s.push(muscle([0.05, -0.40, 0.04], null, [0.04, -0.66, 0.0], 0.09, 0.08, 0.075), muscle([0, -0.36, 0], null, [0, -0.66, 0], 0.10, 0.085, 0.08, DARK));   // (its neck)
	s.push(hole([0, 0.62, 0], [0, 1.0, 0], 0.17, 0.26, 0.04));
	const parts = [skin(s, 0.034, true)];
	for (let i = 0; i < 6; i++) { const y = 0.46 - i * 0.105, r = 0.345 + 0.03 * Math.sin(i / 5 * Math.PI); parts.push(...both(tube(bez([0.04, y + 0.03, r * 0.98], [r * 1.5, y + 0.02, r * 0.4], [r * 0.55, y - 0.08, -r * 0.98], 10), [0.018, 0.024, 0.027, 0.028, 0.028, 0.027, 0.026, 0.024, 0.02, 0.016, 0.010], 7, BONE, { ao: 0.8 }))); }
	for (let i = 0; i < 8; i++) parts.push(spike([0, 0.58 - i * 0.125, 0.33], V.norm([(rnd() - 0.5) * 0.3, -0.4, 1]), 0.11 + (i % 2) * 0.04, 0.03, [0, -0.03, 0]));
	for (let i = 0; i < 4; i++) parts.push(tube([[0, 0.60 + i * 0.085, 0.20], [0, 0.655 + i * 0.085, 0.20]], [0.052, 0.044], 8, BONE, { ao: 0.7 }));   // (its spine goes on a little)
	for (let i = 0; i < 10; i++) { const a = rnd() * 6.28; parts.push(tatter([Math.sin(a) * 0.34, 0.1 - rnd() * 0.5, Math.cos(a) * 0.34], 0.35 + rnd() * 0.5, 0.045, [Math.sin(a) * 0.05, 0, Math.cos(a) * 0.05])); }
	return join(parts);
}
function gut() {   // (1.5 m of it, plaited; the ends meet the next one)
	const L = 1.5, n = 36, parts = [];
	for (let k = 0; k < 3; k++) {
		const pts = [], rad = [];
		for (let i = 0; i <= n; i++) { const t = i / n, a = t * Math.PI * 4 + k * Math.PI * 2 / 3; pts.push([Math.sin(a) * 0.052, t * L, Math.cos(a) * 0.052]); rad.push(0.050 + 0.010 * Math.sin(t * Math.PI * 2 * 9 + k * 2)); }
		parts.push(tube(pts, rad, 8, GUM, { ao: 0.85, tendon: 0.5, up: [0, 0, 1] }));
	}
	return join(parts);
}
exports.build = () => {
	const hand = openHand(W * 1.15, 0.3, 0);
	const wax = [];   // (wax run down its hands)
	for (let i = 0; i < 7; i++) { const x = (i - 3) * 0.024, y = -0.03 - rnd() * 0.12; wax.push(tube([[x, y - 0.10, 0.055], [x * 1.1, y, 0.062], [x * 1.15, y + 0.10 + rnd() * 0.12, 0.060]], [0.004, 0.015, 0.011], 6, GUM, { tendon: 1, ao: 1 })); }
	return {
		core: core(), gut: gut(),
		head: place(face({ open: 1, long: 1.1, hair: 10, eyes: false, cell: 0.0145 }), [0, 0, 0], [0, 0, 0], 2.0),
		eyes: join(both(place(ballMesh([0.046, 0.026, -0.108], 0.0165), [0, 0, 0], [0, 0, 0], 2.0))),
		arm: join([upperArm(0.85, W, 0.032), tatter([0.04, -0.3, 0.06], 0.4, 0.04)]),
		forearm: join([foreArm(0.85, W, 0.030), tatter([0.02, -0.25, 0.05], 0.35, 0.035)]),
		hand: join([hand, ...wax]),
		flames: flames(hand.tips.map(t => V.add(t, [0, -0.012, 0])), 0.46),
	};
};
