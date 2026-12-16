// The Headsman: four metres of butcher with no head. It carries its own by the hair, and a blade made of
// somebody's hip and back. Trunk pieces where they are when it stands; limbs hang down from their joints.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, flipX, rnd } = require('./sculpt.js');

const PIVOT = { Hips: [0, 1.80, 0], Belly: [0, 1.95, 0.02], Chest: [0, 2.45, 0.05] };
const LEN = { arm: 0.86, forearm: 0.84, thigh: 0.86, shin: 0.80 };

function chest() {
	const s = [
		muscle([0, 2.40, 0.05], [0, 2.80, 0.06], [0, 3.15, 0.08], 0.42, 0.52, 0.40, DARK, { k: 0.06 }),
		...fan(4, [0.04, 2.62, -0.34], [0.05, 3.10, -0.30], [0.70, 2.98, -0.10], [0.72, 3.20, -0.05], [0.02, 0.02, -0.16], 0.06, 0.125, 0.07),   // (its breast)
		...fan(5, [0.03, 2.55, 0.46], [0.10, 3.36, 0.20], [0.70, 3.00, 0.16], [0.76, 3.26, 0.04], [0.06, 0.06, 0.12], 0.07, 0.135, 0.07),      // (its back, hunched)
		...fan(3, [0.10, 3.38, 0.10], [0.14, 3.34, -0.10], [0.80, 3.28, 0.04], [0.80, 3.22, -0.08], [0, 0.10, 0], 0.09, 0.13, 0.08),            // (the slope of its shoulders)
		...fan(4, [0.44, 2.36, 0.10], [0.36, 2.34, -0.22], [0.62, 2.92, 0.06], [0.56, 2.86, -0.16], [0.07, 0, 0], 0.05, 0.085, 0.05),
		muscle([0.07, 2.50, 0.50], null, [0.07, 3.30, 0.34], 0.08, 0.11, 0.08),
		// what's left of its neck: a ring of cut meat round a hole
		...Array.from({ length: 5 }, (_, i) => { const a = i / 4 * Math.PI; return muscle([Math.sin(a) * 0.26, 3.22, 0.04 + Math.cos(a) * 0.24], null, [Math.sin(a) * 0.185, 3.56 + rnd() * 0.07, 0.02 + Math.cos(a) * 0.18], 0.09, 0.085, 0.05, MEAT, { out: [Math.sin(a), 0, Math.cos(a)] }); }),
		hole([0, 3.45, -0.06], [0, 3.85, -0.08], 0.07, 0.12, 0.02),
	];
	const parts = [skin(s, 0.047, true)];
	for (let i = 0; i < 4; i++) parts.push(tube([[0, 3.38 + i * 0.085, 0.10 - i * 0.012], [0, 3.44 + i * 0.085, 0.095 - i * 0.012]], [0.075, 0.062], 8, BONE, { ao: 0.8 }));   // (its neck bone stands out of it)
	parts.push(spike([0.01, 3.70, 0.06], V.norm([0.1, 1, -0.15]), 0.16, 0.055, [0.02, 0, 0], 7, { n: 3 }));
	for (let i = 0; i < 5; i++) parts.push(...both(tube(bez([0.10, 2.50 + i * 0.09, -0.46 - i * 0.012], [0.36, 2.52 + i * 0.09, -0.50], [0.52, 2.66 + i * 0.085, -0.16], 7), [0.02, 0.027, 0.03, 0.031, 0.03, 0.028, 0.022, 0.012], 7, BONE, { ao: 0.75 })));   // (ribs showing under its breast)
	for (let i = 0; i < 6; i++) parts.push(spike([(rnd() - 0.5) * 0.03, 2.55 + i * 0.14, 0.60 - i * 0.045], V.norm([(rnd() - 0.5) * 0.3, 0.45, 1]), 0.16 + (i % 2) * 0.05, 0.045, [0, 0.04, 0]));
	// hooks through its shoulders, scraps on them
	for (const sx of [1, -1]) parts.push(tatter([sx * 0.62, 3.02, 0.22], 0.75, 0.09, [0.03 * sx, 0, 0.10]), tatter([sx * 0.40, 2.80, 0.48], 0.9, 0.10, [0, 0, 0.12]));
	return join(parts, PIVOT.Chest);
}
function belly() {   // (a heavy belly, opened once and grown shut badly)
	const s = [
		muscle([0, 1.90, 0.04], [0, 2.15, -0.06], [0, 2.50, 0.04], 0.36, 0.46, 0.42, DARK, { k: 0.06 }),
		...fan(5, [0.05, 2.56, -0.36], [0.46, 2.50, -0.02], [0.06, 1.82, -0.40], [0.40, 1.84, 0.02], [0.05, 0, -0.10], 0.07, 0.125, 0.07),
		...fan(3, [0.44, 2.48, 0.14], [0.10, 2.50, 0.42], [0.36, 1.86, 0.16], [0.08, 1.86, 0.34], [0.05, 0, 0.05], 0.07, 0.11, 0.07),
		muscle([-0.22, 1.98, -0.36], [0, 1.94, -0.56], [0.22, 1.98, -0.36], 0.12, 0.17, 0.12, MEAT, { tendon: 0.6, k: 0.09, out: [0, 0, -1] }),   // (it hangs over its belt)
		muscle([-0.20, 2.22, -0.38], [0, 2.22, -0.54], [0.20, 2.22, -0.38], 0.13, 0.17, 0.13, MEAT, { tendon: 0.6, k: 0.09, out: [0, 0, -1] }),
	];
	const parts = [skin(s, 0.045, true)];
	for (let i = 0; i < 6; i++) { const y = 2.02 + i * 0.075; parts.push(tube(bez([-0.13, y + (rnd() - 0.5) * 0.03, -0.60], [0, y, -0.80], [0.13, y + (rnd() - 0.5) * 0.04, -0.60], 6), Array(7).fill(0.0125), 5, DARK, { dark: 0.4, ao: 0.6 })); }   // (stitches)
	return join(parts, PIVOT.Belly);
}
function hips() {
	const s = [
		muscle([-0.30, 1.80, 0.02], null, [0.30, 1.80, 0.02], 0.26, 0.28, 0.26, DARK),
		...fan(4, [0.10, 1.96, 0.28], [0.36, 1.98, -0.06], [0.30, 1.52, 0.24], [0.46, 1.56, -0.04], [0.06, 0.02, 0.06], 0.08, 0.15, 0.09),
		muscle([0.10, 1.98, -0.28], null, [0.28, 1.58, -0.18], 0.09, 0.13, 0.08),
	];
	const parts = [skin(s, 0.048, true)];
	// its apron: strips of skin, tied round it
	parts.push(tube(Array.from({ length: 17 }, (_, i) => { const a = i / 16 * Math.PI * 2; return [Math.sin(a) * 0.475, 1.93 + Math.sin(a * 3) * 0.015, -Math.cos(a) * 0.40 - 0.02]; }), Array(17).fill(0.035), 7, MEAT, { dark: 0.6, ao: 0.6 }));
	for (let i = 0; i < 9; i++) { const x = (i - 4) * 0.095; parts.push(tatter([x, 1.93, -0.44 + x * x * 0.5], 0.95 + rnd() * 0.35, 0.095, [x * 0.25, 0, -0.05])); }
	for (let i = 0; i < 5; i++) { const a = (i - 2) * 0.45; parts.push(tatter([Math.sin(a) * 0.46, 1.92, 0.36 * Math.cos(a)], 0.6 + rnd() * 0.4, 0.09, [Math.sin(a) * 0.1, 0, 0.1])); }
	// a ring of hands and a small skull on its belt
	for (const x of [-0.36, 0.30]) { const c = [x, 1.82, -0.40]; parts.push(tube([V.add(c, [0, 0.12, 0]), c, V.add(c, [0, -0.12, 0])], [0.03, 0.05, 0.055], 7, MEAT, { tendon: 0.4 })); for (let k = 0; k < 4; k++) parts.push(spike(V.add(c, [(k - 1.5) * 0.028, -0.12, 0]), V.norm([(k - 1.5) * 0.15, -1, -0.1]), 0.15, 0.017, [0, 0, 0.04], 5, { kind: MEAT, tendon: 0.5 })); }
	return join(parts, PIVOT.Hips);
}
function arm() {
	const L = LEN.arm;
	const s = [
		muscle([0, 0.02, 0], null, [0, -L, 0], 0.13, 0.11, 0.09, DARK),
		ball([0.02, 0.02, 0], 0.20), muscle([0.06, 0.12, 0], [0.16, -0.16, 0], [0.05, -L * 0.62, 0], 0.12, 0.16, 0.05, MEAT, { out: [1, 0, 0] }),
		...fan(3, [-0.09, 0.06, -0.09], [0.08, 0.06, -0.10], [-0.03, -L * 0.96, -0.07], [0.05, -L * 0.96, -0.05], [0, 0, -0.08], 0.08, 0.125, 0.045, { out: [0, 0, -1] }),
		...fan(3, [-0.09, 0.06, 0.10], [0.09, 0.06, 0.09], [-0.03, -L * 0.98, 0.08], [0.05, -L * 0.98, 0.07], [0, 0.04, 0.09], 0.08, 0.13, 0.045, { out: [0, 0, 1] }),
		ball([0, -L, 0.05], 0.085, BONE, { k: 0.03 }),
	];
	return join([skin(s, 0.043), tatter([0.1, -0.35, 0.1], 0.5, 0.06, [0, 0, 0.1])]);
}
function forearm() {
	const L = LEN.forearm;
	const s = [
		muscle([0, 0, 0], null, [0, -L, 0], 0.09, 0.08, 0.07, DARK),
		...fan(4, [-0.09, 0.04, -0.06], [0.10, 0.04, -0.05], [-0.045, -L * 0.98, -0.04], [0.055, -L * 0.98, -0.035], [0, 0.14, -0.09], 0.07, 0.115, 0.024, { out: [0, 0, -1], tendon: 0.4, k: 0.028 }),
		...fan(3, [-0.08, 0.02, 0.07], [0.09, 0.02, 0.07], [-0.04, -L * 0.98, 0.04], [0.05, -L * 0.98, 0.04], [0, 0.12, 0.07], 0.06, 0.10, 0.022, { out: [0, 0, 1], tendon: 0.4, k: 0.028 }),
	];
	const parts = [skin(s, 0.038)];
	for (let i = 0; i < 4; i++) parts.push(tube(Array.from({ length: 11 }, (_, k) => { const a = k / 10 * Math.PI * 2; return [Math.sin(a) * 0.125, -0.42 - i * 0.055 + Math.sin(a + i) * 0.01, Math.cos(a) * 0.115]; }), Array(11).fill(0.02), 6, DARK, { dark: 0.7, ao: 0.55 }));   // (straps)
	return join(parts);
}
function fist() {   // (origin: its wrist; closed round something that runs along X)
	const s = [muscle([0, 0.02, 0], null, [0, -0.14, 0], 0.08, 0.10, 0.10, DARK, { k: 0.03 })], parts = [];
	for (let i = 0; i < 4; i++) {
		const x = (i - 1.5) * 0.068;
		s.push(muscle([x, -0.10, -0.07], [x, -0.17, -0.14], [x, -0.26, -0.06], 0.042, 0.046, 0.038, MEAT, { k: 0.015, out: [0, 0, -1], tendon: 0.4 }));
		s.push(muscle([x, -0.26, -0.06], [x, -0.29, 0.01], [x, -0.22, 0.07], 0.038, 0.038, 0.03, MEAT, { k: 0.015, out: [0, -1, 0], tendon: 0.4 }));
	}
	s.push(muscle([0.10, -0.08, 0.04], [0.14, -0.18, 0.06], [0.03, -0.24, 0.10], 0.045, 0.048, 0.034, MEAT, { k: 0.015 }));
	return join([skin(s, 0.028), ...parts]);
}
function thigh() {
	const L = LEN.thigh;
	const s = [
		muscle([0, 0, 0], null, [0, -L, 0], 0.15, 0.12, 0.09, DARK),
		...fan(4, [-0.12, 0.06, -0.10], [0.14, 0.05, -0.08], [-0.04, -L * 0.96, -0.07], [0.05, -L * 0.96, -0.07], [0.01, 0.06, -0.11], 0.10, 0.145, 0.05, { out: [0, 0, -1] }),
		...fan(3, [-0.10, 0.04, 0.14], [0.12, 0.05, 0.13], [-0.05, -L * 0.98, 0.07], [0.05, -L * 0.98, 0.07], [0.01, 0.07, 0.10], 0.10, 0.135, 0.04, { out: [0, 0, 1] }),
		muscle([0.15, 0.05, 0.02], [0.18, -0.30, 0.01], [0.07, -L * 0.9, 0], 0.11, 0.14, 0.04, MEAT, { out: [1, 0, 0] }),
		ball([0, -L, -0.07], 0.085, BONE, { k: 0.03 }),
	];
	return join([skin(s, 0.047)]);
}
function shin() {
	const L = LEN.shin;
	const s = [
		muscle([0, 0, 0], null, [0, -L, 0], 0.085, 0.07, 0.065, DARK),
		muscle([0, 0, -0.07], [0, -L * 0.5, -0.075], [0, -L, -0.03], 0.065, 0.045, 0.05, BONE, { k: 0.02 }),
		...fan(3, [-0.08, 0.02, 0.08], [0.09, 0.02, 0.08], [-0.02, -L * 0.85, 0.09], [0.025, -L * 0.85, 0.09], [0, 0.18, 0.08], 0.07, 0.115, 0.025, { out: [0, 0, 1], tendon: 0.4, k: 0.03 }),
		muscle([0.085, 0, 0], [0.10, -L * 0.3, 0], [0.04, -L * 0.96, 0], 0.055, 0.075, 0.025, MEAT, { out: [1, 0, 0], tendon: 0.45, k: 0.03 }),
		muscle([-0.08, 0, 0], [-0.09, -L * 0.3, 0], [-0.04, -L * 0.96, 0], 0.055, 0.07, 0.025, MEAT, { out: [-1, 0, 0], tendon: 0.45, k: 0.03 }),
	];
	return join([skin(s, 0.038)]);
}
function foot() {   // (origin: its ankle, 0.14 over the floor)
	const s = [muscle([0, 0.02, 0.05], [0, 0.02, -0.10], [0, -0.08, -0.26], 0.10, 0.11, 0.065, MEAT, { k: 0.03, tendon: 0.4, out: [0, 1, 0] }), ball([0, -0.05, 0.10], 0.085)], parts = [];
	for (let i = 0; i < 5; i++) { const x = (i - 2) * 0.055; s.push(muscle([x, -0.08, -0.24], null, [x * 1.35, -0.10, -0.40 + Math.abs(x) * 0.5], 0.045, 0.04, 0.034, MEAT, { k: 0.014, out: [0, 1, 0] })); parts.push(spike([x * 1.35, -0.08, -0.42 + Math.abs(x) * 0.5], V.norm([x, -0.2, -1]), 0.07, 0.026, [0, -0.03, 0], 6, { n: 3 })); }
	return join([skin(s, 0.03), ...parts]);
}
function blade() {   // (origin: the grip; it reaches out along -Z, its edge toward +X and -X alike; 3.0 m)
	const s = [
		muscle([0, 0, 0.42], null, [0, 0, -0.70], 0.045, 0.04, 0.06, BONE, { k: 0.03 }),   // (a thigh bone for a handle)
		ball([0, 0, 0.44], 0.085, BONE), ball([0.05, 0, -0.68], 0.085, BONE), ball([-0.06, 0, -0.70], 0.08, BONE),
	];
	const parts = [skin(s, 0.030)];
	// the slab: wide, thin, its ends broken
	const w = [0.10, 0.22, 0.30, 0.31, 0.29, 0.33, 0.37, 0.40, 0.40, 0.33, 0.13], z0 = -0.62;
	parts.push(tube(w.map((_, i) => [0.04 * Math.sin(i * 1.3), 0, z0 - i * 0.232]), w, 14, BONE, { flat: 0.17, up: [0, 1, 0], ao: 0.85 }));
	parts.push(tube(w.map((_, i) => [0.04 * Math.sin(i * 1.3) + 0.02, 0.0, z0 + 0.02 - i * 0.225]), w.map((x, i) => x * 0.35), 9, BONE, { flat: 0.75, up: [0, 1, 0], ao: 0.6 }));   // (a ridge down its middle)
	for (let i = 0; i < 11; i++) for (const side of [1, -1]) {   // (teeth set along both edges)
		const k = 0.9 + i * 0.82, a = Math.floor(k), f = k - a; if (a + 1 >= w.length) continue;
		const r = w[a] + (w[a + 1] - w[a]) * f, z = z0 - k * 0.232;
		parts.push(spike([side * r * 0.93, 0, z], V.norm([side, (rnd() - 0.5) * 0.3, -0.5]), 0.14 + rnd() * 0.12, 0.034, [0, 0, 0.03], 6, { n: 3, root: 0.9 }));
	}
	for (let i = 0; i < 6; i++) parts.push(tube(Array.from({ length: 9 }, (_, k) => { const a = k / 8 * Math.PI * 2; return [Math.sin(a) * 0.075, Math.cos(a) * 0.07, 0.12 - i * 0.05]; }), Array(9).fill(0.016), 5, DARK, { dark: 0.6, ao: 0.6 }));
	parts.push(tatter([0.18, -0.03, -1.3], 0.5, 0.05), tatter([-0.2, -0.03, -2.1], 0.65, 0.06), tatter([0.1, -0.03, -2.6], 0.4, 0.05), tatter([0, -0.05, 0.35], 0.6, 0.05));
	return join(parts);
}
function head() {   // (origin: the knot of hair it's held by; the face 0.42 under it, looking along -Z)
	const c = [0, -0.62, 0], o = p => V.add(p, c);
	const s = [
		muscle(o([0, 0.06, 0.06]), o([0, 0.13, 0.0]), o([0, 0.02, -0.10]), 0.20, 0.235, 0.17, MEAT, { tendon: 0.6 }),
		muscle(o([0, 0.02, -0.12]), null, o([0, -0.12, -0.17]), 0.13, 0.12, 0.085, BONE, { k: 0.03 }),
		muscle(o([0.02, 0.13, -0.20]), o([0.10, 0.15, -0.19]), o([0.19, 0.07, -0.08]), 0.04, 0.05, 0.035, BONE, { k: 0.025 }),
		muscle(o([0.06, 0.0, -0.21]), o([0.15, -0.02, -0.15]), o([0.19, 0.0, 0.0]), 0.03, 0.04, 0.035, BONE, { k: 0.02 }),
		muscle(o([0.16, -0.02, -0.03]), o([0.15, -0.16, -0.06]), o([0.12, -0.26, -0.08]), 0.035, 0.045, 0.025, MEAT, { k: 0.02 }),
		muscle(o([0, 0.06, -0.24]), null, o([0, -0.03, -0.27]), 0.026, 0.035, 0.028, MEAT, { k: 0.02 }),
		muscle(o([0.14, -0.23, 0.02]), o([0.13, -0.30, -0.10]), o([0.0, -0.31, -0.22]), 0.035, 0.05, 0.045, BONE, { k: 0.02 }),   // (its jaw, hanging open)
		muscle(o([0.04, -0.06, 0.10]), null, o([0.07, -0.30, 0.10]), 0.09, 0.10, 0.06, MEAT),   // (the stump of its neck)
		hole(o([0.085, 0.055, -0.19]), o([0.10, 0.055, -0.30]), 0.048, 0.045, 0.02),
		hole(o([0, -0.17, -0.06]), o([0, -0.20, -0.32]), 0.07, 0.075, 0.03),
	];
	const parts = [skin(s, 0.024, true)];
	for (let i = 0; i < 5; i++) parts.push(...both(spike(o([0.015 + i * 0.026, -0.115 + i * i * 0.002, -0.235 + i * i * 0.006]), [0.05, -1, 0], 0.055 + (i === 2 ? 0.04 : 0), 0.014, [0, 0, 0], 5, { n: 3 })), ...both(spike(o([0.015 + i * 0.025, -0.28 + i * 0.004, -0.235 + i * i * 0.006]), [0.05, 1, 0], 0.05 + (i === 2 ? 0.03 : 0), 0.013, [0, 0, 0], 5, { n: 3 })));
	for (let i = 0; i < 16; i++) {   // (its hair, pulled up into the fist)
		const a = i / 16 * Math.PI * 2, r = 0.17 + rnd() * 0.04, from = o([Math.sin(a) * r, 0.16 + rnd() * 0.06, Math.cos(a) * r * 0.9]);
		parts.push(tube(bez(from, V.add(V.lerp(from, [0, 0, 0], 0.45), [Math.sin(a) * 0.03, 0.05, Math.cos(a) * 0.03]), [(rnd() - 0.5) * 0.04, 0.02, (rnd() - 0.5) * 0.04], 6), [0.022, 0.019, 0.016, 0.014, 0.013, 0.013, 0.012], 5, DARK, { dark: 0.9, ao: 0.7 }));
	}
	for (let i = 0; i < 12; i++) { const a = 0.6 + i / 11 * (Math.PI * 2 - 1.2) + Math.PI; const from = o([Math.sin(a) * 0.205, 0.08 + rnd() * 0.06, Math.cos(a) * -0.19]); parts.push(tatter(from, 0.35 + rnd() * 0.25, 0.028, [Math.sin(a) * 0.05, 0, 0.05])); }
	parts.push(tatter(o([0.03, -0.3, 0.1]), 0.4, 0.035), tatter(o([-0.05, -0.28, 0.12]), 0.55, 0.04), tube([[0, 0, 0], [0, -0.30, 0.0], [0.01, -0.46, 0.02]].map(p => o(V.add(p, [0, -0.1, 0.1]))), [0.05, 0.042, 0.018], 8, BONE, { ao: 0.7 }));
	return join(parts);
}
function ball3(c, r) { return tube([-1, -0.7, 0, 0.7, 1].map(t => V.add(c, [0, 0, t * r])), [0.002, 0.72 * r, r, 0.72 * r, 0.002], 10, BONE, { ao: 0.75 }); }

exports.PIVOT = PIVOT;
exports.LEN = LEN;
exports.build = () => {
	const o = { hips: hips(), belly: belly(), chest: chest(), blade: blade(), head: head(), eyes: join(both(ball3([0.088, -0.565, -0.215], 0.034))) };
	for (const [k, m] of Object.entries({ arm: arm(), forearm: forearm(), fist: fist(), thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = flipX(m); }
	return o;
};
