// The first boss's first body: three metres of grey hide, thin as a coat, sewn shut with black cord from
// head to foot, a seam where a face would be, and one forearm that is the blade itself (the blade is what's
// alive; the body is what it wears). Trunk pieces where they are when it stands; limbs hang down from their
// joints, the blade and the forearm it grows out of reach out along -Z from the elbow.
const { V, MEAT, DARK, muscle, ball, fan, skin, tube, bez, tatter, join, flipX, rnd, field } = require('./sculpt.js');
const { solid, clamp, noise } = require('./solid.js');

const PIVOT = { Hips: [0, 1.52, 0], Belly: [0, 1.62, 0.01], Chest: [0, 2.02, 0.02], Head: [0, 2.60, 0.0] };
const LEN = { arm: 0.70, forearm: 0.70, thigh: 0.70, shin: 0.68 };

// Where a thread lies: from outside, in along `inward` until it meets the hide. null = it goes past it (a stitch over the top of the head
// ended up metres behind it: the long line the user saw).
function on(shapes, p, inward, mirror) {
	let q = p;
	for (let i = 0; i < 60; i++) { const d = field(shapes, q, mirror); if (d < 0.003) return q; q = V.add(q, V.mul(inward, Math.max(d * 0.7, 0.002))); }
	return field(shapes, q, mirror) < 0.02 ? q : null;
}
// Cord sewn along a line: the seam it closes, and the stitches across it.
function sewn(shapes, path, inward, across, o = {}) {
	const parts = [], mirror = o.mirror ?? false, wide = o.wide ?? 0.034, cord = o.cord ?? 0.0075, n = path.length;
	const line = path.map(p => on(shapes, p, inward, mirror)).filter(p => p);
	parts.push(tube(line.map(p => V.sub(p, V.mul(inward, -0.004))), line.map((_, i) => 0.011 + (i % 2) * 0.003), 6, DARK, { dark: 1, ao: 0.35 }));
	for (let i = 1; i < n - 1; i++) {
		const slant = V.mul(V.norm(V.sub(path[i + 1], path[i - 1])), (i % 2 ? 1 : -1) * wide * 0.45 + (rnd() - 0.5) * 0.01), w = wide * (0.85 + rnd() * 0.4);
		const a = on(shapes, V.add(path[i], V.add(V.mul(across, w), slant)), inward, mirror), b = on(shapes, V.sub(path[i], V.add(V.mul(across, w), slant)), inward, mirror);
		if (!a || !b) continue;
		const m = V.sub(V.lerp(a, b, 0.5), V.mul(inward, 0.016));
		parts.push(tube([V.add(a, V.mul(inward, 0.012)), V.sub(a, V.mul(inward, 0.004)), m, V.sub(b, V.mul(inward, 0.004)), V.add(b, V.mul(inward, 0.012))], Array(5).fill(cord), 5, DARK, { dark: 1, ao: 0.8 }));
	}
	return parts;
}
const down = (a, b, n, bow = [0, 0, 0]) => Array.from({ length: n }, (_, i) => { const t = i / (n - 1); return V.add(V.lerp(a, b, t), V.mul(bow, Math.sin(t * Math.PI))); });
const F = [0, 0, -1], X = [1, 0, 0];

function head() {   // (no face: the hide drawn over nothing and sewn down the middle)
	const s = [
		muscle([0, 2.80, 0.0], [0, 2.90, 0.0], [0, 2.95, 0.015], 0.125, 0.145, 0.10, MEAT, { tendon: 0.4, k: 0.05 }),
		muscle([0, 2.83, -0.03], [0, 2.74, -0.055], [0, 2.66, -0.05], 0.10, 0.09, 0.05, MEAT, { tendon: 0.4, k: 0.05 }),   // (long in the jaw, and no jaw)
		muscle([0, 2.50, 0.02], null, [0, 2.76, 0.01], 0.062, 0.050, 0.06, MEAT, { k: 0.05 }),
		muscle([0.045, 2.52, -0.01], null, [0.07, 2.76, 0.03], 0.018, 0.016, 0.018, MEAT, { k: 0.02 }),   // (cords in its neck)
		muscle([0.045, 2.86, -0.11], null, [0.06, 2.80, -0.10], 0.018, 0.026, 0.018, MEAT, { k: 0.04 }),   // (where eyes pushed at it once)
	];
	const parts = [skin(s, 0.020, true)];
	parts.push(...sewn(s, [...down([0, 3.075, 0.02], [0, 3.03, -0.14], 4), ...down([0, 2.99, -0.22], [0, 2.63, -0.22], 13), ...down([0, 2.59, -0.2], [0, 2.50, -0.2], 4)], V.norm([0, -0.15, 1]), X, { mirror: true, wide: 0.030, cord: 0.0065 }));
	parts.push(tatter([0.05, 2.80, 0.13], 0.22, 0.02, [0.01, 0, 0.04]), tatter([-0.03, 2.86, 0.15], 0.30, 0.016, [0, 0, 0.05]));
	return join(parts, PIVOT.Head);
}
function chest() {
	const s = [
		muscle([0, 2.02, 0.02], [0, 2.26, 0.05], [0, 2.48, 0.04], 0.135, 0.185, 0.12, MEAT, { k: 0.07, tendon: 0.1 }),
		...fan(3, [0.03, 2.12, -0.12], [0.03, 2.40, -0.11], [0.25, 2.36, -0.03], [0.28, 2.50, -0.01], [0, 0, -0.04], 0.035, 0.055, 0.04, { k: 0.05 }),
		...fan(3, [0.04, 2.10, 0.17], [0.04, 2.46, 0.12], [0.24, 2.34, 0.09], [0.28, 2.51, 0.05], [0.02, 0.02, 0.04], 0.04, 0.06, 0.045, { k: 0.05 }),
		muscle([0.05, 2.54, 0.05], null, [0.30, 2.53, 0.03], 0.045, 0.055, 0.06, MEAT, { k: 0.05 }),
		...Array.from({ length: 5 }, (_, i) => muscle([0.02, 2.10 + i * 0.065, -0.135 - Math.sin(i * 0.8) * 0.012], [0.15, 2.07 + i * 0.065, -0.11], [0.185, 2.12 + i * 0.062, 0.03], 0.010, 0.017, 0.012, MEAT, { k: 0.02 })),   // (somebody's ribs, still in it)
	];
	const parts = [skin(s, 0.024, true)];
	parts.push(...sewn(s, down([0.0, 2.52, -0.4], [0.0, 2.04, -0.4], 15), [0, 0, 1], X, { mirror: true, wide: 0.045, cord: 0.009 }));
	parts.push(...sewn(s, down([0.06, 2.64, -0.03], [0.30, 2.64, 0.02], 8), [0, -1, 0], [0, 0, 1], { mirror: true, wide: 0.032 }));   // (an arm that came from somebody else)
	parts.push(...sewn(s, down([-0.06, 2.64, -0.03], [-0.30, 2.64, 0.02], 8), [0, -1, 0], [0, 0, 1], { mirror: true, wide: 0.032 }));
	parts.push(...sewn(s, down([-0.12, 2.44, 0.5], [0.13, 2.10, 0.5], 12), [0, 0, -1], V.norm([1, 0.7, 0]), { mirror: true, wide: 0.036 }));
	for (const sx of [1, -1]) parts.push(tatter([sx * 0.18, 2.20, 0.13], 0.5, 0.045, [sx * 0.03, 0, 0.08]), tatter([sx * 0.10, 2.34, 0.17], 0.62, 0.05, [0, 0, 0.1]));
	return join(parts, PIVOT.Chest);
}
function belly() {
	const s = [
		muscle([0, 1.60, 0.01], [0, 1.82, 0.0], [0, 2.06, 0.02], 0.115, 0.085, 0.135, MEAT, { k: 0.06, tendon: 0.1 }),
		muscle([0.05, 1.62, -0.08], null, [0.05, 2.05, -0.10], 0.028, 0.035, 0.03, MEAT, { k: 0.04 }),
		muscle([0.045, 1.60, 0.09], null, [0.04, 2.08, 0.13], 0.035, 0.032, 0.04, MEAT, { k: 0.04 }),
		...[0, 1, 2].map(i => muscle([0.0, 1.70 + i * 0.09, -0.085], [0.075, 1.67 + i * 0.09, -0.06], [0.10, 1.71 + i * 0.09, 0.03], 0.010, 0.016, 0.010, MEAT, { k: 0.02 })),   // (folds: nobody fills it any more)
	];
	const parts = [skin(s, 0.022, true)];
	parts.push(...sewn(s, down([0, 2.07, -0.4], [0, 1.60, -0.4], 15), [0, 0, 1], X, { mirror: true, wide: 0.040, cord: 0.0085 }));
	return join(parts, PIVOT.Belly);
}
function hips() {
	const s = [
		muscle([-0.10, 1.52, 0.0], null, [0.10, 1.52, 0.0], 0.10, 0.115, 0.10, MEAT, { k: 0.06, tendon: 0.1 }),
		muscle([0.06, 1.63, -0.04], null, [0.15, 1.50, -0.02], 0.035, 0.045, 0.045, MEAT, { k: 0.04 }),
		muscle([0.05, 1.58, 0.07], null, [0.13, 1.44, 0.05], 0.055, 0.065, 0.05, MEAT, { k: 0.04 }),
	];
	const parts = [skin(s, 0.023, true)];
	parts.push(...sewn(s, down([0, 1.63, -0.3], [0, 1.44, -0.3], 7), [0, 0, 1], X, { mirror: true, wide: 0.038, cord: 0.0085 }));
	for (let i = 0; i < 9; i++) { const a = i / 9 * Math.PI * 2; parts.push(tatter([Math.sin(a) * 0.175, 1.50, Math.cos(a) * 0.12], 0.42 + rnd() * 0.5, 0.055, [Math.sin(a) * 0.07, 0, Math.cos(a) * 0.07])); }   // (the hem of it, torn)
	return join(parts, PIVOT.Hips);
}
function limb(len, r, bulge, knob, seams = 11) {   // (a sleeve: thin, loose at the joint, sewn down its front)
	const s = [
		muscle([0, 0.02, 0], [0, -len * 0.4, 0.012], [0, -len, 0], r[0], r[1], r[2], MEAT, { k: 0.04, tendon: 0.15 }),
		muscle([0.0, -0.02, bulge[2]], [bulge[0], -len * 0.35, bulge[2] * 1.4], [0, -len * 0.9, 0.01], r[2] * 0.6, r[1] * 0.75, r[2] * 0.5, MEAT, { k: 0.04 }),
		muscle([-0.02, -len * 0.97, -r[2] * 0.8], [0, -len * 1.0, -r[2] * 1.25], [0.02, -len * 0.97, -r[2] * 0.8], 0.016, 0.022, 0.016, MEAT, { k: 0.025 }),
		muscle([0, 0.0, 0], null, [0, 0.01, 0], knob, knob, knob, MEAT, { k: 0.04, tendon: 0 }),
		...[0.12, 0.22].map(t => muscle([-r[0] * 0.8, -len * t, -r[0] * 0.2], [0, -len * t - 0.02, -r[0] * 1.0], [r[0] * 0.8, -len * t, -r[0] * 0.2], 0.008, 0.013, 0.008, MEAT, { k: 0.02 })),
	];
	const parts = [skin(s, 0.019)];
	parts.push(...sewn(s, down([0, -0.02, -0.3], [0, -len * 0.98, -0.3], seams), [0, 0, 1], X, { wide: 0.026, cord: 0.0065 }));
	return parts;
}
const arm = () => join([...limb(LEN.arm, [0.060, 0.056, 0.042], [0.012, 0, 0.02], 0.066), tatter([0.02, -LEN.arm * 0.9, 0.04], 0.28, 0.03, [0, 0, 0.06])]);
const forearm = () => join([...limb(LEN.forearm, [0.046, 0.046, 0.030], [0.008, 0, 0.014], 0.047), tatter([-0.02, -LEN.forearm * 0.3, 0.04], 0.3, 0.03, [0, 0, 0.06])]);
const thigh = () => join(limb(LEN.thigh, [0.092, 0.082, 0.056], [0.02, 0, 0.03], 0.09, 12));
const shin = () => join([...limb(LEN.shin, [0.058, 0.056, 0.036], [0.0, 0, 0.034], 0.06, 12), tatter([0.02, -LEN.shin * 0.75, 0.05], 0.3, 0.035, [0, 0, 0.08])]);
function foot() {   // (origin: its ankle, 0.12 over the floor; it stands on its toes, like something hung up)
	const s = [muscle([0, 0.03, 0.02], [0, -0.02, -0.06], [0, -0.075, -0.17], 0.042, 0.046, 0.036, MEAT, { k: 0.03 }), muscle([0, 0.0, 0.04], null, [0, -0.06, 0.06], 0.030, 0.034, 0.028, MEAT, { k: 0.03 })];
	for (let i = 0; i < 4; i++) { const x = (i - 1.5) * 0.030; s.push(muscle([x * 0.8, -0.075, -0.16], [x * 1.2, -0.075, -0.23], [x * 1.5, -0.098, -0.30 + Math.abs(x) * 0.5], 0.020, 0.018, 0.012, MEAT, { k: 0.012 })); }
	return join([skin(s, 0.016), ...sewn(s, down([0, 0.3, -0.02], [0, 0.3, -0.18], 5), [0, -1, 0], X, { wide: 0.024, cord: 0.006 })]);
}
function hand() {   // (origin: its wrist; long fingers hanging, a little closed)
	const s = [muscle([0, 0.02, 0], null, [0, -0.11, 0], 0.028, 0.040, 0.036, MEAT, { k: 0.02 })];
	for (let i = 0; i < 4; i++) {
		const x = (i - 1.5) * 0.026, l = [0.17, 0.205, 0.195, 0.15][i];
		s.push(muscle([x, -0.11, 0], [x * 1.4, -0.11 - l * 0.35, -0.012], [x * 1.6, -0.11 - l * 0.6, -0.016], 0.014, 0.0135, 0.0125, MEAT, { k: 0.010 }));
		s.push(muscle([x * 1.6, -0.11 - l * 0.6, -0.016], null, [x * 1.6, -0.11 - l * 1.05, -0.055], 0.0125, 0.011, 0.004, MEAT, { k: 0.008 }));
	}
	s.push(muscle([0.028, -0.04, -0.01], [0.062, -0.09, -0.03], [0.058, -0.16, -0.05], 0.016, 0.015, 0.006, MEAT, { k: 0.012 }));
	return join([skin(s, 0.0115)]);
}
// The forearm it has made of itself: the hide ends in strips tied round the metal. From the elbow, out along -Z.
function sleeve() {
	const s = [
		muscle([0, 0, 0.0], [0, 0, -0.16], [0, 0, -0.40], 0.056, 0.060, 0.048, MEAT, { k: 0.04 }),
		ball([0, 0, 0], 0.058, MEAT, { k: 0.04 }),
		...[0, 1, 2, 3].map(i => { const a = i / 4 * Math.PI * 2 + 0.4; return muscle([Math.cos(a) * 0.04, Math.sin(a) * 0.04, -0.12], null, [Math.cos(a) * 0.030, Math.sin(a) * 0.085, -0.46 - (i % 2) * 0.10], 0.018, 0.020, 0.007, MEAT, { k: 0.02, out: [Math.cos(a), Math.sin(a), 0] }); }),
	];
	const parts = [skin(s, 0.017)];
	for (let i = 0; i < 7; i++) { const z = -0.26 - i * 0.033, r = 0.066 + Math.sin(i * 1.7) * 0.004, tip = (rnd() - 0.5) * 0.03; parts.push(tube(Array.from({ length: 13 }, (_, k) => { const a = k / 12 * Math.PI * 2; return [Math.sin(a) * r * 0.85, Math.cos(a) * r * 1.2, z + Math.sin(a) * tip]; }), Array(13).fill(0.0095), 5, DARK, { dark: 1, ao: 0.75 })); }   // (cord, round and round)
	for (let i = 0; i < 5; i++) { const a = i / 5 * Math.PI * 2; parts.push(tube(bez([Math.cos(a) * 0.05, Math.sin(a) * 0.07, -0.40], [Math.cos(a) * 0.09, Math.sin(a) * 0.12, -0.56], [Math.cos(a) * 0.05, Math.sin(a) * 0.10, -0.70 - rnd() * 0.2], 6), [0.024, 0.024, 0.021, 0.018, 0.013, 0.008, 0.003], 5, MEAT, { flat: 0.25, dark: 0.5, ao: 0.7 })); }
	return join(parts);
}
// The blade. Its edge is down (-Y), its back up. It isn't forged: it has grown, along a spine, and there's something in it.
const TIP = -2.95, ROOT = -0.18;
const bow = t => 0.16 * t * t - 0.03 * Math.sin(t * 9.0) * (1 - t);   // (it curves up toward its point)
const deep = t => (0.055 + 0.085 * Math.min(t / 0.16, 1)) * (1 - 0.30 * t) * Math.sqrt(clamp((1 - t) / 0.16, 0, 1)) + 0.002;
function blade() {
	const f = p => {
		const t = clamp((p[2] - ROOT) / (TIP - ROOT), 0, 1), c = bow(t), w = deep(t), y = p[1] - c;
		const k = clamp((y + w) / (2 * w), 0, 1);   // (0 at its edge, 1 at its back)
		const ripple = 0.004 * Math.sin(p[2] * 34 + y * 22) * k * (1 - t);
		const thick = 0.002 + 0.030 * Math.pow(k, 0.8) * (1 - 0.55 * t) * (k > 0.82 ? 1 - (k - 0.82) * 1.7 : 1) + ripple;
		const notch = 0.016 * Math.max(noise(p[2] * 9, 3.1, 0.7) - 0.62, 0) / 0.38;
		return Math.max(Math.abs(p[0]) - thick, Math.abs(y) - w + (y < 0 ? notch : 0), p[2] - ROOT, TIP - p[2]) * 0.72;
	};
	const nerve = (p) => {   // (red, where its nerves run: from the arm, along the back, branching down to the edge)
		const t = clamp((p[2] - ROOT) / (TIP - ROOT), 0, 1), w = deep(t), y = (p[1] - bow(t)) / Math.max(w, 0.01);
		const a = Math.abs(y - 0.30 - 0.20 * Math.sin(t * 21)), b = Math.abs(y - 0.30 + 0.85 * ((t * 7.5) % 1) + 0.1 * Math.sin(t * 60));
		return clamp(Math.max(1 - a / 0.13, (1 - b / 0.10) * 0.85 * clamp(1.1 - t, 0, 1)), 0, 1);
	};
	const m = solid(f, [-0.06, -0.22, TIP - 0.03], [0.06, 0.36, ROOT + 0.02], 0.0155, nerve);
	// teeth of itself along its back
	const parts = [m];
	for (let i = 0; i < 9; i++) {
		const t = 0.10 + i * 0.085, z = ROOT + (TIP - ROOT) * t, y = bow(t) + deep(t) * 0.94, l = 0.15 * (1 - t * 0.6) * (0.8 + rnd() * 0.5);
		const thorn = tube(bez([0, y - 0.02, z + 0.03], [0, y + l * 0.45, z + 0.02], [0, y + l * 0.75, z + 0.04 + l], 5), [0.020, 0.018, 0.014, 0.010, 0.006, 0.001], 6, MEAT, { flat: 0.6 });
		thorn.C = thorn.C.map((_, k) => [0.55 + 0.45 * (Math.floor(k / 7) / 5), 0.85, 0, 0]);
		parts.push(thorn);
	}
	return join(parts);
}

exports.PIVOT = PIVOT;
exports.LEN = LEN;
exports.build = () => {
	const o = { hips: hips(), belly: belly(), chest: chest(), head: head(), sleeve: sleeve(), steel: blade(), arm_r: arm(), forearm_l: flipX(forearm()), hand_l: flipX(hand()) };
	o.arm_l = flipX(arm());
	for (const [k, m] of Object.entries({ thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = flipX(m); }
	return o;
};
