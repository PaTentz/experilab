// Knock: a rotten painted door that grows in surfaces (walls, floors, ceilings), and the arm with five elbows
// that lives behind it. The middle of its sill is the origin, its front is -Z; the surface it's in goes
// through about z = 0.1, and its frame goes on into the rock behind. Its hinge is at x = -0.95.
const { V, MEAT, muscle, skin, tube, spike, join, rnd } = require('./sculpt.js');
const { box, turned, any, cut, noise, solid, paint } = require('./solid.js');
const IRON = c => [0.5, c[1], 0, 0];
// boards are eaten away at their feet and ends, and split along their grain
const rot = (f, foot, deep = 0.05) => p => f(p) + Math.max(0, noise(p[0] * 5, p[1] * 1.1, p[2] * 5 + 3) - 0.62) * 0.09 + Math.max(0, 1 - Math.max(p[1] - foot, 0) / 0.5) * noise(p[0] * 14, p[1] * 5, p[2] * 14) * deep;
function frame() {   // crooked: it leans, and its top isn't level
	const f = rot(any(
		turned(box([-1.14, 1.62, 0.18], [0.15, 1.66, 0.37], 0.02), 0.018), turned(box([1.14, 1.60, 0.18], [0.15, 1.64, 0.36], 0.02), -0.022),
		turned(box([0, 3.30, 0.17], [1.42, 0.17, 0.38], 0.02), 0.030), turned(box([0.03, 3.55, 0.13], [1.58, 0.075, 0.42], 0.015), 0.030), box([0, -0.02, 0.15], [1.2, 0.07, 0.39], 0.02),
		turned(box([0, 3.72, 0.24], [0.62, 0.15, 0.32], 0.03), 0.045), turned(box([0.02, 3.95, 0.26], [0.30, 0.14, 0.32], 0.05), 0.07)), 0, 0.06);
	return solid(f, [-1.75, -0.12, -0.32], [1.75, 4.15, 0.60], 0.034);
}
function leaf() {   // its hinge is the origin, it reaches to +X
	const w = 1.9, h = 3.06, planks = [];
	const panels = [[0.50, 2.36, 0.30, 0.50], [1.40, 2.36, 0.30, 0.50], [0.50, 1.28, 0.30, 0.36], [1.40, 1.28, 0.30, 0.36], [0.50, 0.46, 0.30, 0.28], [1.40, 0.46, 0.30, 0.28]];
	const dips = panels.map(([x, y, a, b]) => box([x, y, -0.065], [a, b, 0.035], 0.012)), humps = panels.map(([x, y, a, b]) => box([x, y, -0.030], [a - 0.07, b - 0.07, 0.022], 0.02));
	const gaps = [0.32, 0.64, 0.95, 1.27, 1.58].map((x, i) => box([x + 0.01 * Math.sin(i * 7), h / 2, 0.05], [0.006, h, 0.06], 0.001));
	const bites = [[w, 0.1, 0.26], [0.75, -0.08, 0.22], [w + 0.03, 2.2, 0.16], [1.1, h + 0.06, 0.15]].map(([x, y, r]) => p => Math.hypot(p[0] - x, p[1] - y) - r * (0.7 + 0.6 * noise(p[0] * 9, p[1] * 9, 1)));
	const f = rot(cut(any(cut(box([w / 2, h / 2, 0], [w / 2, h / 2, 0.065], 0.012), ...dips), ...humps), ...gaps, ...bites), 0, 0.05);
	return solid(f, [-0.05, -0.05, -0.14], [w + 0.05, h + 0.05, 0.12], 0.026);
}
function iron() {   // on the leaf: long hinges, a ring to knock with, nails
	const p = [];
	for (const y of [0.62, 2.62]) {
		p.push(paint(tube([[-0.06, y, -0.085], [-0.05, y, -0.085], [0.9, y + 0.02, -0.085], [1.15, y + 0.03, -0.085], [1.2, y + 0.03, -0.085]], [0.001, 0.07, 0.06, 0.09, 0.001], 8, 1, { flat: 0.22, up: [0, 0, 1] }), IRON));
		p.push(paint(tube([[-0.02, y - 0.17, -0.07], [-0.02, y - 0.16, -0.07], [-0.02, y + 0.16, -0.07], [-0.02, y + 0.17, -0.07]], [0.001, 0.05, 0.05, 0.001], 8, 1, {}), IRON));
		for (const x of [0.15, 0.5, 0.85]) p.push(paint(tube([[x, y + 0.01, -0.09], [x, y + 0.01, -0.12], [x, y + 0.01, -0.125]], [0.026, 0.022, 0.001], 7, 1, {}), IRON));
	}
	const ring = [], n = 20; for (let i = 0; i <= n; i++) { const a = i / n * Math.PI * 2; ring.push([0.95 + Math.cos(a) * 0.15, 1.72 + Math.sin(a) * 0.17, -0.15 - 0.02 * Math.sin(a)]); }
	p.push(paint(tube(ring, ring.map((_, i) => 0.022 + 0.012 * Math.max(0, -Math.sin(i / n * Math.PI * 2))), 8, 1, { up: [0, 0, 1] }), IRON));
	p.push(paint(tube([[0.95, 1.88, -0.06], [0.95, 1.88, -0.13], [0.95, 1.88, -0.19], [0.95, 1.88, -0.2]], [0.11, 0.075, 0.05, 0.001], 10, 1, {}), IRON));
	return join(p);
}
// One length of its arm: from the origin along -Z, 1 m. Skin over bone and cords; an elbow at its far end.
const PALE = c => [0, c[1], 0, 0];
function length(thick, cords, from = -9) {
	const s = [muscle([0, 0, 0.03], [0.012, 0.02, -0.5], [0, 0, -1], 0.092 * thick, 0.060 * thick, 0.070 * thick, MEAT, { k: 0.05 })];
	for (let i = 0; i < cords; i++) { const a = i / cords * 6.28 + 0.6, x = Math.cos(a), y = Math.sin(a); s.push(muscle([x * 0.05 * thick, y * 0.05 * thick, -0.04], [x * 0.072 * thick, y * 0.062 * thick, -0.35 - rnd() * 0.3], [x * 0.052 * thick, y * 0.052 * thick, -0.97], 0.018, 0.026 * thick, 0.014, MEAT, { k: 0.03 })); }
	s.push(muscle([0, 0.035, -0.94], null, [0, -0.03, -1.05], 0.095 * thick, 0.11 * thick, 0.085 * thick, MEAT, { k: 0.06 }), muscle([0, 0.06 * thick, -1.0], null, [0, 0.13 * thick, -1.015], 0.055 * thick, 0.05 * thick, 0.028 * thick, MEAT, { k: 0.04 }));
	return paint(skin(s, 0.021), (c, p) => [0, c[1] * Math.min(1, Math.max(0, (-p[2] - from) / 0.35)), 0, 0]);   // (`from`: where it comes out of the dark)
}
function hand() {   // seven fingers, each with a joint too many
	const s = [muscle([0, 0, 0.03], [0, 0.015, -0.14], [0, 0, -0.30], 0.07, 0.115, 0.10, MEAT, { k: 0.06 })], nails = [];
	for (let i = 0; i < 7; i++) {
		const u = (i - 3) / 3, side = u * 0.95, l = 0.27 - Math.abs(u) * 0.055; let at = [u * 0.105, 0.01 - u * u * 0.02, -0.26 + Math.abs(u) * 0.10], a = -0.30 + (i % 2) * 0.12, r = 0.036;
		for (let k = 0; k < 4; k++) {
			const way = V.norm([Math.sin(side) * Math.cos(a), -Math.sin(a), -Math.cos(side) * Math.cos(a)]), to = V.add(at, V.mul(way, l * (1 - k * 0.13)));
			s.push(muscle(at, null, to, r * 1.12, r * 0.80, r * 0.98, MEAT, { k: 0.018 }), muscle(V.add(to, [0, 0.004, 0]), null, V.add(to, [0, 0.010, 0]), r * 1.15, r * 1.15, r * 1.1, MEAT, { k: 0.02 }));
			at = to; a += 0.36 + 0.05 * k; r *= 0.84;
			if (k === 3) nails.push(paint(spike(V.sub(at, V.mul(way, 0.02)), way, 0.15, 0.019, [0, -0.05, 0], 6, { n: 4 }), c => [0, 0.35, 0, 0]));
		}
	}
	return join([paint(skin(s, 0.0165), PALE), ...nails]);
}
exports.build = () => ({ frame: frame(), leaf: leaf(), iron: iron(), arm_first: length(1.35, 5, 0.30), arm_thick: length(1.35, 5), arm: length(1.0, 4), hand: hand() });
