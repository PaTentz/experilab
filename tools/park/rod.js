// What the park's leprechauns fish with: a long crooked branch, a string of bast at its end down to the water, a feather and a knot of wood on it. As big as in the game; held at 0,0,0, its tip along -Z.
const { add, sub, mul, norm, mix, rnd, reseed, noise, bez, tube, leaf, join, egg, skin } = require('./carve.js');
const n3 = (p, f) => noise(p[0] * f, p[1] * f + 3.1, p[2] * f + 7.7), tint = (c, k) => c.map(x => x * k);
const BARK = { kind: 5, col: (p, n, i) => tint([0.36, 0.24, 0.14], 0.65 + 0.7 * n3([p[0] * 3, p[1] * 3, p[2] * 0.4], 60)) }, BAST = { kind: 1, col: p => tint([0.62, 0.55, 0.38], 0.8 + 0.4 * n3(p, 90)) }, CORK = { kind: 5, col: p => tint([0.70, 0.52, 0.28], 0.8 + 0.4 * n3(p, 120)) }, GREEN = { kind: 7, col: (p, n, i) => tint([0.22, 0.38, 0.12], 0.7 + 0.5 * i.along) };
// (its tip bends down a little; the string hangs from there as he holds it: 0.36 up)
const UP = 0.36, LONG = 2.02, down = norm([0, -Math.cos(UP), Math.sin(UP)]), at = t => [0.018 * Math.sin(t * 5.2) + 0.007 * Math.sin(t * 13), 0.012 * Math.sin(t * 7 + 1) - 0.075 * Math.pow(Math.max(0, t) / LONG, 3), -t];
function rod() {
	reseed(9);
	const pts = Array.from({ length: 27 }, (_, i) => at(-0.16 + (LONG + 0.16) * i / 26)), parts = [tube(BARK, pts, pts.map((_, i) => mix(0.0105, 0.0030, Math.pow(i / 26, 0.8)) * (0.9 + 0.2 * rnd())), 7)];
	for (const [t, a, l] of [[0.62, 0.7, 0.06], [1.05, 2.6, 0.085], [1.42, -0.9, 0.05]]) { const w = norm([Math.cos(a), Math.sin(a) * 0.8 + 0.3, -1.1]), b = add(at(t), mul(w, l)); parts.push(tube(BARK, bez(at(t), add(at(t), mul(w, l * 0.5)), b, 3), [0.0050, 0.0040, 0.0030, 0.0012], 5), leaf(GREEN, b, w, [0, 1, 0], 0.045, 0.011)); }
	const tip = at(LONG - 0.012), fall = Array.from({ length: 13 }, (_, i) => add(add(tip, mul(down, 1.12 * i / 12)), [0.006 * Math.sin(i * 0.9), 0, 0]));
	for (let i = 0; i < 4; i++) parts.push(tube(BAST, Array.from({ length: 9 }, (_, j) => { const a = j / 8 * Math.PI * 2; return add(at(LONG - 0.010 - i * 0.004), [Math.sin(a) * 0.0050, Math.cos(a) * 0.0050, 0]); }), Array(9).fill(0.0018), 4));
	parts.push(tube(BAST, fall, fall.map(() => 0.0017), 4));
	const c = add(tip, mul(down, 0.985)); parts.push(tube(CORK, [-0.022, -0.016, 0, 0.016, 0.022].map(h => add(c, mul(down, h))), [0.004, 0.011, 0.014, 0.010, 0.003], 9));
	return join(parts);
}
module.exports = { pieces: { rod } };
