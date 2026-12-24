// Windbag's skin again (windbag_skin.js), as it's drawn when he's full: no folds, stretched thin, its veins showing.
//   bash tools/bodies/windbag_skin.sh
const W = require('./windbag_skin.js'), { V, clamp, mix } = require('../comic/kit.js'), { dir, frame, turn, LEAN, belt, NAILS, SEAMS, EYE, MOUTH, THREAD, RUST, RAD } = W.PUT;
const TAU = Math.PI * 2, big = W.comic.big;
exports.build = W.build;
exports.comic = {
	...W.comic,
	ink: { ...W.comic.ink, shut: 0, folds: 0, forms: 0, under: 0, nicks: 0, black: 0.1, ridge: 0, blotch: 0 },
	pieces: { skin: { hand: (q, S, T) => taut(q, T) } },
};
const PEAR = Array.from({ length: 101 }, (_, i) => W.PUT.pear(i / 100));
const place = p => { const t = [0, 0]; let best = 1e9; for (let i = 0; i <= 100; i++) { const [r, y] = PEAR[i], d = Math.hypot(Math.hypot((p[0] - LEAN(y)) / 1.05, p[2] / 0.97) - r, p[1] - y); if (d < best) { best = d; t[1] = i / 100; } } t[0] = Math.atan2((p[0] - LEAN(p[1])) / 1.05, -p[2] / 0.97) / RAD; return t; };
function tone(p, T) {   // (bright in the middle of every panel, its own colour toward the seams)
	const [d, t] = place(p), side = Math.sin(t * Math.PI), seam = Math.min(...SEAMS.map(x => Math.abs(turn(d, x)) * RAD * side), Math.abs(t - belt(d)) * Math.PI);
	return 0.5 + 0.30 * T.step(0.20, 0.52, seam + (T.noise(p[0] * 3, p[1] * 3, p[2] * 3) - 0.5) * 0.22) * T.step(0.80, 0.55, t) - 0.22 * T.step(0.075, 0.03, seam);
}
function line(q, T, places, wide, shape, to) {
	const pts = [], ns = [], w = []; places.forEach(([d, t], i) => { const f = frame(dir(d, t), 'rest'); pts.push(V.mul(f.p, big)); ns.push(f.n); w.push(wide * shape(i / (places.length - 1)) * (0.8 + 0.4 * T.noise(d * 0.13, t * 21, 3.3))); }); q.stroke(pts, w, ns, to ? { to } : {});
}
function taut(q, T) {
	const one = () => 1, thin = k => Math.pow(1 - k, 0.7);
	for (const s of SEAMS) line(q, T, Array.from({ length: 61 }, (_, i) => [s, 0.05 + (s === 179 ? 0.89 : belt(s) - 0.05) * i / 60]), 0.0062, one);
	for (let d = -180; d < 180; d += 10) line(q, T, Array.from({ length: 5 }, (_, i) => [d + i * 2.7, belt(d + i * 2.7)]), 0.0060, one);
	// what strains: short lines out from both sides of the seams
	for (const s of SEAMS) for (let t = 0.12; t < (s === 179 ? 0.9 : belt(s) - 0.03); t += 0.030 + T.rnd() * 0.012) for (const e of [1, -1]) { const l = 4 + T.rnd() * 7, k = 1 / Math.max(Math.sin(t * Math.PI), 0.35); line(q, T, [0, 0.33, 0.66, 1].map(x => [s + e * (2.2 + x * l) * k, t + (T.rnd() - 0.5) * 0.004]), 0.0040, thin); }
	for (let d = -178; d < 180; d += 7 + T.rnd() * 3) for (const e of [1, -1]) { const l = 0.02 + T.rnd() * 0.035; line(q, T, [0, 0.33, 0.66, 1].map(x => [d, belt(d) + e * (0.012 + x * l)]), 0.0040, thin); }
	// the skin pulled out to each nail
	for (const n of NAILS) {
		const t = Math.acos(n.u[1]) / Math.PI, d = Math.atan2(n.u[0], -n.u[2]) / RAD, k = 1 / Math.max(Math.sin(t * Math.PI), 0.3), a0 = T.rnd() * 6; line(q, T, Array.from({ length: 13 }, (_, i) => { const a = i / 12 * TAU; return [d + Math.cos(a) * 1.8 * k, t + Math.sin(a) * 0.0101]; }), 0.0050, one);
		for (let i = 0; i < 5; i++) { const a = a0 + i * TAU / 5 + (T.rnd() - 0.5) * 0.5, l = 0.7 + T.rnd() * 0.8, c = Math.cos(a), s = Math.sin(a); line(q, T, [0, 0.33, 0.66, 1].map(x => { const r = 2.2 + x * 2.8 * l; return [d + c * r * k, t + s * r * 0.0057]; }), 0.0034, thin); }
	}
	for (let i = 0; i < 15; i++) { const a = i / 15 * TAU, l = 0.10 + 0.10 * T.rnd(); line(q, T, [0, 0.33, 0.66, 1].map(k => { const r = 0.15 + k * l * 1.6; return [Math.sin(a) * r / (1.13 * RAD), MOUTH[1] - Math.cos(a) * r / 3.1]; }), 0.0052, thin); }
	for (let i = 0; i < 18; i++) line(q, T, [0, 0.33, 0.66, 1].map(k => [i * 20 + 6 * T.noise(i, 1, 1), 0.02 + k * (0.05 + 0.06 * T.rnd())]), 0.0050, thin);
	for (const s of [1, -1]) line(q, T, [[4, 0.350], [7, 0.338], [11, 0.335], [15, 0.341], [18, 0.354]].map(([d, t]) => [d * s, t]), 0.0070, k => Math.pow(Math.sin(Math.PI * clamp(k, 0.02, 0.98)), 0.7));
	const v = new Float32Array(q.ink.length).fill(-1); W.veins(T, (p, w) => line(q, T, p, w * 1.75, k => Math.pow(1 - k * 0.8, 0.6), v));
	for (let i = 0; i < v.length; i++) if (q.own[i] >= 0 && Math.round(q.C[q.I[q.own[i]] * 4 + 3] * 10) === 0) q.paint[i] = v[i] > 0 ? -0.58 : tone([q.X[i * 3] / big, q.X[i * 3 + 1] / big, q.X[i * 3 + 2] / big], T) - 0.626;   // (0.626: what a flat spot has by itself)
}
