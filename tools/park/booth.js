// The Consultant's booth (trial only, 2026-12-25): the same sizes as his boxes in scenes/npc/consultant.tscn (his desk, its two posts, the sign), as old varnished wood with worn gold on it. Forward is -Z.
const { add, sub, mul, norm, cross, lerp, clamp, step, rnd, reseed, noise, ridge, limb, ball, egg, block, shape, skin, join } = require('./carve.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + o * 1.7, p[2] * f - o), tint = (c, k) => c.map(x => x * k), smax = (k, ...v) => v.reduce((a, b) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.max(a, b) + h * h * k * 0.25; });
const wood = (base, long) => ({ kind: 5, uv: p => long === 0 ? [p[1] + p[2], p[0]] : [p[0] + p[2], p[1]], bump: p => { const q = p.slice(); q[long] *= 0.12; return 0.0035 * (n3(q, 34) - 0.5) - 0.004 * step(0.74, 0.80, n3(p, 16, 9)); }, col: (p, n, i) => { const q = p.slice(); q[long] *= 0.10; const g = n3(q, 46), worn = step(0.35, 0.95, i.out) * step(0.30, 0.60, n3(p, 9, 4)); return tint(lerp(lerp(base, tint(base, 0.55), g), [0.62, 0.46, 0.30], 0.75 * worn), (0.80 + 0.35 * n3(p, 4)) * (1 - 0.6 * step(0.08, 0.6, i.ink))); } });
const GILT = { kind: 8, bump: p => 0.002 * (n3(p, 40) - 0.5), col: (p, n, i) => lerp(tint([0.80, 0.58, 0.20], (0.80 + 0.3 * n3(p, 30)) * (1 - 0.55 * step(0.1, 0.7, i.ink))), [0.24, 0.12, 0.07], 0.35 * step(0.55, 0.85, n3(p, 5, 6))) };
const UP = wood([0.42, 0.21, 0.105], 1), ALONG = wood([0.36, 0.175, 0.085], 0), TOP = wood([0.50, 0.28, 0.13], 0), BOARD = { kind: 5, uv: p => [p[1], p[0]], bump: p => 0.002 * (n3([p[0] * 0.1, p[1], p[2]], 40) - 0.5), col: (p, n, i) => tint(lerp([0.13, 0.07, 0.20], [0.24, 0.13, 0.09], step(0.66, 0.72, n3(p, 7, 3) * 0.6 + n3(p, 30) * 0.4)), (0.8 + 0.4 * n3([p[0] * 0.1, p[1], p[2]], 30)) * (1 - 0.55 * step(0.1, 0.7, i.ink))) };
const box = (stuff, c, h, o = {}) => block(stuff, c, h, [0, 0, 0], o.round ?? 0.012, { k: 0.004, ...o });
function desk() {
	reseed(81);
	const gold = [];
	const s = [box(ALONG, [0, 0.42, -0.75], [1.555, 0.40, 0.455]), box(ALONG, [0, 0.065, -0.75], [1.60, 0.065, 0.50]), box(TOP, [0, 0.872, -0.75], [1.65, 0.038, 0.55], { round: 0.022 }), box(GILT, [0, 0.815, -0.75], [1.605, 0.018, 0.505], { round: 0.010 })];
	for (const x of [-1.56, -0.52, 0.52, 1.56]) s.push(box(UP, [x, 0.46, -1.222], [0.055, 0.345, 0.030]), box(UP, [x, 0.46, -0.278], [0.055, 0.345, 0.030]));
	for (const x of [-1.04, 0, 1.04]) {   // three panels in front, a gold line round each, a lozenge in its middle
		s.push(box(UP, [x, 0.46, -1.207], [0.385, 0.250, 0.020], { round: 0.016 }));
		gold.push(shape(GILT, (px, y, z) => { const a = Math.abs(px - x) - 0.425, b = Math.abs(y - 0.46) - 0.290, d = Math.max(a, b); return smax(0.006, Math.abs(d) - 0.010, Math.abs(z + 1.210) - 0.014); }, [x - 0.45, 0.14, -1.24], [x + 0.45, 0.78, -1.19]), shape(GILT, (px, y, z) => smax(0.01, (Math.abs(px - x) * 0.62 + Math.abs(y - 0.46) - 0.120) * 0.8, Math.abs(z + 1.228) - 0.020), [x - 0.22, 0.31, -1.27], [x + 0.22, 0.61, -1.19]));
	}
	for (const q of [1, -1]) s.push(box(UP, [q * 1.565, 0.46, -0.75], [0.020, 0.270, 0.340], { round: 0.016 }));
	return join([skin(s, 0.026, { ink: 0.032, big: 2.4 }), ...gold.map(g => skin([g], 0.0095, { ink: 0.012 }))]);
}
function frame() {
	reseed(82);
	const s = [];
	for (const q of [1, -1]) {   // posts turned on a lathe
		const x = q * 1.6, z = 0.45;
		s.push(limb(UP, [x, 0.0, z], null, [x, 4.70, z], 0.060, 0.056, 0.060), box(UP, [x, 0.42, z], [0.082, 0.42, 0.082], { round: 0.014 }), box(GILT, [x, 0.86, z], [0.092, 0.022, 0.092], { round: 0.012 }));
		for (const [y, r] of [[0.95, 0.080], [1.05, 0.066], [2.30, 0.078], [2.38, 0.092], [2.46, 0.078], [3.92, 0.074], [4.00, 0.086]]) s.push(egg(y === 2.38 || y === 4.00 ? GILT : UP, [x, y, z], [r, 0.036, r], [0, 0, 0], { k: 0.02 }));
		s.push(limb(UP, [x - q * 0.03, 3.62, z], [x - q * 0.10, 3.95, z], [x - q * 0.44, 4.10, z], 0.040, 0.034, 0.034, { k: 0.02 }));
	}
	s.push(box(BOARD, [0, 4.60, 0.455], [1.76, 0.46, 0.040]), box(UP, [0, 4.60, 0.500], [1.70, 0.40, 0.030]));
	s.push(shape(GILT, (x, y, z) => { const a = Math.abs(x) - 1.755, b = Math.abs(y - 4.60) - 0.455, d = Math.max(a, b); return smax(0.012, Math.abs(d) - 0.048, Math.abs(z - 0.45) - 0.066); }, [-1.82, 4.08, 0.37], [1.82, 5.12, 0.53]));
	s.push(egg(GILT, [0, 5.12, 0.45], [0.26, 0.12, 0.055], [0, 0, 0], { k: 0.05 }), ...[1, -1].map(q => limb(GILT, [q * 0.20, 5.10, 0.45], [q * 0.55, 5.17, 0.45], [q * 0.86, 5.075, 0.45], 0.045, 0.034, 0.018, { k: 0.04 })), ...[1, -1].map(q => ball(GILT, [q * 1.77, 5.09, 0.45], 0.075)));
	return join([skin(s, 0.028, { ink: 0.034, big: 2.6 })]);
}
module.exports = { pieces: { desk, frame } };
