// Forged iron for the dark places: a torch on a wall, a meat hook and its chain.
// Made like the enemies' bodies: node tools/bodies/sculpt.js props <folder>, then save_meshes.gd.
const { V, tube, spike, bez, join, rnd } = require('./sculpt.js');
const IRON = 1, circle = (c, r, n, f) => Array.from({ length: n + 1 }, (_, i) => V.add(c, f(Math.cos(i / n * 2 * Math.PI) * r, Math.sin(i / n * 2 * Math.PI) * r)));
const bar = (pts, r, sides = 6, o = {}) => tube(pts, Array.isArray(r) ? r : pts.map(() => r), sides, IRON, { ao: 0.9, ...o });
const cap = (c, way, r, l) => tube([c, V.add(c, V.mul(way, l * 0.02)), V.add(c, V.mul(way, l * 0.9)), V.add(c, V.mul(way, l))], [0.001, r, r, 0.001], 8, IRON, { ao: 0.8 });

// On a wall at the origin, coming out toward -Z; the fire's foot at (0, 0.12, -0.62).
function torch() {
	const at = [0, 0, -0.62], parts = [];
	parts.push(bar([[0, -0.95, -0.02], [0, -0.9, -0.05], [0, 0.18, -0.05], [0, 0.26, -0.02]], [0.02, 0.10, 0.12, 0.02], 8, { flat: 0.4, up: [0, 0, 1] }));
	for (const y of [-0.72, 0.02]) parts.push(cap([0, y, -0.06], [0, 0, -1], 0.035, 0.05));
	parts.push(bar(bez([0, -0.72, -0.07], [0, -0.78, -0.55], [0, -0.34, -0.62], 10), [0.045, 0.044, 0.042, 0.04, 0.04, 0.038, 0.037, 0.036, 0.036, 0.036, 0.05]));
	parts.push(bar(bez([0, 0.02, -0.07], [0.0, -0.02, -0.4], [0, -0.2, -0.6], 6), 0.022));
	parts.push(tube([[0, -0.36, -0.62], [0, -0.30, -0.62], [0, -0.12, -0.62], [0, 0.0, -0.62], [0, 0.01, -0.62], [0, -0.05, -0.62]], [0.03, 0.10, 0.17, 0.21, 0.18, 0.02], 12, IRON, { ao: 0.75 }));
	for (let i = 0; i < 7; i++) {   // (claws holding the fire, each bent its own way)
		const a = i / 7 * Math.PI * 2 + 0.2, d = [Math.cos(a), 0, Math.sin(a)], h = 0.34 + rnd() * 0.16;
		parts.push(bar(bez(V.add(at, V.mul(d, 0.17)), V.add(at, V.add(V.mul(d, 0.33), [0, h * 0.45, 0])), V.add(at, V.add(V.mul(d, 0.20 + rnd() * 0.06), [0, h, 0])), 6), [0.026, 0.025, 0.023, 0.02, 0.016, 0.011, 0.003], 5));
	}
	parts.push(bar(circle(V.add(at, [0, 0.14, 0]), 0.245, 18, (x, y) => [x, 0, y]), 0.014, 5, { up: [0, 1, 0.01] }));
	return join(parts);
}
// Its chain holds it at the origin; it hangs about 1.5 m down.
function hook() {
	const pts = [[0, -0.30, 0], [0, -0.55, 0.0], [0.01, -0.80, 0], [0.10, -1.05, 0], [0.12, -1.30, 0], [-0.04, -1.52, 0], [-0.30, -1.52, 0], [-0.47, -1.32, 0], [-0.46, -1.06, 0], [-0.40, -0.90, 0]];
	const thick = [0.055, 0.060, 0.068, 0.078, 0.088, 0.092, 0.084, 0.066, 0.040, 0.004], fine = [], r = [];
	for (let i = 0; i < pts.length - 1; i++) for (let k = 0; k < 4; k++) { const t = k / 4, p = j => pts[Math.min(Math.max(j, 0), pts.length - 1)], [a, b, c, d] = [p(i - 1), p(i), p(i + 1), p(i + 2)]; fine.push([0, 1, 2].map(q => 0.5 * (2 * b[q] + (c[q] - a[q]) * t + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * t * t + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * t * t * t))); r.push(thick[i] + (thick[i + 1] - thick[i]) * t); }
	fine.push(pts[pts.length - 1]); r.push(0.002);
	const parts = [bar(fine, r, 9, { up: [0, 0, 1] })];
	parts.push(bar([[0, -0.20, 0], [0, -0.24, 0], [0, -0.36, 0], [0, -0.40, 0]], [0.03, 0.085, 0.085, 0.05], 8));
	parts.push(spike([0.12, -1.28, 0], V.norm([0.8, 0.5, 0.1]), 0.22, 0.035, [0, 0.05, 0], 6));
	return join(parts);
}
// What glows: the ring it hangs by.
const ring = () => bar(circle([0, -0.08, 0], 0.17, 20, (x, y) => [x, y, 0]), 0.034, 7, { up: [0, 0, 1], ao: 1 });
// One metre of chain, going up from the origin.
function chain() {
	const parts = [];
	for (let i = 0; i < 5; i++) {
		const y = 0.1 + i * 0.2, pts = [];
		for (let k = 0; k <= 12; k++) { const a = k / 12 * Math.PI * 2, u = Math.cos(a) * 0.055, w = Math.sin(a) * 0.06 + Math.sign(Math.sin(a)) * 0.065; pts.push(i % 2 ? [u, y + w, 0] : [0, y + w, u]); }
		parts.push(bar(pts, 0.019, 5, { up: i % 2 ? [0, 0, 1] : [1, 0, 0] }));
	}
	return join(parts);
}
// A gate of bars that fills a round-topped door 14 m wide, 8 m high at its sides and 15 in its middle. Foot at the origin.
function grille() {
	const parts = [], top = x => 8 + 7 * Math.sqrt(Math.max(0, 1 - (x / 7) ** 2));
	for (let i = 0; i < 13; i++) {
		const x = (i - 6) * 1.08, h = top(x) - 0.1, r = i % 3 == 0 ? 0.15 : 0.10, lean = () => (rnd() - 0.5) * 0.05;
		parts.push(bar([[x, 0.5, 0], [x + lean(), h * 0.35, lean()], [x + lean(), h * 0.7, lean()], [x, h, 0]], r, 7, { flat: 0.8 }), spike([x, 0.55, 0], [0, -1, 0], 0.6, r * 1.25, [0, 0, 0], 6));
		for (const y of [2.6, 6.2, 9.8]) if (y < h) parts.push(cap([x, y, -0.14], [0, 0, -1], 0.11, 0.09), cap([x, y, 0.14], [0, 0, 1], 0.11, 0.09));
	}
	for (const y of [2.6, 6.2, 9.8]) { const w = y < 8 ? 6.9 : 7 * Math.sqrt(1 - ((y - 8) / 7) ** 2) - 0.1; parts.push(bar([[-w, y, 0], [0, y, 0.02], [w, y, 0]], 0.16, 6, { flat: 0.5, up: [0, 0, 1] })); }
	const arc = []; for (let k = 0; k <= 24; k++) { const a = Math.PI * k / 24; arc.push([Math.cos(a) * 6.9, 8 + Math.sin(a) * 6.9, 0]); }
	parts.push(bar(arc, 0.16, 7, { up: [0, 0, 1] }));
	return join(parts);
}
// A wheel of iron that hangs level: two rims, spokes, a cup for each candle (top at the origin's height).
function wheel() {
	const parts = [], flat = (r, y) => circle([0, y, 0], r, 40, (x, z) => [x, 0, z]);
	parts.push(bar(flat(4.5, -0.12), 0.12, 7, { up: [0, 1, 0.01] }), bar(flat(4.5, -0.55), 0.06, 6, { up: [0, 1, 0.01] }), bar(flat(2.3, -0.12), 0.09, 6, { up: [0, 1, 0.01] }));
	parts.push(bar([[0, 0.1, 0], [0, 0.05, 0], [0, -0.9, 0], [0, -1.15, 0]], [0.05, 0.28, 0.34, 0.03], 10));
	for (let i = 0; i < 8; i++) {
		const a = i / 8 * 2 * Math.PI, d = [Math.cos(a), 0, Math.sin(a)], p = (r, y) => V.add(V.mul(d, r), [0, y, 0]);
		parts.push(bar([p(0.2, -0.14), p(2.3, -0.12), p(4.5, -0.12)], [0.10, 0.075, 0.09], 6), bar(bez(p(0.3, -0.85), p(2.6, -0.95), p(4.45, -0.5), 8), 0.05));
		parts.push(bar([p(4.5, -0.1), p(4.5, -0.58)], 0.05), spike(p(4.5, -0.55), [0, -1, 0], 0.55, 0.06, [0, 0, 0], 6));
		if (i % 2 == 0) parts.push(bar([p(4.4, -0.05), p(0.12, 5.0)], 0.04));   // (the four chains' rods up to its ring)
	}
	for (let i = 0; i < 24; i++) { const a = (i + 0.5) / 24 * 2 * Math.PI; parts.push(cap([Math.cos(a) * 4.5, -0.06, Math.sin(a) * 4.5], [0, 1, 0], 0.15, 0.10)); }
	parts.push(bar(circle([0, 5.1, 0], 0.2, 14, (x, y) => [x, y, 0]), 0.05, 6, { up: [0, 0, 1] }));
	return join(parts);
}
exports.build = () => ({ grille: grille(), wheel: wheel(), torch: torch(), hook: hook(), hook_ring: ring(), chain: chain() });
