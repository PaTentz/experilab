// What the inside of a dead body is made of (DeadBody): torn ends where something came off, holes, guts, lumps. Used by every body of meat,
// each in its own flesh's colours. A torn end and a hole are 10 cm round and face up (Y); a link of gut hangs down from its start.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, skin, tube, spike, bez, tatter, join, rnd } = require('./sculpt.js');

function stump() {   // (its meat pulled out in shreds round a snapped bone)
	const s = [muscle([0, -0.075, 0], null, [0, 0.012, 0], 0.092, 0.094, 0.080, DARK, { k: 0.02 })];
	for (let i = 0; i < 9; i++) {
		const a = i / 9 * Math.PI * 2 + rnd() * 0.3, r = 0.060 + rnd() * 0.018, up = 0.018 + rnd() * 0.055, out = 0.020 + rnd() * 0.045;
		const x = Math.cos(a), z = Math.sin(a);
		s.push(muscle([x * r, -0.07, z * r], [x * (r + 0.012), -0.01, z * (r + 0.012)], [x * (r + out), up, z * (r + out)], 0.034, 0.030, 0.007, MEAT, { k: 0.012, out: [x, 0, z], tendon: 0.45 }));
	}
	s.push(hole([0.012, 0.06, 0.0], [0.004, -0.004, 0.0], 0.046, 0.034, 0.014));
	const parts = [skin(s, 0.0125)];
	parts.push(tube([[0, -0.07, 0], [0.002, 0.02, 0], [0.006, 0.072, 0.003]], [0.026, 0.024, 0.021], 8, BONE, { ao: 0.8, root: 0.4 }));
	for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2 + rnd(); parts.push(spike([0.006 + Math.cos(a) * 0.012, 0.064, 0.003 + Math.sin(a) * 0.012], V.norm([Math.cos(a) * 0.3, 1, Math.sin(a) * 0.3]), 0.018 + rnd() * 0.034, 0.011, [0, 0, 0], 5, { n: 2, root: 0 })); }
	for (let i = 0; i < 4; i++) { const a = rnd() * Math.PI * 2; parts.push(tatter([Math.cos(a) * 0.078, 0.0, Math.sin(a) * 0.078], 0.09 + rnd() * 0.10, 0.018, [Math.cos(a) * 0.05, 0, Math.sin(a) * 0.05])); }
	return join(parts);
}

function wound() {   // (a hole something went into: a ragged lip round the dark)
	const s = [];
	for (let i = 0; i < 8; i++) {
		const a = i / 8 * Math.PI * 2 + rnd() * 0.35, b = a + 0.55 + rnd() * 0.3, r = 0.058 + rnd() * 0.018, h = 0.004 + rnd() * 0.020;
		s.push(muscle([Math.cos(a) * r, -0.012, Math.sin(a) * r], [Math.cos((a + b) / 2) * r * 1.12, h, Math.sin((a + b) / 2) * r * 1.12], [Math.cos(b) * r * 1.25, -0.022, Math.sin(b) * r * 1.25], 0.014, 0.024, 0.009, MEAT, { k: 0.012, out: [0, 1, 0], tendon: 0.35 }));
	}
	s.push(muscle([-0.03, -0.040, 0], null, [0.03, -0.040, 0], 0.044, 0.048, 0.044, DARK, { k: 0.01 }));
	s.push(hole([0, 0.05, 0], [0, -0.022, 0], 0.040, 0.026, 0.012));
	return join([skin(s, 0.0105), spike([0.022, -0.012, 0.012], V.norm([0.5, 1, 0.2]), 0.045, 0.008, [0, 0, 0], 5, { n: 2 }), spike([-0.026, -0.012, -0.006], V.norm([-0.4, 1, -0.5]), 0.034, 0.007, [0, 0, 0], 5, { n: 2 })]);
}

function gut(bend) {   // (one link, 13 cm: its ends meet the next one's)
	const pts = bez([0, 0.012, 0], [bend * 0.055, -0.065, bend * -0.03], [0, -0.142, 0], 9);
	return join([tube(pts, pts.map((_, i) => 0.031 + 0.006 * Math.sin(i * 1.9) - (i === 0 || i === 9 ? 0.008 : 0)), 9, MEAT, { tendon: 0.62, ao: 0.85, dark: 0.0 })]);
}

function lump(n, bone) {   // (a chunk torn out of a muscle: strands that lie side by side, each torn off at its own length)
	const s = [];
	for (let i = 0; i < n; i++) {
		const t = i / n * 6.283 + rnd() * 0.6, r = i % 4 === 0 ? 0.010 : 0.030 + rnd() * 0.014, y = Math.sin(t) * r * 0.75, z = Math.cos(t) * r;
		const left = -0.045 - rnd() * 0.055, right = 0.045 + rnd() * 0.055, off = () => (rnd() - 0.5) * 0.036;
		s.push(muscle([left, y * 1.25 + off(), z * 1.3 + off()], [off() * 0.4, y * 1.1, z * 1.1], [right, y * 1.25 + off(), z * 1.3 + off()], 0.007, 0.021 + rnd() * 0.007, 0.007, i % 4 === 0 ? DARK : MEAT, { k: 0.011, tendon: 0.09 + rnd() * 0.08, out: [0, Math.sin(t), Math.cos(t)] }));
	}
	for (let i = 0; i < 2; i++) { const x = (i - 0.5) * 0.09 + (rnd() - 0.5) * 0.04, t = rnd() * 6.283; s.push(hole([x, Math.sin(t) * 0.075, Math.cos(t) * 0.09], [x * 0.8, Math.sin(t) * 0.022, Math.cos(t) * 0.026], 0.020, 0.012, 0.007)); }
	const parts = [skin(s, 0.0088)];
	if (bone) { const p = [[-0.085, 0.004, 0.006], [0, 0, 0], [0.098, 0.012, -0.004]]; parts.push(tube(p, [0.013, 0.012, 0.013], 7, BONE, { ao: 0.8 })); for (const e of [0, 2]) for (let i = 0; i < 3; i++) parts.push(spike(p[e], V.norm([e - 1, (rnd() - 0.5) * 0.7, (rnd() - 0.5) * 0.7]), 0.022 + rnd() * 0.014, 0.008, [0, 0, 0], 5, { n: 2, root: 0 })); }
	return join(parts);
}

exports.build = () => ({ stump: stump(), wound: wound(), gut_1: gut(1), gut_2: gut(-1), lump_1: lump(9, 0), lump_2: lump(8, 1), lump_3: lump(12, 0) });
