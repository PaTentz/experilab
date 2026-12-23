// The beast dead and opened up (DeadBody): the two pieces of its trunk that burst open, in place of beast.js's own. Laid out like those.
const { V, MEAT, BONE, DARK, muscle, ball, fan, hole, skin, tube, spike, bez, tatter, flipX, both, join, rnd } = require('./sculpt.js');
const { PIVOT } = require('./beast.js');

function chest() {   // (the meat off its ribs, some of them snapped, its heart and lungs in the dark behind them)
	const s = [
		muscle([0, 1.70, 0.18], [0, 1.76, -0.2], [0, 1.76, -0.66], 0.10, 0.12, 0.11, DARK, { k: 0.04 }),   // (what still holds it together along its back)
		muscle([0.05, 1.74, 0.2], [0.07, 1.84, -0.15], [0.06, 1.86, -0.62], 0.05, 0.075, 0.07),
		...fan(3, [0.10, 1.80, -0.30], [0.08, 1.84, -0.62], [0.42, 1.52, -0.38], [0.38, 1.56, -0.60], [0.05, 0.06, 0], 0.045, 0.080, 0.05),   // (its shoulders, or its arms would hang on nothing)
		muscle([0.40, 1.60, -0.36], null, [0.42, 1.36, -0.52], 0.07, 0.095, 0.05),
		muscle([0.0, 1.66, -0.62], null, [0.0, 1.70, -0.92], 0.13, 0.14, 0.11, DARK),   // (where its neck comes in)
		muscle([0.10, 1.76, -0.56], null, [0.12, 1.66, -0.92], 0.07, 0.09, 0.07),
	];
	const parts = [skin(s, 0.032, true)];
	const inside = [
		muscle([0.13, 1.60, 0.12], [0.17, 1.46, -0.12], [0.12, 1.50, -0.42], 0.05, 0.125, 0.06, DARK, { k: 0.03 }),   // (lungs)
		muscle([-0.12, 1.58, 0.05], [-0.18, 1.38, -0.16], [-0.12, 1.46, -0.44], 0.05, 0.12, 0.05, DARK, { k: 0.03 }),
	];
	parts.push(skin(inside, 0.028));
	parts.push(skin([muscle([0.02, 1.42, -0.18], null, [-0.03, 1.26, -0.30], 0.085, 0.092, 0.045, MEAT, { k: 0.02, tendon: 0.1 }), muscle([0.03, 1.46, -0.18], [0.06, 1.56, -0.24], [0.02, 1.62, -0.34], 0.032, 0.028, 0.026, MEAT, { k: 0.02, tendon: 0.6 })], 0.022));   // (its heart)
	for (const side of [1, -1]) for (let i = 0; i < 8; i++) {
		const z = 0.20 - i * 0.085, w = 0.355 + 0.045 * Math.sin((i + 1) / 8 * Math.PI * 0.8), low = 1.06 - i * 0.012;
		const wide = 1.0 + 0.12 * rnd() + (side > 0 ? 0.16 : 0.03), lift = (side > 0 ? 0.14 : 0.03) + rnd() * 0.05;   // (one side of the cage is bent out)
		let pts = bez([0.05, 1.74, z + 0.03], [w * 1.42 * wide, 1.66 + lift * 0.4, z + 0.02], [w * 0.98 * wide * 1.08, 1.28 + lift, z - 0.05 + (rnd() - 0.5) * 0.05], 6)
			.concat(bez([w * 0.98 * wide * 1.08, 1.28 + lift, z - 0.05], [w * 0.86 * wide, low + 0.06 + lift, z - 0.10], [side > 0 ? 0.24 : 0.12, low - 0.02 + lift, z - 0.15], 6).slice(1));
		const snapped = side > 0 ? [5, 9, 6, 13, 4, 8, 13, 10][i] : [13, 13, 8, 13, 13, 6, 13, 13][i];
		pts = pts.slice(0, snapped).map(p => [p[0] * side, p[1], p[2]]);
		parts.push(tube(pts, pts.map((_, j) => 0.023 - 0.006 * j / 13), 7, BONE, { ao: 0.9 }));
		if (snapped < 13) { const a = pts[pts.length - 1], b = pts[pts.length - 2], way = V.norm(V.sub(a, b)); for (let k = 0; k < 3; k++) parts.push(spike(V.add(a, [(rnd() - 0.5) * 0.014, (rnd() - 0.5) * 0.014, (rnd() - 0.5) * 0.014]), V.norm(V.add(way, [(rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.5])), 0.03 + rnd() * 0.035, 0.011, [0, 0, 0], 5, { n: 2, root: 0 })); }
		else if (i % 2 === 0) parts.push(tatter(pts[9], 0.14 + rnd() * 0.16, 0.035, [side * 0.03, 0, 0.03]));
	}
	parts.push(tube(bez([-0.06, 1.05, 0.02], [-0.09, 1.0, -0.4], [-0.02, 1.24, -0.80], 8), Array(9).fill(0.03), 8, BONE, { ao: 0.8 }));
	const wind = bez([0, 1.56, -0.86], [0.02, 1.50, -0.6], [0.03, 1.52, -0.30], 12);
	parts.push(tube(wind, wind.map((_, i) => 0.040 + (i % 2) * 0.009), 9, BONE, { ao: 0.6, tendon: 0.6 }));
	for (let i = 0; i < 9; i++) {
		const t = i / 8, z = 0.2 - t * 0.82, y = 1.80 + 0.13 * Math.sin(Math.min(t * 1.15, 1) * Math.PI * 0.62), l = 0.10 + 0.15 * Math.sin(t * Math.PI) + (i % 2) * 0.035;
		parts.push(spike([(rnd() - 0.5) * 0.015, y - 0.02, z], V.norm([(rnd() - 0.5) * 0.25, 1, 0.45]), i === 3 || i === 6 ? l * 0.45 : l, 0.034, [0, -0.01, 0.06], 6, { n: 4 }));
	}
	for (let i = 0; i < 6; i++) parts.push(tatter([(rnd() < 0.5 ? 1 : -1) * (0.30 + rnd() * 0.10), 1.40 + rnd() * 0.2, 0.15 - rnd() * 0.7], 0.22 + rnd() * 0.24, 0.05, [(rnd() - 0.5) * 0.12, 0, (rnd() - 0.5) * 0.1]));
	return join(parts, PIVOT.Chest);
}

function waist() {   // (its spine, bare, and its guts coming out under it)
	const s = [muscle([0, 1.52, 0.05], null, [0, 1.46, 0.80], 0.075, 0.062, 0.085, DARK, { k: 0.03 }), muscle([0.05, 1.60, 0.05], null, [0.06, 1.50, 0.80], 0.042, 0.050, 0.05)];
	for (const [a, w] of [[0.55, 1], [1.15, 1], [5.4, 1]]) s.push(muscle([Math.sin(a) * 0.27, 1.40 + Math.cos(a) * 0.25, 0.02], [Math.sin(a) * 0.20, 1.42 + Math.cos(a) * 0.17, 0.18], [Math.sin(a) * 0.25, 1.36 + Math.cos(a) * 0.20, 0.30 + rnd() * 0.12], 0.035, 0.040, 0.010));   // (torn ropes of muscle)
	for (const a of [0.9, 1.6, 4.9]) s.push(muscle([Math.sin(a) * 0.22, 1.36 + Math.cos(a) * 0.2, 0.86], [Math.sin(a) * 0.19, 1.38 + Math.cos(a) * 0.17, 0.72], [Math.sin(a) * 0.25, 1.34 + Math.cos(a) * 0.20, 0.58 + rnd() * 0.08], 0.04, 0.042, 0.010));
	const parts = [skin(s, 0.027)];
	for (let i = 0; i < 8; i++) parts.push(tube([0, 1, 2].map(k => [0, 1.545 - i * 0.010, 0.06 + i * 0.098 + k * 0.032]), [0.036, 0.050, 0.036], 8, BONE, { ao: 0.85 }));   // (the bones of its back)
	for (let i = 0; i < 6; i++) parts.push(spike([0, 1.58 - i * 0.012, 0.16 + i * 0.105], V.norm([(rnd() - 0.5) * 0.3, 1, 0.4]), 0.10 + (i % 2) * 0.03, 0.030, [0, 0, 0.03]));
	for (let g = 0; g < 3; g++) {   // (loops of gut, one over the other)
		const pts = [], n = 34, turn = 2.6 + g * 0.5, r = 0.125 + g * 0.022;
		for (let i = 0; i <= n; i++) { const t = i / n, a = t * Math.PI * 2 * turn + g * 2.1; pts.push([Math.cos(a) * r * (1 + 0.25 * Math.sin(a * 2.3)) + (g - 1) * 0.05, 1.33 - 0.035 * g + Math.sin(a) * r * 0.72 + 0.02 * Math.sin(a * 3.1), 0.16 + t * 0.56 + 0.03 * Math.sin(a * 1.7)]); }
		parts.push(tube(pts, pts.map((_, i) => 0.034 + 0.006 * Math.sin(i * 1.7)), 8, MEAT, { tendon: 0.58, ao: 0.8 }));
	}
	parts.push(skin([muscle([-0.10, 1.42, 0.10], [-0.14, 1.34, 0.20], [-0.05, 1.28, 0.34], 0.05, 0.085, 0.03, DARK, { k: 0.02 })], 0.024));   // (its liver)
	for (let i = 0; i < 7; i++) parts.push(tatter([(rnd() < 0.5 ? 1 : -1) * (0.16 + rnd() * 0.08), 1.38 + rnd() * 0.12, 0.05 + rnd() * 0.75], 0.20 + rnd() * 0.2, 0.045, [(rnd() - 0.5) * 0.1, 0, (rnd() - 0.5) * 0.1]));
	return join(parts, PIVOT.Waist);
}

exports.build = () => ({ chest: chest(), waist: waist() });
