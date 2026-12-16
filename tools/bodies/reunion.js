// The Family Reunion: six people grown into each other's backs, bent into a wheel that rolls on its arms
// and faces. Origin: the middle; it rolls round X. A sixth of it, in three kinds, each used twice.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, rnd } = require('./sculpt.js');
const { turn, place, face, upperArm, foreArm, openHand } = require('./people.js');

const R = 1.28, STEP = Math.PI / 3;   // (to the middle of their chests; a sixth of the way round)
const on = (a, r, x = 0) => [x, Math.cos(a) * r, -Math.sin(a) * r];   // (a = 0 at the top, going forward)
function member(kind) {
	const s = [], parts = [], A = t => (t - 0.5) * STEP, at = (t, r, x = 0) => on(A(t), r, x);
	s.push(muscle(at(-0.10, R - 0.02), at(0.5, R + 0.10), at(1.10, R - 0.02), 0.24, 0.30, 0.24, DARK, { k: 0.05 }));
	for (const x of [0.05, 0.14]) s.push(muscle(at(-0.15, R - 0.27 + x * 0.4, x), at(0.5, R - 0.27 + x * 0.3, x), at(1.15, R - 0.27 + x * 0.4, x), 0.07, 0.095, 0.07));   // (its back, inside the wheel)
	s.push(...fan(4, at(0.50, R + 0.30, 0.03), at(0.80, R + 0.33, 0.03), at(0.62, R + 0.12, 0.36), at(0.86, R + 0.02, 0.36), [0.05, 0, 0], 0.05, 0.095, 0.05));   // (its breast, outside)
	s.push(...fan(3, at(0.05, R + 0.22, 0.08), at(0.05, R + 0.10, 0.25), at(0.50, R + 0.28, 0.07), at(0.50, R + 0.12, 0.28), [0.02, 0, 0], 0.06, 0.085, 0.05));   // (its belly)
	s.push(...fan(3, at(0.95, R + 0.10, 0.10), at(0.95, R - 0.12, 0.24), at(1.25, R + 0.05, 0.12), at(1.20, R - 0.14, 0.26), [0.03, 0, 0], 0.06, 0.10, 0.06));   // (where it goes into the next one)
	s.push(muscle(at(0.80, R + 0.10, 0.24), null, at(0.84, R + 0.04, 0.42), 0.12, 0.13, 0.12));
	parts.push(skin(s, 0.056, true));
	for (let i = 0; i < 5; i++) { const t = 0.28 + i * 0.085; parts.push(...both(tube(bez(at(t, R - 0.24, 0.10), at(t, R + 0.02, 0.52), at(t + 0.06, R + 0.30, 0.08), 8), [0.016, 0.022, 0.026, 0.027, 0.027, 0.025, 0.022, 0.018, 0.012], 6, BONE, { ao: 0.8 }))); }
	for (let i = 0; i < 5; i++) { const a = A(i / 5 + 0.1); parts.push(spike(on(a, R - 0.30), V.norm([(rnd() - 0.5) * 0.4, -Math.cos(a), Math.sin(a)]), 0.13 + rnd() * 0.06, 0.034, [0, 0, 0], 6, { n: 3 })); }
	// its arms, reaching out to the rim and along the sides
	const limb = (t, x, lean, bend) => {
		const a = A(t), base = on(a, R + 0.02, x * 0.42), dir = r => turn(r)([0, -1, 0]);
		const r1 = [Math.PI - a + bend * 0.6, 0, -x * lean], e = V.add(base, V.mul(dir(r1), 0.46));
		const r2 = [Math.PI - a - bend, 0, x * 0.10], w = V.add(e, V.mul(dir(r2), 0.44));
		parts.push(place(upperArm(0.46, 1.5, 0.034), base, r1), place(foreArm(0.44, 1.5, 0.031), e, r2), place(openHand(1.7, 0.5, 0.10, 0.026), w, r2));
	};
	const arms = [[[0.80, 1, 0.75, 0.5], [0.80, -1, 0.75, -0.7]], [[0.75, 1, 0.55, -0.6], [0.86, -1, 0.85, 0.35]], [[0.82, 1, 0.9, 0.15], [0.74, -1, 0.6, 0.8]]][kind];
	for (const a of arms) limb(...a);
	// its face, looking out of the wheel, leaned to a side
	const fa = A(1.02 + kind * 0.03), head = place(face({ open: [1, 0.5, 0.8][kind], hair: [6, 0, 9][kind], cell: 0.019 }), [0, 0, 0], [Math.PI / 2 * 0.75, 0, [0.35, -0.5, 0.1][kind]], 1.65);
	parts.push(place(head, on(fa, R + 0.34, [0.16, -0.2, 0.05][kind]), [-fa, 0, 0]));
	for (let i = 0; i < 5; i++) parts.push(tatter(on(A(rnd()), R + 0.05, (rnd() > 0.5 ? 1 : -1) * 0.36), 0.35 + rnd() * 0.4, 0.05, [0.04, 0, 0.05]));
	return join(parts);
}
function hub() {   // (their guts meet in the middle, round one heart)
	const s = [], parts = [];
	for (let i = 0; i < 9; i++) { const a = i / 9 * Math.PI * 2, x = (i % 3 - 1) * 0.10; s.push(muscle(on(a, 1.12, x), V.add(on(a + 0.35, 0.65, -x), [0.02, 0, 0]), on(a + 0.5, 0.20, x), 0.085, 0.055, 0.065, i % 3 === 0 ? GUM : MEAT, { tendon: 0.35 })); }
	parts.push(skin(s, 0.042));
	for (let i = 0; i < 6; i++) { const a = (i + 0.5) / 6 * Math.PI * 2; parts.push(tube(bez(on(a, 1.08, 0.08), on(a + 0.2, 0.6, 0.14), on(a + 0.15, 0.24, 0.05), 6), Array(7).fill(0.022), 6, BONE, { ao: 0.7 })); }
	return join(parts);
}
function heart() {
	const s = [muscle([0, 0.10, 0.02], [0, 0.02, 0], [0, -0.20, -0.03], 0.20, 0.29, 0.10, MEAT, { tendon: 0.15 }), muscle([0.06, 0.16, 0], null, [0.12, 0.38, 0.04], 0.07, 0.065, 0.05, GUM), muscle([-0.05, 0.16, 0.05], null, [-0.16, 0.36, -0.02], 0.06, 0.06, 0.045, GUM)];
	for (const x of [1, -1]) s.push(muscle([x * 0.24, 0.10, 0.06 * x], [x * 0.31, -0.05, 0.02], [x * 0.07, -0.22, 0.05], 0.02, 0.026, 0.014, GUM, { k: 0.012 }));
	return skin(s, 0.028);
}
exports.build = () => ({ member_a: member(0), member_b: member(1), member_c: member(2), hub: hub(), heart: heart() });
