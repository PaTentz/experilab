// The park's rocks, for its hill (RockPiece): old grey stone in tilted layers, cracked, moss on top. Each stands on its origin and goes on under it, so it can lean into a slope. Its face is to the north (-Z).
const { add, sub, mul, dot, norm, mix, lerp, clamp, step, rnd, reseed, noise, shape, skin, join } = require('./carve.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + 3.1, p[2] * f + 7.7), tint = (c, k) => c.map(x => x * k), smax = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.max(a, b) + h * h * k * 0.25; };

// The layers it was laid down in: how far each one sticks out, and the gap between two (0 to 1). bed: which way is up in them.
function layers(bed, thick, seed, from) {
	reseed(seed); const at = [from]; while (at[at.length - 1] < 6) at.push(at[at.length - 1] + thick * mix(0.45, 1.5, rnd()));
	const out = at.map(() => rnd());
	return p => { const h = dot(p, bed) + 0.16 * (n3(p, 0.8, seed) - 0.5) + 0.05 * (n3(p, 3.1, seed) - 0.5); let i = 0; while (i < at.length - 2 && at[i + 1] < h) i++; const e = Math.min(h - at[i], at[i + 1] - h); return { out: out[i], gap: step(0.055, 0.012, e), edge: step(0.14, 0.0, e) }; };
}
// Cracks across the layers: [middle, way it runs through, how wide, from this height up]
const crack = list => p => { let k = 0; for (const [c, n, w] of list) { const q = sub(p, c), d = Math.abs(dot(q, n) + 0.22 * (n3(p, 1.3, c[0] * 3) - 0.5) + 0.07 * (n3(p, 5, 4) - 0.5)); k = Math.max(k, step(w, w * 0.25, d)); } return k; };

function stone(lay, cr, deep) {
	const gone = p => Math.max(lay(p).gap * step(0.25, 0.55, n3(p, 0.9, 21)), cr(p));
	return { kind: 10, bump: p => 0.016 * (n3(p, 6) - 0.5) + 0.008 * (n3(p, 17) - 0.5), gone,
		col: (p, n, i) => {
			const g = gone(p); i.ink = clamp(Math.max(i.ink * 0.55, g * 0.95));
			const l = lay(p), worn = 0.42 * l.out + 0.30 * n3(p, 1.7, 9) + 0.30 * (i.out - 0.4) + 0.10 * n3(p, 11, 1);
			let c = lerp([0.27, 0.27, 0.29], [0.60, 0.58, 0.54], clamp(worn));
			c = lerp(c, [0.36, 0.30, 0.22], 0.45 * step(0.55, 0.75, n3(p, 1.1, 31)));                                    // (rust in the stone)
			c = lerp(c, [0.17, 0.18, 0.19], 0.55 * step(0.52, 0.80, n3([p[0] * 2.6, p[1] * 0.30, p[2] * 2.6], 1.6, 11)) * (1 - clamp(n[1] * 1.3)));   // (where the rain runs down)
			c = lerp(c, [0.70, 0.71, 0.58], 0.60 * step(0.70, 0.78, n3(p, 5.2, 41)) * step(0.1, 0.5, n[1] + 0.3));         // (lichen)
			const moss = step(0.50, 0.66, 0.62 * clamp(n[1]) + 0.36 * n3(p, 1.9, 5) + 0.14 * n3(p, 8, 2) + 0.10 * i.ink - 0.10);
			c = lerp(c, tint([0.21, 0.36, 0.09], 0.72 + 0.6 * n3(p, 19)), 0.92 * moss);
			return tint(c, 1 - 0.66 * step(0.10, 0.75, i.ink));
		} };
}
// One block of it: flat sides round a middle, [way, how far out] each, softened a little; the layers step in and out of its steep sides.
function lump(S, lay, c, sides, soft, k = 0.02) {
	const N = sides.map(([w, d]) => [norm(w), d]), R = Math.max(...N.map(q => q[1])) * 1.6;
	const d = (x, y, z) => { const p = [x, y, z], q = sub(p, c); let e = -9; for (const [w, far] of N) e = smax(e, dot(q, w) - far, soft); if (Math.abs(e) > 0.6) return e; const l = lay(p); return (e + 0.17 * (1 - l.out) + 0.10 * S.gone(p) + 0.12 * (n3(p, 0.9, 3) - 0.5)) * 0.72; };
	return shape(S, d, sub(c, [R, R, R]), add(c, [R, R, R]), { k });
}
// Sides all round (nearly upright), a top that leans, a bottom.
function around(seed, wide, deep, up, down, lean, many = 7) {
	reseed(seed); const out = [[lean, up], [[0, -1, 0], down]], turn = rnd() * 6.28;
	for (let i = 0; i < many; i++) { const a = turn + (i + 0.55 * (rnd() - 0.5)) / many * 6.283, x = Math.sin(a), z = Math.cos(a); out.push([[x, mix(-0.06, 0.32, rnd()), z], 1 / Math.hypot(x / wide, z / deep) * mix(0.86, 1.05, rnd())]); }
	for (let i = 0; i < 3; i++) { const a = rnd() * 6.283; out.push([[Math.sin(a), 0.9, Math.cos(a)], up * 0.62 + 0.42 * Math.min(wide, deep) * mix(0.7, 1.0, rnd())]); }   // (corners knocked off its top)
	return out;
}
function hull(m, ways = 64) {   // what's solid of it: its farthest points all round
	const seen = new Map();
	for (let i = 0; i < ways; i++) { const y = 1 - 2 * (i + 0.5) / ways, r = Math.sqrt(1 - y * y), a = i * 2.39996323, w = [r * Math.cos(a), y, r * Math.sin(a)]; let best = -1e9, at = 0; for (let j = 0; j < m.P.length; j++) { const d = dot(m.P[j], w); if (d > best) { best = d; at = j; } } seen.set(at, m.P[at]); }
	return [...seen.values()];
}
function rock(seed, bed, thick, cracks, lumps, cell, soft, from = -3) {
	const lay = layers(norm(bed), thick, seed, from), S = stone(lay, crack(cracks)), parts = lumps.map(l => lump(S, lay, l[0], l[1], soft));
	const m = join([skin(parts, cell, { ink: 0.11, big: 7 })]);
	// each block by itself is solid, so what's hollow between two stays open
	m.solids = lumps.length < 2 ? [hull(m)] : parts.map(s => hull(skin([s], cell * 2)));
	return m;
}
const BED = [0.10, 0.97, 0.20];   // (all of them lay in the same hillside: their layers tilt the same way)
module.exports = { pieces: {
	// the crag: four broad blocks in a row, 8 m wide, the same layers running through all of them; flat on top, to stand on
	crag: () => rock(301, [0.07, 0.985, 0.13], 0.56, [[[-1.25, 1, 0], [0.96, 0.10, 0.25], 0.09], [[1.55, 1, 0], [0.92, -0.16, 0.30], 0.08], [[0.5, 1, 0], [0.90, 0.26, -0.2], 0.05], [[-2.9, 1, 0], [0.93, 0.20, -0.2], 0.05], [[3.1, 1, 0], [0.88, 0.1, 0.4], 0.05]],
		[[[-2.55, 0.8, 0.15], around(11, 1.55, 1.75, 1.75, 3.4, [0.05, 0.99, 0.10])], [[0.15, 1.0, 0.0], around(12, 1.75, 2.10, 2.05, 3.6, [-0.03, 0.99, 0.08], 8)], [[2.75, 0.6, 0.25], around(13, 1.40, 1.65, 1.55, 3.2, [-0.08, 0.98, 0.12])], [[4.45, 0.2, 0.5], around(14, 1.05, 1.25, 1.0, 2.8, [-0.16, 0.97, 0.10])]], 0.185, 0.10, -5),
	// a tall one that leans
	tooth: () => rock(302, [0.22, 0.95, 0.16], 0.46, [[[0.25, 1, 0], [0.92, 0.12, 0.35], 0.05]], [[[0, 0.9, 0], around(23, 1.15, 1.05, 2.05, 2.0, [0.24, 0.94, 0.12], 6)]], 0.145, 0.16),
	// a broad low one
	table: () => rock(303, BED, 0.40, [[[0.55, 0.5, 0], [0.95, 0.05, -0.30], 0.05]], [[[0, 0.35, 0], around(34, 1.65, 1.25, 0.95, 1.4, [0.05, 0.99, 0.10])]], 0.145, 0.16),
	boulder: () => rock(304, [0.3, 0.93, -0.1], 0.38, [[[0.1, 0.4, 0], [0.8, 0.2, 0.5], 0.035]], [[[0, 0.35, 0], around(45, 0.95, 0.80, 0.72, 0.95, [0.12, 0.98, -0.1])]], 0.105, 0.20),
	stone: () => rock(305, [-0.2, 0.95, 0.2], 0.30, [], [[[0, 0.16, 0], around(56, 0.55, 0.46, 0.36, 0.6, [-0.1, 0.98, 0.1], 6)]], 0.08, 0.18),
} };
