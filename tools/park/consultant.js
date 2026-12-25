// The Consultant as a real man: far too big a chest and shoulders for the cheap, shiny rental suit they're bursting out of, tiny legs, a small head, slicked hair, dark glasses, a grin.
// In his Body's own metres (scenes/npc/consultant.tscn; the game makes him 1.2 times that). The arms hang from their shoulder, the forearms from their elbow, the head from its pivot; right side made, the left is its mirror.
const { add, sub, mul, dot, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, ridge, field, limb, ball, egg, block, shape, pair, skin, tube, bez, lock, join } = require('./carve.js');
const { hand: made } = require('./hands.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + o * 1.7, p[2] * f - o), tint = (c, k) => c.map(x => x * k);
const near = (p, c, r0, r1) => 1 - step(r0, r1, Math.hypot(p[0] - c[0], p[1] - c[1], p[2] - c[2]));
const smax = (k, ...v) => v.reduce((a, b) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.max(a, b) + h * h * k * 0.25; });   // (the larger, its corner rounded: a sharp edge comes out ragged)
const cut = o => ({ ...o, cut: true });
const crease = (p, a, f = 9, o = 0) => { const n = noise(p[0] * f + o, p[1] * f * 0.8 + 2, p[2] * f), m = noise(p[0] * f * 2.1, p[1] * f * 2.3 + o, p[2] * f * 2.1); return a * (Math.pow(ridge(n * 2.6), 2) - 0.35 + 0.45 * (Math.pow(ridge(m * 2.2), 2) - 0.35)); };
const NAVY = [0.155, 0.185, 0.36], TAN = [0.80, 0.47, 0.29], RED = [0.72, 0.27, 0.19];
const suit = (bump, uv) => ({ kind: 9, bump, uv, col: (p, n, i) => tint(lerp(NAVY, [0.30, 0.34, 0.55], 0.35 * step(0.45, 1, i.out)), (0.86 + 0.2 * n3(p, 7)) * (1 - 0.62 * step(0.08, 0.62, i.ink))) });
const round = p => [Math.atan2(p[0], -p[2]) * 0.26, p[1]];
const SHIRT = { kind: 1, bump: p => crease(p, 0.0035, 13, 4), col: (p, n, i) => tint([0.87, 0.86, 0.84], (0.92 + 0.1 * n3(p, 20)) * (1 - 0.5 * step(0.1, 0.7, i.ink))) };
const TIE = { kind: 1, bump: p => crease(p, 0.0018, 16, 7), col: (p, n, i) => tint(lerp([0.70, 0.085, 0.10], [0.50, 0.04, 0.07], step(0.35, 0.65, ridge((p[0] + p[1] * 0.8) / 0.055))), 1 - 0.5 * step(0.1, 0.7, i.ink)) };
const GOLD = { kind: 8, col: (p, n, i) => tint([0.78, 0.55, 0.20], (0.8 + 0.4 * n3(p, 120)) * (1 - 0.5 * i.ink)) };
const SHOE = { kind: 4, bump: p => 0.0025 * Math.pow(ridge(p[2] / 0.022), 5) * step(-0.10, -0.07, p[2]) * step(-0.03, -0.05, p[2]) * step(0.045, 0.06, p[1]), col: (p, n, i) => tint([0.13, 0.060, 0.038], 1 - 0.6 * i.ink) };
const FLESH = { kind: 0, bump: p => 0.0016 * (n3(p, 34) - 0.5) + 0.0022 * Math.pow(ridge(n3(p, 11) * 2.4), 9), col: (p, n, i) => { let c = lerp(TAN, RED, 0.10 + 0.45 * step(0.35, 0.9, i.out)); return tint(c, (0.88 + 0.24 * n3(p, 18)) * (1 - 0.55 * step(0.1, 0.7, i.ink))); } };
const NAIL = { kind: 4, col: () => [0.88, 0.68, 0.58] };
const HAIR = { kind: 4, bump: p => 0.0040 * (Math.pow(ridge(Math.atan2(p[0], p[1] - 0.01) * 6.0 + 0.5 * noise(p[2] * 16, p[0] * 8, 1)), 0.7) - 0.6), col: (p, n, i) => tint(lerp([0.095, 0.055, 0.040], [0.20, 0.12, 0.08], step(0.5, 1, i.out)), 1 - 0.7 * step(0.1, 0.7, i.ink)) };

// ---------------------------------------------------------------- chest, jacket, shirt, neck
const open = y => y > 0.90 ? 0.012 + 0.135 * step(0.90, 1.36, y) : 0.004 + (0.90 - y) * 0.34;   // half the jacket's opening at that height
function jacket() {
	reseed(71);
	const M = { kind: 1, col: () => [1, 1, 1] }, lo = [-0.42, 0.60, -0.30], hi = [0.42, 1.50, 0.30];
	const body = [egg(M, [0, 0.73, 0.005], [0.196, 0.135, 0.146], [0, 0, 0], { k: 0.05 }), egg(M, [0, 0.93, 0.0], [0.202, 0.20, 0.158], [0, 0, 0], { k: 0.06 }), egg(M, [0, 1.17, -0.010], [0.300, 0.185, 0.190], [0.06, 0, 0], { k: 0.06 }), ...pair(egg(M, [0.115, 1.190, -0.095], [0.135, 0.100, 0.100], [0.1, 0, -0.15], { k: 0.025 })), ...pair(limb(M, [0.02, 1.375, 0.02], [0.17, 1.365, 0.015], [0.32, 1.300, 0.0], 0.088, 0.088, 0.095, { k: 0.05 })), ...pair(limb(M, [0.13, 1.28, 0.09], null, [0.15, 1.05, 0.10], 0.090, 0.075, 0.05, { k: 0.04 }))];
	const f = field(body);
	// the pull of the one button that still holds: folds from it out to his sides
	const pull = p => { const x = Math.abs(p[0]), y = p[1] - 0.895, a = Math.atan2(y, x + 0.004), r = Math.hypot(x, y); return p[2] < 0 ? 0.0115 * (Math.pow(ridge(a * 2.6 + 0.12 * noise(p[0] * 9, p[1] * 9, 2)), 2.2) - 0.35) * step(0.012, 0.05, r) * step(0.27, 0.09, r) : 0.010 * (Math.pow(ridge(p[1] * 9 - Math.abs(p[0]) * 3 + 0.3 * noise(p[0] * 6, p[1] * 6, 9)), 2) - 0.35) * step(0.70, 0.80, p[1]) * step(1.12, 0.98, p[1]); };
	const seam = p => -0.0060 * step(0.016, 0.0, Math.abs(p[0])) * (p[2] > 0 ? 1 : 0) * step(1.40, 1.36, p[1]);
	const CLOTH = suit(p => pull(p) + crease(p, 0.0042, 6, 3) + seam(p), round), LAPEL = suit(p => crease(p, 0.0020, 8, 5), p => [p[0] * 0.8 - p[1] * 0.45, p[1]]);
	const s = [];
	s.push(shape(SHIRT, (x, y, z) => Math.max(f(x, y, z) - 0.001, 0.67 - y, y - 1.355, Math.abs(x) - open(y) - 0.05, z), lo, hi));
	s.push(shape(CLOTH, (x, y, z) => Math.max(f(x, y, z) - 0.013, 0.640 + 0.10 * Math.abs(x) * (z < 0 ? 1 : 0) - y, y - 1.425 - 0.05 * step(0.0, 0.08, z), z < 0.02 ? (open(y) - Math.abs(x)) * 0.8 : -1), lo, hi));
	// peak lapels, far too wide
	const lap = (x, y) => { const a = Math.abs(x) - open(y), w = 0.012 + 0.118 * step(0.91, 1.205, y), top = 1.205 + 0.42 * a; return Math.max(-a, a - w, (y - top) * 0.85, 0.905 - y); };
	s.push(shape(LAPEL, (x, y, z) => smax(0.014, f(x, y, z) - 0.0265, lap(x, y), z + 0.02), lo, hi));
	const col = (x, y) => { const a = Math.abs(x) - open(y); return Math.max(-a - 0.002, a - 0.066 - 0.10 * step(1.24, 1.38, y), 1.222 + 0.30 * a - y, y - 1.45); };
	s.push(shape(LAPEL, (x, y, z) => smax(0.014, f(x, y, z) - 0.0265, z < 0.01 ? col(x, y) : Math.max(1.370 - y, Math.abs(x) - 0.17)), lo, hi));
	// pockets, their flaps; a handkerchief
	for (const q of [1, -1]) s.push(shape(LAPEL, (x, y, z) => { const a = q * x; return smax(0.012, f(x, y, z) - 0.0255, Math.abs(a - 0.135) - 0.062, Math.abs(y - 0.795 + 0.10 * (a - 0.135)) - 0.022, z); }, lo, hi));
	s.push(shape(SHIRT, (x, y, z) => smax(0.010, f(x, y, z) - 0.0310, Math.abs(x + 0.222) - 0.030, Math.max(1.125 - y, y - 1.152 - 0.014 * ridge((x + 0.222) / 0.030)), z), lo, hi));
	// the button, and the holes where the others were
	const zAt = (x, y) => { let z = -0.32; for (let i = 0; i < 80; i++) { const d = f(x, y, z); if (d < 0.0005) break; z += d * 0.8; } return z; };
	s.push(egg(GOLD, [0, 0.895, zAt(0, 0.895) - 0.017], [0.0165, 0.0165, 0.0075]));
	s.push(...pair(shape(SHIRT, (x, y, z) => { const r = Math.hypot(x, z - 0.010), a = Math.abs(Math.atan2(x, -z + 0.010)), R = 0.1155 - 0.016 * step(1.5, 2.1, a) + 0.020 * (1.445 - y) / 0.07; return smax(0.008, Math.abs(r - R) - 0.0100, a > 1.9 ? 1.418 - y : -1, 1.365 - 0.060 * step(0.80, 0.22, a) - y, y - 1.440 + 0.016 * step(0.6, 0.1, a), (0.20 + 1.6 * (1.40 - y) * (y < 1.40 ? 1 : 0) - a) * 0.11); }, [-0.17, 1.28, -0.17], [0.17, 1.47, 0.17])).slice(0, 1));   // his collar, open: his neck won't fit it
	s.push(limb(FLESH, [0, 1.30, 0.020], [0, 1.44, 0.006], [0, 1.585, 0.004], 0.098, 0.0985, 0.083, { k: 0.02 }), ...pair(limb(FLESH, [0.030, 1.36, -0.082], [0.050, 1.45, -0.060], [0.066, 1.56, -0.012], 0.017, 0.019, 0.020, { k: 0.02 })));
	// the tie's knot and its first piece; the rest hangs from there (it gets shorter with every cut)
	s.push(limb(TIE, [0, 1.396, -0.122], null, [0, 1.350, -0.142], 0.031, 0.028, 0.024, { k: 0.006 }), shape(TIE, (x, y, z) => { const c = tieAt(y); return Math.max(Math.abs(x) - 0.022 - 0.12 * (1.36 - y), Math.abs(z - c - 0.004) - 0.0105, y - 1.36, 1.222 - y); }, [-0.06, 1.22, -0.30], [0.06, 1.38, -0.08]));
	const parts = [skin(s, 0.0080, { ink: 0.013, big: 1.7 })];
	const chain = []; for (let i = 0; i <= 26; i++) { const a = (i / 26 - 0.5) * 2.6; chain.push([Math.sin(a) * 0.106, 1.425 + 0.020 * Math.abs(Math.sin(a)), -Math.cos(a) * 0.104 + 0.004]); } parts.push(tube(GOLD, chain, chain.map((_, i) => 0.0042 + 0.0016 * (i % 2)), 5));
	return join(parts);
}
const tieAt = y => y > 1.19 ? mix(-0.216, -0.142, step(1.19, 1.375, y)) : mix(-0.190, -0.216, step(0.88, 1.17, y));
function tie() {   // (its middle at 0, 0.38 long, as the box was: the game shortens it from its bottom)
	const Y = 1.05, Z = -0.185;
	return join([skin([shape(TIE, (x, y, z) => { const Yy = y + Y, w = 0.0368 + 0.105 * (1.24 - Yy); return Math.max(Math.abs(x) - Math.min(w, 0.062), Math.abs(z + Z - tieAt(Yy) + 0.004 + 0.010 * step(1.20, 1.0, Yy)) - 0.0085, y - 0.19, -0.19 - y + Math.max(0, Math.abs(x) * 0.85)); }, [-0.08, -0.20, -0.09], [0.08, 0.20, 0.07])], 0.0065, { ink: 0.010 })]);
}
function legs() {
	reseed(72);
	const TROUSER = suit(p => crease(p, 0.0065, 11, 8) + 0.0075 * (ridge((p[1] - 0.05) / 0.045) - 0.5) * step(0.22, 0.10, p[1]) + 0.004 * step(0.10, 0.16, Math.abs(p[0])) * step(0.006, 0.0, Math.abs(p[2] + 0.02)), p => [Math.atan2(Math.abs(p[0]) - 0.125, -p[2]) * 0.07, p[1]]);
	const s = [egg(TROUSER, [0, 0.72, 0.0], [0.180, 0.11, 0.135], [0, 0, 0], { k: 0.04 }), ...pair(limb(TROUSER, [0.092, 0.68, 0.0], [0.120, 0.36, -0.012], [0.128, 0.085, 0.006], 0.088, 0.058, 0.049, { k: 0.02 })), ...pair(shape(TROUSER, (x, y, z) => Math.max(Math.hypot(x - 0.128, z - 0.004) - 0.057, Math.abs(y - 0.082) - 0.022) - 0.004, [0.05, 0.05, -0.08], [0.21, 0.12, 0.09], { k: 0.014 }))];
	for (const q of pair(limb(SHOE, [0.128, 0.040, 0.052], [0.135, 0.036, -0.060], [0.150, 0.026, -0.185], 0.046, 0.047, 0.026, { k: 0.01 })).concat(pair(limb(SHOE, [0.128, 0.075, 0.020], null, [0.128, 0.050, 0.0], 0.042, 0.042, 0.042, { k: 0.02 })), pair(block(SHOE, [0.139, 0.006, -0.060], [0.050, 0.018, 0.132], [0, -0.09, 0], 0.016, { k: 0.010 })))) s.push(q);
	s.push(shape(SHOE, (x, y, z) => y - 0.001, [-0.4, -0.2, -0.4], [0.4, 0.01, 0.4], cut({ k: 0.002 })));
	return join([skin(s, 0.0074, { ink: 0.011, big: 1.5 })]);
}

// ---------------------------------------------------------------- his arms: shoulders like doors
const WRIST = -0.330, ELBOW = [0.262, -0.36, 0];
function arm() {   // (one sleeve from his shoulder to its cuff: one shoulder, one upper arm, one elbow, one forearm; it bends at the elbow, see salesman.gd; the hand is its own piece)
	reseed(73);
	const e = ELBOW, y1 = e[1], elbow = p => step(0.10, 0.02, Math.abs(p[1] - y1)), C = suit(p => crease(p, 0.0045, 7, 12) + 0.0055 * (Math.pow(ridge(p[1] / 0.042 + 0.5 * noise(p[0] * 9, 1, p[2] * 9)), 2) - 0.35) * elbow(p) * step(0.05, -0.03, p[2]), p => [Math.atan2(p[0] - 0.255, -p[2]) * 0.115, p[1]]);
	const on = (y, x = 0, z = 0) => [e[0] + x, y1 + y, z], s = [egg(C, [0.125, 0.000, 0.0], [0.200, 0.150, 0.158], [0, 0, -0.12], { k: 0.05 }),
		limb(C, [-0.05, 0.078, 0.0], [0.12, 0.104, 0.0], [0.290, 0.050, 0.0], 0.082, 0.088, 0.088, { k: 0.05, flat: [[0, 1, 0], 0.66] }),   // (the pad)
		limb(C, [0.215, 0.010, 0.0], [0.268, -0.140, -0.006], [e[0], y1, 0.0], 0.132, 0.136, 0.095, { k: 0.06 }), egg(C, [0.262, -0.160, -0.040], [0.105, 0.125, 0.100], [0.08, 0, 0], { k: 0.06 }),   // (one upper arm, one muscle)
		limb(C, on(0), on(-0.110, 0.004, -0.004), on(-0.290), 0.095, 0.100, 0.069, { k: 0.05 }), shape(C, (x, y, z) => y - y1 + 0.281, [0.1, y1 - 0.40, -0.12], [0.40, y1 - 0.28, 0.12], cut({ k: 0.006 })),
		shape(SHIRT, (x, y, z) => smax(0.006, Math.hypot(x - e[0], z) - 0.0595, Math.abs(y - y1 + 0.286) - 0.030), [e[0] - 0.07, y1 - 0.33, -0.07], [e[0] + 0.07, y1 - 0.25, 0.07]), ball(GOLD, on(-0.300, 0.0585, 0.014), 0.0095)];
	return { ...join([skin(s, 0.0078, { ink: 0.012, big: 1.6 })]), bend: [y1 + 0.075, y1 - 0.075] };
}
function hand(how) {
	reseed(76);
	const k = 1.06, h = made(FLESH, WRIST, how, { k, rings: [0, 2] }), parts = [];
	for (const [p, way, r] of h.rings) { const x = norm(cross(way, [0, 0, 1])), y = cross(way, x), pts = []; for (let j = 0; j <= 16; j++) { const a = j / 16 * Math.PI * 2; pts.push(add(p, add(mul(x, Math.cos(a) * r), mul(y, Math.sin(a) * r)))); } parts.push(tube(GOLD, pts, pts.map(() => 0.0036), 6)); }
	const nail = h.nails.map(([p, a, r, way, back]) => shape(NAIL, (x, y, z) => { const d = [x - p[0], y - p[1], z - p[2]], u = dot(d, way), v = dot(d, back), s2 = Math.sqrt(Math.max(0, dot(d, d) - u * u - v * v)); return (Math.hypot(u / (r * 0.95), v / (r * 0.34), s2 / (r * 0.72)) - 1) * r * 0.34; }, p.map(q => q - r * 1.2), p.map(q => q + r * 1.2)));
	parts.push(skin([limb(FLESH, [0, WRIST + 0.055, 0], null, [0, WRIST - 0.008, 0], 0.0430, 0.0385, 0.0350, { k: 0.018, flat: [[1, 0, 0], 0.82] }), ...h.shapes, ...nail], 0.0046, { ink: 0.007 }));
	return join(parts);
}

// ---------------------------------------------------------------- his head (made around its own middle, 1.36 times bigger in the end)
function head() {
	reseed(75);
	const cheekLine = x => -0.052 + 0.5 * x * x * 9;
	const SKIN = { kind: 0, bump: p => { const x = Math.abs(p[0]); let b = 0.0008 * (n3(p, 70) - 0.5); b -= 0.0022 * step(0.0022, 0.0002, Math.abs(p[1] - 0.056 - 0.006 * Math.cos(x * 60))) * step(0.045, 0.030, x) + 0.0020 * step(0.0022, 0.0002, Math.abs(p[1] - 0.068 - 0.005 * Math.cos(x * 60))) * step(0.040, 0.026, x); return b; }, col: (p, n, i) => { const x = Math.abs(p[0]), cheek = near([x, p[1], p[2]], [0.050, -0.022, -0.078], 0.008, 0.036), nose = near(p, [0, -0.022, -0.120], 0.008, 0.026), stub = step(-0.028, -0.060, p[1]) * step(0.02, -0.02, p[2]) * step(0.018, 0.030, Math.hypot(p[0] * 0.55, p[1] + 0.056)); let c = lerp(TAN, RED, clamp(cheek * 0.42 + nose * 0.35 + 0.08)); c = lerp(c, [0.42, 0.29, 0.24], stub * 0.42); return tint(c, (0.93 + 0.14 * n3(p, 34, 8)) * (1 - 0.60 * step(0.10, 0.62, i.ink))); } };
	const MOUTH = { kind: 0, col: () => [0.16, 0.03, 0.035] }, TOOTH = { kind: 4, bump: p => -0.0016 * Math.pow(1 - ridge(p[0] / 0.0098), 6), col: (p, n, i) => (p[0] > 0.0099 && p[0] < 0.0195) ? [0.86, 0.60, 0.20] : tint([0.95, 0.94, 0.90], 1 - 0.55 * i.ink) }, GLASS = { kind: 4, col: () => [0.018, 0.018, 0.026] };
	const s = [egg(SKIN, [0, 0.036, 0.012], [0.074, 0.080, 0.090], [0, 0, 0], { k: 0.02 }), limb(SKIN, [0, 0.0, -0.038], null, [0, -0.080, -0.046], 0.060, 0.058, 0.046, { k: 0.03 }),
		...pair(limb(SKIN, [0.060, -0.040, -0.012], [0.062, -0.085, -0.030], [0.026, -0.108, -0.078], 0.017, 0.021, 0.018, { k: 0.014 })), ball(SKIN, [0, -0.104, -0.088], 0.0235, { k: 0.016 }), ball(SKIN, [0, -0.104, -0.116], 0.0055, cut({ k: 0.008 })),
		...pair(limb(SKIN, [0.006, 0.030, -0.088], [0.034, 0.038, -0.086], [0.064, 0.022, -0.050], 0.0105, 0.012, 0.009, { k: 0.012 })), ...pair(limb(SKIN, [0.034, -0.018, -0.082], [0.054, -0.012, -0.068], [0.070, 0.0, -0.024], 0.0155, 0.0155, 0.010, { k: 0.012 })), ...pair(limb(SKIN, [0.021, -0.028, -0.096], [0.049, -0.046, -0.080], [0.050, -0.080, -0.062], 0.0070, 0.0100, 0.0070, { k: 0.007 })),
		limb(SKIN, [0, 0.022, -0.090], [0, 0.002, -0.108], [0, -0.024, -0.118], 0.0100, 0.0105, 0.0135, { k: 0.009 }), ...pair(limb(SKIN, [0.014, -0.030, -0.099], null, [0.010, -0.034, -0.110], 0.0085, 0.0088, 0.006, { k: 0.005 })),
		...pair(ball(SKIN, [0.031, 0.010, -0.104], 0.019, cut({ k: 0.010 }))), ...pair(ball(SKIN, [0.0070, -0.038, -0.111], 0.0036, cut({ k: 0.003 }))),
		// a grin from ear to ear
		limb(SKIN, [-0.043, -0.046, -0.080], [0, -0.076, -0.108], [0.043, -0.046, -0.080], 0.0040, 0.0060, 0.0040, { k: 0.006 }), limb(SKIN, [-0.038, -0.046, -0.095], [0, -0.0640, -0.116], [0.038, -0.046, -0.095], 0.0050, 0.0118, 0.0050, cut({ k: 0.004 })),
		limb(SKIN, [0, -0.055, 0.020], null, [0, -0.14, 0.022], 0.056, 0.060, 0.062, { k: 0.02 })];
	s.push(egg(MOUTH, [0, -0.058, -0.070], [0.042, 0.020, 0.022]), limb(TOOTH, [-0.034, -0.0465, -0.0850], [0, -0.0580, -0.1030], [0.034, -0.0465, -0.0850], 0.0062, 0.0080, 0.0062, { flat: [[0, 0, 1], 0.55] }));
	for (const q of [1, -1]) { const E = (x, y, z) => [q * x, y, z]; s.push(egg(SKIN, E(0.080, -0.002, 0.014), [0.007, 0.028, 0.018], [0.15, q * 0.35, q * -0.12], { k: 0.008 }), limb(SKIN, E(0.074, 0.018, 0.0), E(0.089, 0.030, 0.016), E(0.089, -0.004, 0.030), 0.0042, 0.0050, 0.0042, { k: 0.004 }), egg(SKIN, E(0.0865, -0.002, 0.009), [0.007, 0.014, 0.008], [0.15, q * 0.35, q * -0.12], cut({ k: 0.005 }))); }
	// slicked back with half a jar of grease, a point in front, a tail over his collar
	s.push(shape(HAIR, (x, y, z) => { const a = x / 0.0795, b = (y - 0.040) / 0.0850, c = (z - 0.014) / 0.0975, d = (Math.sqrt(a * a + b * b + c * c) - 1) * 0.082, line = z < 0.012 ? 0.070 - 0.030 * step(0.0, 0.026, 0.026 - Math.abs(x)) * 0.55 - 0.40 * Math.max(0, z + 0.058) - 0.10 * Math.max(0, Math.abs(x) - 0.052) : 0.012 - 1.1 * (z - 0.012); return Math.max(d, (line - y) * 0.8); }, [-0.09, -0.09, -0.09], [0.09, 0.135, 0.12], { k: 0.01 }), ...pair(limb(HAIR, [0.0735, 0.030, -0.012], null, [0.0745, -0.028, -0.014], 0.0075, 0.0065, 0.0040, { k: 0.006 })), limb(HAIR, [0, 0.0, 0.092], [0, -0.060, 0.094], [0, -0.108, 0.126], 0.034, 0.028, 0.008, { k: 0.03, flat: [[0, 0, 1], 0.6] }), ...pair(limb(HAIR, [0.036, 0.0, 0.080], [0.040, -0.055, 0.082], [0.044, -0.094, 0.108], 0.026, 0.021, 0.006, { k: 0.012 })));
	s.push(...pair(limb(HAIR, [0.012, 0.040, -0.100], [0.032, 0.052, -0.094], [0.058, 0.038, -0.066], 0.0052, 0.0060, 0.0040, { k: 0.003 })), ...pair(limb(HAIR, [0.003, -0.0415, -0.1130], [0.018, -0.0425, -0.107], [0.034, -0.0420, -0.091], 0.0040, 0.0044, 0.0030, { k: 0.002 })));   // (eyebrows; a pencil moustache)
	s.push(shape(GLASS, (x, y, z) => { const a = x / 0.0800, b = z / 0.1085, d = Math.abs((Math.hypot(a, b) - 1) * 0.088) - 0.0040, h = 0.0205 - 0.0075 * step(0.03, 0.078, Math.abs(x)) - 0.0115 * step(0.012, 0.0, Math.abs(x)) * (y < 0.012 ? 1 : 0); return Math.max(d, Math.abs(y - 0.0135 + 0.3 * (z + 0.1)) * 0.95 - h, z - 0.0); }, [-0.086, -0.03, -0.115], [0.086, 0.05, 0.006], { k: 0.002 }), ...pair(limb(GLASS, [0.0795, 0.0, -0.006], null, [0.0835, 0.008, 0.026], 0.0062, 0.0058, 0.0050)));
	return join([skin(s, 0.0040, { ink: 0.007 })], { size: 1.36, pivot: [0, -0.1540, 0.006] });
}

// ---------------------------------------------------------------- what he holds (in his fist's own place: the forearm's metres)
const MIRROR = { kind: 8, col: (p, n, i) => tint([0.78, 0.55, 0.20], 1 - 0.5 * i.ink) }, FACE = { kind: 10, col: () => [0.75, 0.84, 0.90] };
function mirror() {   // a hand mirror: its handle through his fist along Z, the glass toward him
	return join([skin([limb(MIRROR, [0, 0, 0.055], null, [0, 0, -0.115], 0.0150, 0.0110, 0.0125, { k: 0.01 }), egg(MIRROR, [0, 0, -0.235], [0.016, 0.105, 0.130], [0, 0, 0], { k: 0.012 }), shape(MIRROR, (x, y, z) => Math.max((Math.hypot(y / 0.088, (z + 0.235) / 0.112) - 1) * 0.088, x + 0.004), [-0.03, -0.1, -0.36], [0.0, 0.1, -0.11], cut({ k: 0.004 })), shape(FACE, (x, y, z) => Math.max(Math.abs(x + 0.0025) - 0.0045, Math.hypot(y / 0.088, (z + 0.235) / 0.112) * 0.088 - 0.0878), [-0.01, -0.1, -0.36], [0.0, 0.1, -0.11])], 0.0060, { ink: 0.009 })]);
}
function banana() {   // (through his fist along Z too)
	const PEEL = { kind: 0, uv: p => [p[0], p[2]], bump: p => 0.0016 * (Math.pow(ridge(Math.atan2(p[1], p[0]) * 0.796), 3) - 0.4), col: (p, n, i) => Math.abs(p[2]) > 0.128 ? [0.22, 0.15, 0.06] : tint(lerp([0.93, 0.74, 0.14], [0.45, 0.30, 0.08], 0.75 * step(0.70, 0.76, n3([p[0], p[1], p[2] * 0.4], 60))), 1 - 0.4 * i.ink) };
	return join([skin([limb(PEEL, [0.022, 0, 0.135], [-0.010, 0, 0], [0.022, 0, -0.135], 0.0095, 0.0225, 0.0100, { k: 0.01 }), limb(PEEL, [0.024, 0, 0.130], null, [0.040, 0, 0.165], 0.0085, 0.0070, 0.0085, { k: 0.008 })], 0.0055, { ink: 0.008 })]);
}
module.exports = { pieces: { jacket, tie, legs, arm, open: () => hand('open'), fist: () => hand('fist'), head, mirror, banana } };
