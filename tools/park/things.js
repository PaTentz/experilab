// What people built in the park, old and worn: each made for the place and the size of the game's own (scenes/levels/vertigo/park.tscn; what's solid stays the game's; new_park.gd puts them there).
const { add, sub, mul, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, ridge, limb, ball, egg, block, shape, pair, skin, tube, bez, leaf, join, hash } = require('./carve.js');
const { IRON } = require('./tree.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + 3.1, p[2] * f + 7.7), tint = (c, k) => c.map(x => x * k), TAU = Math.PI * 2;

// ---------------------------------------------------------------- what they're made of
const mossy = (p, n, i, much) => step(0.62, 0.80, 0.55 * n3(p, 2.6, 5) + 0.25 * n3(p, 9, 2) + 0.20 * clamp(n[1]) + 0.30 * step(0.35, 0.0, p[1]) * much + 0.22 * i.ink * much);
const stone = (much, cuts) => ({ kind: 10, bump: p => 0.010 * (n3(p, 7) - 0.5) + 0.006 * (n3(p, 22) - 0.5) - (cuts ? cuts(p) : 0),
	col: (p, n, i) => { if (cuts) i.ink = Math.max(i.ink * 0.5, cuts(p) / 0.026); const stain = step(0.50, 0.80, n3([p[0] * 2.2, p[1] * 0.35, p[2] * 2.2], 2.4, 11)) * (1 - clamp(n[1])); let c = lerp([0.40, 0.39, 0.36], [0.66, 0.63, 0.55], 0.42 + 0.26 * n3(p, 4.4, 9) + 0.35 * (i.out - 0.4)); c = lerp(c, [0.25, 0.25, 0.22], 0.34 * stain); c = lerp(c, tint([0.24, 0.33, 0.10], 0.7 + 0.6 * n3(p, 30)), 0.85 * mossy(p, n, i, much)); return tint(c, 1 - 0.62 * step(0.10, 0.75, i.ink)); } });
const BRONZE = { kind: 8, bump: p => 0.003 * (n3(p, 24) - 0.5), col: (p, n, i) => { const green = step(0.36, 0.60, 0.42 * n3([p[0], p[1] * 0.30, p[2]], 7, 4) + 0.25 * n3(p, 20) + 0.25 * i.ink + 0.20 * clamp(n[1])); const c = lerp(lerp([0.36, 0.28, 0.17], [0.74, 0.58, 0.32], step(0.45, 1.0, i.out)), [0.47, 0.78, 0.66], 0.85 * green); return tint(c, 1 - 0.55 * step(0.15, 0.8, i.ink)); } };
const PAINTED = { kind: 8, col: (p, n, i) => tint(lerp(lerp([0.070, 0.095, 0.085], [0.17, 0.21, 0.19], 0.7 * step(0.5, 1, i.out)), [0.36, 0.18, 0.09], 0.85 * step(0.69, 0.78, n3(p, 13, 3) * 0.6 + n3(p, 45) * 0.4 + 0.14 * i.ink)), 1 - 0.55 * step(0.1, 0.7, i.ink)) };   // (iron, painted once)
const LOG = { kind: 5, bump: p => 0.004 * (n3([p[0] * 0.2, p[1] * 0.2, p[2]], 40) - 0.5), uv: p => [p[1] * 0.3 + p[2], p[0] + p[1]], col: (p, n, i) => tint(lerp([0.30, 0.24, 0.17], [0.52, 0.46, 0.36], n3([p[0] * 0.3, p[1] * 0.3, p[2]], 22) * 0.8 + 0.3 * (i.out - 0.5)), 1 - 0.5 * i.ink) };
const ROPE = { kind: 1, col: (p, n, i) => tint([0.52, 0.42, 0.26], 0.75 + 0.5 * n3(p, 60)) };
const WHITE = [[0.74, 0.73, 0.67], [0.43, 0.38, 0.30]], GREEN = [[0.13, 0.29, 0.17], [0.40, 0.38, 0.28]], GREY = [[0.42, 0.37, 0.29], [0.30, 0.25, 0.19]], RUST = [[0.42, 0.135, 0.085], [0.40, 0.33, 0.24]];

// A board from a to b, its broad side to `up`, w and t half as wide and as thick: its paint comes off in long streaks along the wood. o: n (steps), bare (how much has gone), mitre (its ends cut aslant), point (narrows to a point over this much), back (its other side too)
function slat(a, b, up, w, t, id, paint, o = {}) {
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, X = norm(sub(b, a)), Y = norm(up), Z = cross(X, Y), n = o.n ?? 10, R = Math.min(0.007, t * 0.6), long = len(sub(b, a)), gone = o.bare ?? 0;
	const sec = []; for (const [sy, sz] of [[1, -1], [1, 0], [1, 1], [-1, 1], [-1, 0], [-1, -1]]) { if (sz === 0) sec.push([sy * t, 0, [sy, 0]]); else { const c = [[sy * t, sz * (w - R), [sy, 0]], [sy * (t - R), sz * w, [0, sz]]]; sec.push(...((sy > 0) === (sz > 0) ? c : c.reverse())); } }
	const at = []; for (let i = 0; i <= n; i++) at.push(i / n); if (o.point) at.splice(-1, 1, 1 - o.point / long, 1);
	for (const f of at) for (let j = 0; j <= sec.length; j++) {
		const [y, z0, nn] = sec[j % sec.length], z = z0 * (o.point && f === 1 ? 0.12 : 1), L = long * f, worn = noise(L * 7 + id * 9, z * 60 + id, 1) - 0.5, edge = Math.abs(z0) > w - R * 1.5 ? 1 : 0, e = o.mitre ? (f - 0.5) * 2 * z * o.mitre : 0;
		const p = add(add(add(a, mul(X, L + e)), mul(Y, y * (1 + 0.12 * worn) - (o.bow ?? 0.006) * Math.sin(f * Math.PI) * (id % 3 - 1))), mul(Z, z * (1 + 0.05 * worn)));
		const grain = noise(L * 5 + id * 3, z * 150 + id * 11, 2), bare = step(0.60, 0.69, noise(L * 1.7 + id * 7, z * 85 + id * 3, 5) * 0.62 + 0.20 * grain + 0.20 * edge * noise(L * 3, id, 4) + gone), low = o.low ? step(0.30, 0.0, p[1]) : 0;
		const c = tint(lerp(lerp(paint[0], paint[1], 0.85 * bare), [0.20, 0.26, 0.10], 0.55 * low * noise(L * 9, z * 30 + id, 6)), 0.82 + 0.34 * grain);
		m.P.push(p); m.N.push(norm(add(mul(Y, nn[0]), mul(Z, nn[1])))); m.C.push([...c.map(v => clamp(v)), (o.ao ?? 0.95) * (1 - 0.35 * low)]); m.UV.push([z + y, L]); m.K.push([5, bare * 0.12]);
	}
	const k = sec.length + 1, rows = at.length - 1; for (let i = 0; i < rows; i++) for (let j = 0; j < sec.length; j++) { const q = i * k + j; m.idx.push(q, q + 1, q + k, q + 1, q + k + 1, q + k); }
	for (const [i, s] of [[0, -1], [rows, 1]]) { const q = m.P.length; for (let j = 0; j < sec.length; j++) { m.P.push(m.P[i * k + j]); m.N.push(mul(X, s)); m.C.push([...paint[1], 0.75]); m.UV.push([sec[j][1], sec[j][0]]); m.K.push([5, 0]); } for (let j = 1; j < sec.length - 1; j++) s > 0 ? m.idx.push(q, q + j + 1, q + j) : m.idx.push(q, q + j, q + j + 1); }
	return m;
}
// Turned round the middle: pts are [how far out, how high], in order round its cut. wave: how far out changes on the way round.
function lathe(stuff, pts, o = {}) {
	const E = pts.map((p, i) => [p, pts[(i + 1) % pts.length]]).filter(([a, b]) => a[0] > 1e-6 || b[0] > 1e-6), R = Math.max(...pts.map(p => p[0])) * 1.06 + 0.02, [cx, , cz] = o.at ?? [0, 0, 0];
	const d = (x, y, z) => {
		x -= cx; z -= cz; let r = Math.hypot(x, z); if (o.wave) r -= o.wave(Math.atan2(x, z), y, r);
		let best = 1e9, inside = false;
		for (const [a, b] of E) { const ex = b[0] - a[0], ey = b[1] - a[1], px = r - a[0], py = y - a[1], t = clamp((px * ex + py * ey) / (ex * ex + ey * ey + 1e-12)), q = Math.hypot(px - ex * t, py - ey * t); if (q < best) best = q; }
		for (let i = 0; i < pts.length; i++) { const a = pts[i], b = pts[(i + 1) % pts.length]; if ((a[1] > y) !== (b[1] > y) && r < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) inside = !inside; }
		return (inside ? -best : best) - (o.round ?? 0.004);
	};
	return shape(stuff, d, [cx - R, Math.min(...pts.map(p => p[1])) - 0.02, cz - R], [cx + R, Math.max(...pts.map(p => p[1])) + 0.02, cz + R], { k: o.k ?? 0.006, cut: o.cut });
}
const one = p => ({ ...p, plain: true });

// ---------------------------------------------------------------- the lamp (its glass stays the game's)
function lamp() {
	const s = [lathe(PAINTED, [[0, 0], [0.165, 0], [0.165, 0.05], [0.145, 0.07], [0.135, 0.30], [0.150, 0.33], [0.150, 0.36], [0.105, 0.42], [0.085, 0.55], [0.095, 0.58], [0.070, 0.62], [0.060, 1.9], [0.075, 1.93], [0.075, 1.97], [0.055, 2.0], [0.046, 2.86], [0.070, 2.90], [0.070, 2.95], [0.045, 3.0], [0.060, 3.08], [0.150, 3.14], [0.165, 3.165], [0.165, 3.18], [0, 3.18]], { wave: (a, y) => (y < 0.31 && y > 0.07 ? -0.010 * Math.pow(ridge(a * 8 / TAU), 2) : y > 0.65 && y < 1.88 ? -0.006 * ridge(a * 6 / TAU) : 0) })];
	s.push(limb(PAINTED, [-0.26, 2.83, 0], null, [0.26, 2.83, 0], 0.013, 0.015, 0.013)); for (const x of [-0.27, 0.27]) s.push(ball(PAINTED, [x, 2.83, 0], 0.024));   // (for the ladder)
	for (const x of [-1, 1]) s.push(limb(PAINTED, [0.05 * x, 2.64, 0], [0.15 * x, 2.66, 0], [0.185 * x, 2.81, 0], 0.010, 0.009, 0.010));
	const top = [lathe(PAINTED, [[0, 3.515], [0.262, 3.515], [0.272, 3.535], [0.262, 3.550], [0.165, 3.625], [0.115, 3.690], [0.110, 3.735], [0.125, 3.745], [0.120, 3.765], [0.050, 3.800], [0.024, 3.850], [0.036, 3.880], [0.024, 3.905], [0.006, 3.965], [0, 3.965]], { wave: (a, y, r) => (y < 3.70 ? -r * 0.11 * (1 - Math.cos(((a / TAU * 6 % 1) + 1.5) % 1 * Math.PI - Math.PI / 2)) : 0) })];
	const parts = [skin(s, 0.0125, { ink: 0.014, big: 1.4 }), skin(top, 0.0110, { ink: 0.012, big: 1.2 })];
	for (let i = 0; i < 6; i++) { const a = i / 6 * TAU, o = [Math.sin(a), 0, Math.cos(a)]; parts.push(tube(PAINTED, [add(mul(o, 0.156), [0, 3.165, 0]), add(mul(o, 0.228), [0, 3.53, 0])], [0.0105, 0.0105], 5, { up: [1, 0, 0.3] })); }
	return join(parts);
}

// ---------------------------------------------------------------- the picket fence: its boards, its rails (2 m)
const picket = i => { reseed(700 + i); const h = 0.93 + 0.03 * rnd(); return one(slat([0, -0.04, 0], [0, h, 0], [0, 0, 1], 0.041 + 0.004 * rnd(), 0.011, 3 * i + 1, WHITE, { n: 7, point: 0.055, low: true, bare: [0.0, 0.05, -0.04, 0.11, 0.02, 0.18][i] })); };
const rail = () => one(slat([-1.0, 0, 0], [1.0, 0, 0], [0, 0, 1], 0.036, 0.015, 4, WHITE, { n: 26, bare: 0.04 }));

// ---------------------------------------------------------------- the statue: a man on a horse, and what it stands on
function rider() {
	const B = BRONZE, s = [], L = (a, m, b, r0, r1, r2, k = 0.05, o = {}) => s.push(limb(B, a, m, b, r0, r1, r2, { k, ...o }));
	L([0, 1.44, -0.62], [0, 1.40, 0.05], [0, 1.50, 0.70], 0.375, 0.425, 0.375, 0.10); s.push(egg(B, [0, 1.38, -0.72], [0.33, 0.44, 0.40], [0, 0, 0], { k: 0.12 }), egg(B, [0, 1.56, 0.74], [0.37, 0.38, 0.42], [0, 0, 0], { k: 0.12 }));
	for (const x of [-1, 1]) s.push(egg(B, [0.17 * x, 1.52, 0.78], [0.23, 0.36, 0.34], [0.2, 0, 0], { k: 0.08 }), egg(B, [0.18 * x, 1.44, -0.74], [0.20, 0.36, 0.28], [-0.3, 0, 0], { k: 0.08 }));
	L([0, 1.66, -0.78], [0, 2.05, -1.22], [0, 2.46, -1.38], 0.315, 0.225, 0.150, 0.14, { flat: [[1, 0, 0], 0.72] });   // neck
	L([0, 2.50, -1.38], [0, 2.38, -1.66], [0, 2.14, -1.90], 0.150, 0.110, 0.078, 0.05); s.push(egg(B, [0, 2.36, -1.47], [0.085, 0.165, 0.130], [0.6, 0, 0], { k: 0.05 }), egg(B, [0, 2.115, -1.905], [0.072, 0.062, 0.070], [0.4, 0, 0], { k: 0.03 }));
	for (const x of [-1, 1]) {
		s.push(limb(B, [0.075 * x, 2.58, -1.33], [0.095 * x, 2.66, -1.34], [0.080 * x, 2.76, -1.37], 0.036, 0.034, 0.008, { k: 0.02, flat: [[0, 0, 1], 0.55] }), ball(B, [0.104 * x, 2.47, -1.53], 0.024, { k: 0.008 }), limb(B, [0.075 * x, 2.525, -1.49], [0.108 * x, 2.505, -1.53], [0.092 * x, 2.455, -1.59], 0.016, 0.018, 0.010, { k: 0.015 }), ball(B, [0.052 * x, 2.140, -1.965], 0.019, { k: 0.010, cut: true }), limb(B, [0.095 * x, 2.40, -1.62], null, [0.070 * x, 2.20, -1.83], 0.014, 0.012, 0.008, { k: 0.03 }));
	}
	s.push(limb(B, [-0.080, 2.075, -1.955], [0, 2.068, -1.985], [0.080, 2.075, -1.955], 0.008, 0.008, 0.008, { k: 0.008, cut: true }));   // its mouth
	reseed(77); for (let i = 0; i < 34; i++) { const f = i / 33, y = mix(2.60, 1.86, f), z = mix(-1.30, -0.62, Math.pow(f, 1.15)), x = i % 2 ? 1 : -1; L([0.02 * x, y + 0.06, z + 0.02], [0.13 * x, y + 0.02, z - 0.02], [(0.17 + 0.05 * f) * x, y - 0.22 - 0.05 * rnd(), z - 0.10 - 0.05 * rnd()], 0.040, 0.042, 0.016, 0.030); }   // mane
	for (const x of [-0.05, 0.02, 0.06]) L([x, 2.66, -1.36], [x * 1.4, 2.62, -1.50], [x * 1.6, 2.46, -1.60], 0.032, 0.026, 0.008, 0.016);
	// legs: one raised, three on the ground
	const hoof = (x, y, z) => s.push(lathe(B, [[0, y], [0.100, y], [0.094, y + 0.02], [0.070, y + 0.105], [0.074, y + 0.120], [0.050, y + 0.145], [0, y + 0.145]], { at: [x, 0, z], k: 0.012 }));
	const down = (x, z, back) => { if (back) { L([x, 1.36, z], [x * 1.06, 1.08, z - 0.05], [x * 1.08, 0.82, z + 0.02], 0.205, 0.150, 0.092, 0.08); L([x * 1.08, 0.86, z + 0.01], [x * 1.08, 0.70, z + 0.17], [x * 1.08, 0.60, z + 0.21], 0.092, 0.072, 0.066, 0.04); L([x * 1.08, 0.62, z + 0.21], [x * 1.08, 0.36, z + 0.17], [x * 1.08, 0.15, z + 0.13], 0.066, 0.050, 0.056, 0.03); hoof(x * 1.08, 0, z + 0.09); } else { L([x, 1.30, z], [x * 1.02, 0.98, z - 0.02], [x * 1.02, 0.66, z + 0.02], 0.165, 0.105, 0.078, 0.08); L([x * 1.02, 0.68, z + 0.02], [x * 1.02, 0.40, z + 0.03], [x * 1.02, 0.15, z], 0.080, 0.050, 0.056, 0.03); hoof(x * 1.02, 0, z - 0.04); } };
	down(-0.235, 0.80, true); down(0.235, 0.62, true); down(0.225, -0.80, false);
	L([-0.225, 1.30, -0.80], [-0.23, 1.20, -1.05], [-0.23, 1.10, -1.30], 0.165, 0.112, 0.082, 0.08); L([-0.23, 1.11, -1.30], [-0.23, 0.92, -1.24], [-0.23, 0.72, -1.10], 0.082, 0.052, 0.054, 0.03); s.push(limb(B, [-0.23, 0.72, -1.09], null, [-0.23, 0.61, -1.01], 0.064, 0.080, 0.094, { k: 0.02 }));
	for (let i = 0; i < 9; i++) { const x = (i - 4) * 0.022, z = 0.02 * Math.cos(i * 2.1); L([x * 0.5, 1.80, 1.08 + z], [x * 1.2, 1.74, 1.42 + z], [x * 2.2, 0.72 + 0.10 * rnd(), 1.36 + z], 0.045, 0.062, 0.012, 0.018); }   // tail
	// saddle cloth, girth, reins
	s.push(shape(B, (x, y, z) => Math.max(Math.abs(Math.hypot(x / 1.0, (y - 1.42) / 1.02) - 0.445) - 0.018, 1.34 - y, Math.abs(z - 0.02) - 0.36 - 0.02 * Math.sin(y * 20)), [-0.5, 1.30, -0.42], [0.5, 1.92, 0.46], { k: 0.006 }), limb(B, [0, 1.87, 0.36], [0, 1.80, 0.05], [0, 1.80, -0.30], 0.14, 0.13, 0.085, { k: 0.05 }));
	// the man
	L([0, 2.00, 0.06], [0, 2.26, 0.08], [0, 2.52, 0.03], 0.195, 0.180, 0.205, 0.06, { flat: [[0, 0, 1], 0.80] }); L([-0.20, 2.60, 0.03], [0, 2.63, 0.03], [0.20, 2.60, 0.02], 0.100, 0.115, 0.100, 0.07); L([0, 2.64, 0.02], null, [0, 2.76, 0.0], 0.072, 0.070, 0.068, 0.03);
	for (const x of [-1, 1]) {
		L([0.12 * x, 2.00, 0.03], [0.36 * x, 1.93, -0.16], [0.445 * x, 1.70, -0.30], 0.135, 0.115, 0.085, 0.05); L([0.445 * x, 1.70, -0.30], [0.47 * x, 1.46, -0.20], [0.465 * x, 1.20, -0.13], 0.086, 0.082, 0.056, 0.03); L([0.465 * x, 1.19, -0.10], [0.47 * x, 1.15, -0.22], [0.48 * x, 1.135, -0.34], 0.056, 0.050, 0.036, 0.03);
		s.push(limb(B, [0.462 * x, 1.52, -0.23], [0.462 * x, 1.50, -0.22], [0.462 * x, 1.48, -0.215], 0.094, 0.096, 0.094, { k: 0.006 }));   // his boots' tops
		s.push(limb(B, [0.10 * x, 2.10, 0.16], [0.24 * x, 1.96, 0.34], [0.30 * x, 1.62, 0.44], 0.10, 0.10, 0.055, { k: 0.05, flat: [[0.3 * x, 0.2, 1], 0.4] }));   // the tails of his coat
		s.push(limb(B, [0.03 * x, 2.60, -0.125], [0.10 * x, 2.52, -0.165], [0.045 * x, 2.36, -0.165], 0.022, 0.030, 0.012, { k: 0.012, flat: [[0, 0, 1], 0.6] }));
	}
	for (const y of [2.40, 2.30, 2.20, 2.10]) s.push(ball(B, [0.03, y, -0.150 + (2.4 - y) * 0.02], 0.015, { k: 0.004 }));
	L([0.24, 2.60, 0.0], [0.33, 2.60, -0.22], [0.35, 2.68, -0.44], 0.088, 0.072, 0.056, 0.04); L([0.35, 2.68, -0.44], [0.345, 2.76, -0.62], [0.34, 2.84, -0.78], 0.062, 0.052, 0.046, 0.02); s.push(egg(B, [0.335, 2.875, -0.855], [0.034, 0.046, 0.062], [0.4, 0, 0], { k: 0.015 }), limb(B, [0.345, 2.90, -0.89], [0.345, 2.925, -0.96], [0.345, 2.955, -1.03], 0.018, 0.016, 0.011, { k: 0.008 }));   // he points ahead
	for (const j of [0, 1, 2]) s.push(limb(B, [0.350 - j * 0.004, 2.880 - j * 0.022, -0.905], [0.345, 2.872 - j * 0.022, -0.935], [0.322, 2.858 - j * 0.02, -0.900], 0.015, 0.015, 0.012, { k: 0.005 }));
	L([-0.24, 2.60, 0.0], [-0.34, 2.40, 0.02], [-0.32, 2.24, -0.14], 0.088, 0.076, 0.060, 0.04); L([-0.32, 2.24, -0.14], [-0.22, 2.18, -0.30], [-0.10, 2.20, -0.40], 0.062, 0.052, 0.042, 0.02); s.push(egg(B, [-0.065, 2.205, -0.43], [0.046, 0.044, 0.048], [0, 0, 0], { k: 0.015 }));
	s.push(egg(B, [0, 2.885, -0.005], [0.108, 0.140, 0.122], [0, 0, 0], { k: 0.03 }), limb(B, [0, 2.885, -0.118], [0, 2.858, -0.148], [0, 2.838, -0.138], 0.014, 0.018, 0.020, { k: 0.012 }), limb(B, [-0.085, 2.915, -0.090], [0, 2.930, -0.125], [0.085, 2.915, -0.090], 0.016, 0.014, 0.016, { k: 0.012 }));
	for (const x of [-1, 1]) s.push(ball(B, [0.040 * x, 2.895, -0.112], 0.020, { k: 0.010, cut: true }), ball(B, [0.040 * x, 2.893, -0.104], 0.017, { k: 0.004, late: true }), egg(B, [0.108 * x, 2.875, 0.0], [0.014, 0.032, 0.022], [0, 0, 0], { k: 0.008 }), limb(B, [0.008 * x, 2.822, -0.135], [0.055 * x, 2.812, -0.128], [0.085 * x, 2.842, -0.105], 0.014, 0.017, 0.006, { k: 0.008 }));
	for (let i = 0; i < 11; i++) { const a = (i - 5) * 0.27, o = [Math.sin(a), 0, -Math.cos(a)]; s.push(limb(B, add([0, 2.835, 0], mul(o, 0.095)), add([0, 2.76, 0], mul(o, 0.145)), add([0, 2.665 + 0.012 * Math.abs(i - 5), -0.02], mul(o, 0.120)), 0.028, 0.026, 0.008, { k: 0.012 })); }   // his beard
	s.push(lathe(B, [[0, 2.955], [0.235, 2.965], [0.240, 2.980], [0.140, 2.990], [0.128, 3.02], [0.132, 3.22], [0.142, 3.235], [0.142, 3.250], [0, 3.250]], { k: 0.01, wave: (a, y, r) => r * 0.05 * Math.cos(a * 2) }), limb(B, [0, 3.012, 0], null, [0, 3.022, 0], 0.137, 0.137, 0.137, { k: 0.003 }));
	const parts = [skin(s, 0.0235, { ink: 0.026, big: 2.0 })], T = (p, r) => parts.push(tube(B, p, p.map(() => r), 5));
	for (const x of [-1, 1]) { T(bez([0.085 * x, 2.16, -1.86], [0.30 * x, 2.02, -1.10], [-0.065 + 0.03 * x, 2.20, -0.44], 12), 0.010); T([[0.088 * x, 2.165, -1.86], [0.125 * x, 2.37, -1.56], [0.120 * x, 2.55, -1.36]], 0.011); }
	return join(parts);
}
function plinth() {   // 3.6 x 1.6 x 5.2: courses of old stone
	const joint = (v, at, w) => step(w, w * 0.35, Math.abs(v - at)), rows = [[0.30, 0.66], [0.66, 1.02], [1.02, 1.36]];
	const cuts = p => { let k = 0; const side = Math.abs(p[0]) > 1.80 - 0.16 && Math.abs(p[0]) - 1.8 > Math.abs(p[2]) - 2.6, u = side ? p[2] : p[0]; for (const [i, [a, b]] of rows.entries()) { k = Math.max(k, joint(p[1], a, 0.030)); if (p[1] > a && p[1] < b) { const L = 0.92, x = u / L + i * 0.5 + 0.13; k = Math.max(k, step(0.034, 0.012, Math.abs(x - Math.round(x)) * L)); } } if (p[1] < 0.24 || p[1] > 1.44) { const x = u / 1.3 + 0.4; k = Math.max(k, step(0.030, 0.012, Math.abs(x - Math.round(x)) * 1.3)); } return 0.026 * k; };
	const S = stone(1, cuts), out = y => y < 0.22 ? 0 : y < 0.32 ? mix(0, 0.13, step(0.22, 0.32, y)) : y < 1.34 ? 0.13 : mix(0.13, 0.0, step(1.34, 1.46, y));
	const d = (x, y, z) => { const o = out(y), a = Math.abs(x) - 1.80 + o + 0.02, b = Math.abs(z) - 2.60 + o + 0.02, e = Math.max(y - 1.60 + 0.02, -y - 0.1); return (Math.hypot(Math.max(a, 0), Math.max(b, 0), Math.max(e, 0)) + Math.min(Math.max(a, b, e), 0)) * 0.9 - 0.02; };
	return join([skin([shape(S, d, [-1.84, -0.1, -2.64], [1.84, 1.63, 2.64])], 0.036, { ink: 0.045, big: 2.6 })]);
}

// ---------------------------------------------------------------- the fountain: an eighth of its rim, and the column with its bowl
function rim() {
	const S = stone(1), A = TAU / 16, prof = [[2.86, -0.05], [3.34, -0.05], [3.34, 0.09], [3.24, 0.15], [3.17, 0.24], [3.17, 0.40], [3.25, 0.46], [3.31, 0.50], [3.31, 0.585], [3.28, 0.605], [2.93, 0.605], [2.89, 0.585], [2.86, 0.40]], L = lathe(S, prof, { round: 0.006 });
	const d = (x, y, z) => Math.max(L.d(x, y, z), Math.abs(Math.atan2(x, z)) * Math.hypot(x, z) - A * 3.1 + 0.010);
	return join([skin([shape(S, d, [-1.32, -0.06, 2.60], [1.32, 0.63, 3.40])], 0.034, { ink: 0.04, big: 2.2 })]);
}
function column() {
	const S = stone(1), s = [lathe(S, [[0, 0.40], [0.66, 0.40], [0.66, 0.60], [0.58, 0.66], [0.50, 0.70], [0.52, 0.75], [0.44, 0.80], [0.36, 0.90], [0.325, 1.70], [0.36, 1.74], [0.36, 1.79], [0.42, 1.84], [0.60, 1.93], [1.00, 2.03], [1.19, 2.17], [1.23, 2.24], [1.20, 2.265], [1.12, 2.25], [1.02, 2.17], [0.55, 2.10], [0.22, 2.12], [0.20, 2.32], [0.125, 2.42], [0.110, 2.56], [0.165, 2.62], [0.165, 2.66], [0, 2.66]], { wave: (a, y, r) => y > 0.92 && y < 1.69 ? -0.022 * Math.pow(ridge(a * 12 / TAU), 2) : y > 1.86 && y < 2.30 && r > 0.45 ? 0.045 * (ridge(a * 14 / TAU) - 0.5) * step(0.45, 1.1, r) : 0 })];
	s.push(egg(S, [0, 2.82, 0], [0.150, 0.215, 0.150], [0, 0, 0], { k: 0.02 })); for (let i = 0; i < 40; i++) { const f = i / 40, y = 2.66 + 0.34 * f, r = 0.150 * Math.sqrt(Math.max(1 - Math.pow((y - 2.82) / 0.215, 2), 0)), a = i * 2.39996; s.push(ball(S, [Math.sin(a) * r, y, Math.cos(a) * r], 0.034 * (1 - 0.35 * f), { k: 0.006 })); }   // (a pine cone)
	return join([skin(s, 0.026, { ink: 0.030, big: 2.0 })]);
}

// ---------------------------------------------------------------- the gazebo, an eighth at a time (its corners half way between the posts, as the game's; a post stands at +Z)
const HALF = Math.tan(TAU / 16);
// Boards laid edge to edge, flat: the seams between them are painted (real gaps, thinner than a pixel, turn into rows of dots). y: how high, up: 1 or -1, from z0 to z1 in boards w wide.
function boards(y, up, z1, w, paint, o = {}) {
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, many = Math.ceil(z1 / w), SEAM = o.seam ?? 0.006;
	const quads = (rows, cols) => { const q = m.P.length - rows * cols; for (let i = 0; i < rows - 1; i++) for (let j = 0; j < cols - 1; j++) { const a = q + i * cols + j; up > 0 ? m.idx.push(a, a + 1, a + cols, a + 1, a + cols + 1, a + cols) : m.idx.push(a, a + cols, a + 1, a + 1, a + cols, a + cols + 1); } };
	const put = (x, h, z, c, fold) => { m.P.push([x, h, z]); m.N.push([0, up, 0]); m.C.push([...c.map(v => clamp(v)), o.ao ?? 0.95]); m.UV.push([z, x]); m.K.push([5.2, fold]); };   // (5.2: boards. Where its fold is 1 is a seam: old.gdshader paints it, and lets it fade before it's thinner than a pixel)
	for (let b = 0; b < many; b++) {
		const far = z1 - b * w, near = Math.max(0, far - w), long = far * HALF, n = 3 + Math.round(far * 3.2), id = b + 2, xs = [-1, -1 + 0.007 / long, ...Array.from({ length: n }, (_, i) => -1 + 2 * (i + 0.5) / n), 1 - 0.007 / long, 1], zs = [0, SEAM * 0.6, SEAM * 1.5, (far - near) / 2, far - near - SEAM * 1.5, far - near - SEAM * 0.6, far - near];
		for (const f of xs) zs.forEach((d, j) => {
			const z = near + d, x = f * z * HALF, seam = Math.abs(f) === 1 || Math.abs(j - 3) > 1 ? 1 : 0, grain = noise(x * 5 + id * 3, z * 150, 2), bare = step(0.60, 0.69, noise(x * 1.7 + id * 7, z * 85, 5) * 0.62 + 0.20 * grain + (Math.abs(j - 3) > 1 ? 0.2 * noise(x * 3, id, 4) : 0) + (o.bare ?? 0) + 0.05 * hash(id));
			put(x, y, z, tint(lerp(paint[0], paint[1], 0.85 * bare), (0.82 + 0.34 * grain)), seam ? 1 : 0);
		});
		quads(xs.length, zs.length);
	}
	for (const f of [-1, 1]) for (const z of [0, z1]) put(f * z * HALF, y - up * 0.002, z, tint(paint[1], 0.5), 0);   // (under them, so nothing shines through)
	{ const q = m.P.length - 4; up > 0 ? m.idx.push(q, q + 1, q + 3) : m.idx.push(q, q + 3, q + 1); }
	return m;
}
function gazebo() {   // floor, post, ceiling and roof of one side
	reseed(301); const parts = [], FLAT = Math.cos(TAU / 16);
	parts.push(boards(0.249, 1, 4.72 * FLAT + 0.014, 0.165, WHITE, { bare: 0.12 }));
	const zf = 4.72 * FLAT; for (const y of [0.186, 0.066]) parts.push(slat([-zf * HALF, y, zf], [zf * HALF, y, zf], [0, 0, 1], 0.055, 0.014, 31 + y * 50 | 0, WHITE, { n: 12, bare: 0.10, low: true }));
	const W = { kind: 5, uv: p => [p[0] + p[2], p[1]], col: (p, n, i) => { const bare = step(0.60, 0.68, noise(p[1] * 2.2, (p[0] + p[2]) * 60, 3) * 0.6 + 0.25 * n3(p, 30) + 0.15 * i.out); return tint(lerp(WHITE[0], WHITE[1], 0.85 * bare), (0.85 + 0.25 * n3(p, 24)) * (1 - 0.55 * step(0.2, 0.8, i.ink))); } };
	const post = [lathe(W, [[0, 0.25], [0.12, 0.25], [0.12, 1.16], [0.10, 1.19], [0.085, 1.22], [0.112, 1.27], [0.112, 1.31], [0.078, 1.36], [0.098, 1.62], [0.066, 2.50], [0.092, 2.55], [0.092, 2.59], [0.070, 2.62], [0.12, 2.68], [0.12, 3.24], [0, 3.24]], { at: [0, 0, 4.2], wave: (a, y, r) => (y < 1.18 || y > 2.67 ? r * (1 / Math.max(Math.abs(Math.cos(a)), Math.abs(Math.sin(a))) - 1) * 0.80 : 0) })];
	for (const x of [-1, 1]) post.push(limb(W, [0.09 * x, 2.62, 4.2], [0.42 * x, 2.72, 4.2 - 0.05], [0.70 * x, 3.20, 4.2 - 0.12], 0.030, 0.026, 0.034, { k: 0.02 }), limb(W, [0.10 * x, 3.02, 4.2], [0.26 * x, 3.02, 4.18], [0.38 * x, 2.84, 4.17], 0.020, 0.018, 0.024, { k: 0.02 }));
	parts.push(skin(post, 0.019, { ink: 0.022, big: 1.6 }));
	parts.push(boards(3.205, -1, 5.62 * FLAT, 0.225, WHITE, { bare: 0.02, ao: 0.55, seam: 0.008 }));
	const ze = 5.64 * FLAT; parts.push(slat([-ze * HALF, 3.305, ze], [ze * HALF, 3.305, ze], [0, 0, 1], 0.095, 0.014, 8, WHITE, { n: 16, bare: 0.02 }));
	for (let i = 0; i < 19; i++) { const x = (i + 0.5) / 19 * 2 - 1; parts.push(slat([x * ze * HALF, 3.22, ze + 0.004], [x * ze * HALF, 3.085, ze + 0.004], [0, 0, 1], 0.098, 0.009, i * 3, WHITE, { n: 2, point: 0.07, bare: 0.03, bow: 0 })); }   // (a row of teeth under the eave)
	// the roof: shingles, row over row
	const foot = [0, 3.27, 5.72 * FLAT], tip = [0, 5.46, 0], up = norm(sub(tip, foot)), long = len(sub(tip, foot)), out = norm(cross(up, [-1, 0, 0])), rows = 24;
	for (let r = 0; r < rows; r++) {
		const f = r / rows, w = 5.72 * FLAT * HALF * (1 - f), many = Math.max(Math.round(w * 2 / 0.185), 1), step1 = w * 2 / many;
		for (let i = -1; i < many; i++) {
			const off = r % 2 ? 0.5 : 0, x0 = Math.max(-w + (i + off) * step1, -w), x1 = Math.min(-w + (i + 1 + off) * step1, w); if (x1 - x0 < 0.02) continue;
			const c = add(foot, mul(up, long * f)), l = long / rows * 1.55, lift = 0.012 + 0.010 * rnd(), drop = 0.02 * (rnd() - 0.5), k = 0.70 + 0.55 * rnd(), old = rnd(), col = tint(lerp(old < 0.12 ? [0.34, 0.30, 0.24] : [0.40, 0.135, 0.095], [0.20, 0.27, 0.10], 0.55 * step(0.60, 0.80, noise((x0 + 9) * 0.9, f * 7, 4) + 0.15 * rnd())), k), g = 0.004 + 0.004 * rnd();
			const at = (x, s, h) => { const u = Math.min(1, (long * f + s) / long), lim = 5.72 * FLAT * HALF * (1 - u); return add(add(add(foot, mul(up, long * u)), [clamp(x, -lim, lim), 0, 0]), mul(out, h)); };
			const v = [at(x0 + g, drop, lift + 0.024), at(x1 - g, drop + 0.01 * (rnd() - 0.5), lift + 0.024), at(x0 + g, l, 0.004), at(x1 - g, l, 0.004), at(x0 + g, drop, -0.004), at(x1 - g, drop, -0.004)], m = { P: [], N: [], C: [], UV: [], K: [], idx: [] };
			const face = (q, n, dark) => { const b = m.P.length; for (const j of q) { m.P.push(v[j]); m.N.push(n); m.C.push([...tint(col, dark * (j > 1 && j < 4 ? 0.72 : 1)).map(z => clamp(z)), j > 1 && j < 4 ? 0.55 : 0.95]); m.UV.push([v[j][0] + r * 0.37, j > 1 && j < 4 ? l : 0]); m.K.push([5, 0]); } m.idx.push(b, b + 1, b + 2, b + 1, b + 3, b + 2); };
			face([0, 1, 2, 3], out, 1); face([4, 5, 0, 1], mul(up, -1), 0.55); face([4, 0, 2, 2], [-1, 0, 0], 0.6); face([1, 5, 3, 3], [1, 0, 0], 0.6); parts.push(m);
		}
	}
	const HIP = { kind: 5, col: (p, n, i) => tint([0.36, 0.13, 0.09], 0.7 + 0.6 * n3(p, 9)) }, c0 = [5.74 * Math.sin(TAU / 16), 3.285, 5.74 * FLAT], c1 = [0, 5.49, 0]; for (let i = 0; i < 17; i++) { const a = lerp(c0, c1, i / 17), b = lerp(c0, c1, (i + 1.25) / 17); parts.push(tube(HIP, [add(a, [0, 0.030, 0]), add(b, [0, 0.008, 0])], [0.066, 0.052], 7, { flat: 0.6 })); }   // (over the corner)
	return join(parts);
}
function railing() {   // between two posts (its middle at +Z, 4.05 out)
	const parts = [slat([-1.52, 1.205, 4.05], [1.52, 1.205, 4.05], [0, 1, 0], 0.062, 0.022, 3, WHITE, { n: 16, bare: 0.08 }), slat([-1.52, 1.150, 4.05], [1.52, 1.150, 4.05], [0, 0, 1], 0.034, 0.018, 9, WHITE, { n: 10, bare: 0.0 }), slat([-1.52, 0.42, 4.05], [1.52, 0.42, 4.05], [0, 0, 1], 0.036, 0.024, 6, WHITE, { n: 14, bare: 0.05 })];
	const W = { kind: 5, col: (p, n, i) => tint(lerp(WHITE[0], WHITE[1], 0.8 * step(0.58, 0.68, n3([p[0], p[1] * 0.2, p[2]], 40))), 0.85 + 0.25 * n3(p, 20)) };
	for (let i = 0; i < 13; i++) { const x = (i - 6) * 0.232, pts = [[0.45, 0.020], [0.52, 0.020], [0.55, 0.030], [0.60, 0.018], [0.72, 0.031], [0.80, 0.028], [0.97, 0.014], [1.02, 0.026], [1.05, 0.017], [1.13, 0.021]]; parts.push(tube(W, pts.map(q => [x, q[0], 4.05]), pts.map(q => q[1]), 7, { up: [1, 0, 0] })); }
	return one(join(parts));
}
const finial = () => join([skin([lathe({ kind: 8, col: (p, n, i) => tint(lerp([0.62, 0.42, 0.11], [0.30, 0.34, 0.22], 0.7 * step(0.5, 0.7, n3([p[0], p[1] * 0.3, p[2]], 8))), 1 - 0.5 * i.ink) }, [[0, 5.36], [0.24, 5.36], [0.22, 5.42], [0.10, 5.50], [0.07, 5.56], [0.17, 5.66], [0.20, 5.76], [0.17, 5.87], [0.07, 5.95], [0.045, 6.02], [0.07, 6.06], [0.03, 6.12], [0.006, 6.42], [0, 6.42]])], 0.020, { ink: 0.02 })]);

// ---------------------------------------------------------------- the swings: the frame, and one swing hung from its pivot
function frame() {
	const s = [limb(LOG, [-4.22, 2.70, 0], [0, 2.665, 0.01], [4.22, 2.70, 0], 0.080, 0.088, 0.076)];
	for (const x of [-4, 4]) for (const z of [-1, 1]) s.push(limb(LOG, [x, -0.10, 1.00 * z], [x + 0.02, 1.42, 0.52 * z], [x, 2.86, -0.06 * z], 0.088, 0.078, 0.068));
	for (const x of [-4, 4]) s.push(limb(LOG, [x, 0.92, -0.76], null, [x, 0.90, 0.76], 0.048, 0.050, 0.046));
	const parts = [skin(s, 0.027, { ink: 0.03, big: 1.6 })]; reseed(5);
	for (const x of [-4, 4]) for (const t of [-1, 1]) { const p = []; for (let i = 0; i <= 60; i++) { const a = i / 60 * TAU * 4, r = 0.125; p.push([x + Math.cos(a) * r * 0.95 + t * 0.02 * Math.sin(a * 0.5), 2.70 + Math.sin(a) * r + t * 0.055 * Math.cos(a), t * 0.075 * Math.cos(a) + (i / 60 - 0.5) * 0.06]); } parts.push(tube(ROPE, p, p.map(() => 0.012), 5)); }   // (lashed)
	for (const x of [-2.5, 0, 2.5]) for (const c of [-0.25, 0.25]) { const p = []; for (let i = 0; i <= 14; i++) { const a = i / 14 * TAU; p.push([x + c, 2.675 + Math.cos(a) * 0.098, Math.sin(a) * 0.098]); } parts.push(tube(IRON, p, p.map(() => 0.011), 5, { up: [1, 0, 0] })); }
	return join(parts);
}
function swing() {
	const parts = [slat([-0.31, -2.15, 0], [0.31, -2.15, 0], [0, 1, 0], 0.120, 0.019, 4, RUST, { n: 10, bare: 0.12, bow: 0.02 })];
	for (const x of [-0.25, 0.25]) {
		const many = 34, gap = 1.985 / many; for (let i = 0; i < many; i++) { const y = -0.115 - gap * (i + 0.5), side = i % 2, p = []; for (let j = 0; j <= 9; j++) { const a = j / 9 * TAU, u = Math.cos(a) * gap * 0.66, v = Math.sin(a) * 0.0135; p.push(side ? [x + v, y + u, 0] : [x, y + u, v]); } parts.push(tube(IRON, p, p.map(() => 0.0052), 4, { up: side ? [0, 0, 1] : [1, 0, 0] })); }
		for (const z of [-1, 1]) parts.push(tube(IRON, [[x, -2.085, 0], [x, -2.12, 0.07 * z], [x, -2.165, 0.128 * z], [x, -2.178, 0.02 * z]], [0.006, 0.006, 0.006, 0.006], 4, { up: [1, 0, 0] }));
	}
	return one(join(parts));
}

// ---------------------------------------------------------------- the pond: a stone of its edge (0.6 long, along X), its lilies
const cope = i => { reseed(400 + i); const S = stone(0.6), r = () => (rnd() - 0.5); const s = [block(S, [0, -0.11, 0], [0.292, 0.232 + 0.006 * r(), 0.306], [0.02 * r(), 0.05 * r(), 0.02 * r()], 0.035, { k: 0.01 })]; if (i % 2) s.push(ball(S, [0.30 * (i > 1 ? 1 : -1), 0.13, -0.27], 0.085, { cut: true, k: 0.03 })); return join([skin(s, 0.026, { ink: 0.03, big: 2 })]); };
const SUN = Math.PI * 2;
function lily(i) {
	reseed(50 + i); const m = { P: [], N: [], C: [], UV: [], K: [], idx: [], F: [] }, parts = [];
	const pad = (cx, cz, r, turn, y) => { const b = m.P.length, n = 30, rings = [0.02, 0.35, 0.7, 0.94, 1.0], cut = 0.26 + 0.1 * rnd(), id = rnd(); for (let k = 0; k < rings.length; k++) for (let j = 0; j <= n; j++) { const f = j / n, a = turn + cut * (1 - 0.6 * rings[k]) + f * (SUN - 2 * cut * (1 - 0.6 * rings[k])), q = r * rings[k] * (1 + (k > 2 ? 0.025 * Math.sin(f * 40 + id * 9) : 0)), p = [cx + Math.sin(a) * q, y + (k === 4 ? 0.022 : k === 3 ? 0.004 : 0) + 0.004 * Math.sin(a * 3 + id * 5) * rings[k], cz + Math.cos(a) * q], vein = Math.pow(1 - ridge(f * 9), 6) * (k > 0 ? 1 : 0); const c = tint(lerp(lerp([0.13, 0.33, 0.10], [0.33, 0.50, 0.14], 0.5 * vein + 0.35 * noise(p[0] * 6, p[2] * 6, id * 9)), k === 4 ? [0.42, 0.22, 0.12] : [0.13, 0.33, 0.10], k === 4 ? 0.6 : 0), 0.85 + 0.3 * id); m.P.push(p); m.N.push(norm([0, 1, 0])); m.C.push([...c, 0.95]); m.UV.push([p[0], p[2]]); m.K.push([7, 0]); m.F.push([cx + Math.sin(a) * q * 0.94, p[1], cz + Math.cos(a) * q * 0.94, 0.05 + 0.05 * id]); } for (let k = 0; k < rings.length - 1; k++) for (let j = 0; j < n; j++) { const q = b + k * (n + 1) + j; m.idx.push(q, q + n + 1, q + 1, q + 1, q + n + 1, q + n + 2); } };
	pad(0, 0, 0.42, rnd() * 6, 0.004); pad(0.50, 0.16, 0.24, rnd() * 6, 0.008); pad(0.22, -0.50, 0.29, rnd() * 6, 0.006); if (i) pad(-0.46, -0.30, 0.20, rnd() * 6, 0.010);
	const n0 = m.P.length; if (i) { const PETAL = { kind: 7, col: (p, n, f) => lerp([0.86, 0.50, 0.62], [0.93, 0.90, 0.86], step(0.0, 0.7, f.along)) }, HEART = { kind: 7, col: () => [0.86, 0.62, 0.12] }, at = [0.24, 0.03, 0.30]; for (const [many, tilt, l] of [[9, 0.25, 0.135], [8, 0.75, 0.120], [6, 1.25, 0.095]]) for (let j = 0; j < many; j++) { const a = (j + tilt) / many * SUN, o = [Math.sin(a), 0, Math.cos(a)], way = norm(add(mul(o, 1), [0, tilt * 1.2, 0])); parts.push(leaf(PETAL, add(at, mul(o, 0.018)), way, norm(add([0, 1, 0], mul(o, -tilt))), l, 0.026, { droop: -0.35, fold: 0.3 })); } for (let j = 0; j < 14; j++) { const a = j * 2.4, o = [Math.sin(a), 0, Math.cos(a)]; parts.push(tube(HEART, [at, add(add(at, mul(o, 0.022)), [0, 0.040, 0])], [0.004, 0.003], 4)); } }
	const all = join([m, ...parts]); return { ...all, F: [...m.F, ...all.P.slice(n0).map(() => [0, 0, 0, 0])], plain: true };
}

// ---------------------------------------------------------------- the picnic
function blanket() {   // 2.6 x 2, red and white, rumpled
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, h = (x, z) => { const e = Math.max(Math.abs(x) / 1.3, Math.abs(z)), f = noise(x * 2.1 + 4, z * 2.1, 1), g = noise(x * 5 + 8, z * 5, 6); return 0.028 + 0.050 * Math.pow(ridge(f * 3 + 0.2), 7) + 0.022 * Math.pow(ridge(g * 2.5), 5) + 0.02 * step(0.86, 1.0, e) * (noise(x * 4, z * 4, 9)); };
	const wx = (x, z) => x + 0.035 * (noise(z * 3, x * 0.4, 3) - 0.5) * step(0.7, 1.3, Math.abs(x)) * 2, NX = 10, NZ = 8, Q = 5;
	for (let i = 0; i < NX; i++) for (let j = 0; j < NZ; j++) { const b = m.P.length, red = (i + j) % 2; for (let u = 0; u <= Q; u++) for (let v = 0; v <= Q; v++) { const x = (i + u / Q) / NX * 2.6 - 1.3, z = (j + v / Q) / NZ * 2 - 1, y = h(x, z), n = norm([h(x - 0.01, z) - h(x + 0.01, z), 0.02, h(x, z - 0.01) - h(x, z + 0.01)]), dirt = step(0.55, 0.85, noise(x * 2.3 + 1, z * 2.3, 14)), k = 0.86 + 0.2 * noise(x * 20, z * 20, 2); m.P.push([wx(x, z), y, z + 0.03 * (noise(x * 3, z, 5) - 0.5) * step(0.6, 1, Math.abs(z)) * 2]); m.N.push(n); m.C.push([...tint(lerp(red ? [0.36, 0.085, 0.095] : [0.76, 0.71, 0.60], [0.33, 0.27, 0.17], 0.35 * dirt), k), clamp(0.72 + (y - 0.028) * 7)]); m.UV.push([x, z]); m.K.push([1, clamp(0.9 - n[1] * 0.9 + 0.25 * step(0.035, 0.029, y) * step(0.7, 1, noise(x * 5 + 8, z * 5, 6)))]); } for (let u = 0; u < Q; u++) for (let v = 0; v < Q; v++) { const q = b + u * (Q + 1) + v; m.idx.push(q, q + Q + 1, q + 1, q + 1, q + Q + 1, q + Q + 2); } }
	return one(m);
}
function basket() {
	const weave = p => { const a = (p[0] + p[2]) * 34, b = p[1] * 40; return 0.0045 * (Math.sin(b * Math.PI) * (Math.floor(a) % 2 ? 1 : -1) * Math.pow(Math.abs(Math.sin(a * Math.PI)), 0.5)); };
	const W = { kind: 5, bump: weave, col: (p, n, i) => tint(lerp([0.36, 0.23, 0.10], [0.62, 0.44, 0.22], 0.5 * i.out + 0.4 * n3(p, 40)), 1 - 0.6 * i.ink) }, RIM = { kind: 5, col: (p, n, i) => tint([0.44, 0.29, 0.13], 0.75 + 0.5 * n3(p, 50)) }, CLOTH = { kind: 1, bump: p => 0.006 * Math.sin(p[0] * 60 + 20 * p[2]), col: (p, n, i) => tint((Math.floor(p[0] * 32) + Math.floor(p[2] * 32)) % 2 ? [0.78, 0.74, 0.64] : [0.30, 0.40, 0.55], 1 - 0.4 * i.ink) };
	const s = [shape(W, (x, y, z) => { const k = 1 + 0.16 * (y / 0.24 - 0.5), a = Math.abs(x) / k - 0.205 + 0.05, b = Math.abs(z) / k - 0.140 + 0.05, r = Math.hypot(Math.max(a, 0), Math.max(b, 0)) + Math.min(Math.max(a, b), 0) - 0.05; return Math.max(y < 0.03 ? r - 0.009 : Math.abs(r) - 0.009, y - 0.235, 0.012 - y); }, [-0.25, 0.0, -0.19], [0.25, 0.25, 0.19]), egg(CLOTH, [-0.03, 0.205, 0], [0.175, 0.055, 0.115], [0, 0, 0.05], { k: 0.01 }), limb(CLOTH, [0.10, 0.225, -0.09], [0.13, 0.25, -0.16], [0.14, 0.15, -0.180], 0.06, 0.055, 0.03, { k: 0.02, flat: [[0, 0.3, 1], 0.35] })], parts = [skin(s, 0.0088, { ink: 0.008, big: 0.8 })];
	const ring = (y, k, r) => { const p = []; for (let i = 0; i <= 40; i++) { const a = i / 40 * TAU, c = Math.cos(a), q = Math.sin(a), e = Math.pow(Math.pow(Math.abs(c), 5) + Math.pow(Math.abs(q), 5), -0.2); p.push([c * e * 0.205 * k, y, q * e * 0.140 * k]); } parts.push(tube(RIM, p, p.map(() => r), 6)); }; ring(0.238, 1.08, 0.013); ring(0.018, 0.93, 0.011); parts.push(tube(RIM, bez([0, 0.23, -0.150], [0, 0.66, 0], [0, 0.23, 0.150], 18), Array(19).fill(0.0125), 6, { up: [1, 0, 0] }));
	return join(parts);
}

// ---------------------------------------------------------------- the birds (forward is -Z)
const feather = col => ({ kind: 3, uv: p => [p[0] + p[1] * 1.2, p[2]], bump: p => 0.0016 * (noise(p[0] * 90, p[1] * 90, p[2] * 40) - 0.5), col: (p, n, i) => tint(col(p, n, i), (0.86 + 0.28 * noise(p[0] * 120, p[1] * 120, p[2] * 26)) * (1 - 0.40 * i.ink)) });
function duck(wild) {
	const F = feather((p, n) => { if (!wild) return [0.86, 0.84, 0.76]; const [x, y, z] = p; if (y > 0.185 && z < -0.10) return y < 0.198 ? [0.82, 0.80, 0.74] : lerp([0.05, 0.25, 0.14], [0.07, 0.17, 0.27], step(0.20, 0.7, noise(x * 30, y * 30, z * 30))); if (z < -0.085) return [0.30, 0.16, 0.09]; if (z > 0.185) return y > 0.12 ? [0.07, 0.07, 0.07] : [0.72, 0.70, 0.64]; return lerp([0.50, 0.46, 0.40], [0.34, 0.26, 0.18], step(0.06, 0.14, y)); });
	const WING = feather(p => { if (!wild) return [0.80, 0.78, 0.70]; const z = p[2]; return z > 0.085 && z < 0.125 ? [0.10, 0.20, 0.52] : Math.abs(z - 0.105) < 0.027 ? [0.80, 0.78, 0.72] : lerp([0.42, 0.34, 0.25], [0.24, 0.19, 0.15], ridge(z * 24)); });
	const BILL = { kind: 4, col: (p, n, i) => tint(wild ? [0.62, 0.58, 0.16] : [0.86, 0.50, 0.10], 1 - 0.5 * i.ink) }, EYE = { kind: 4, col: () => [0.03, 0.03, 0.03] };
	const s = [limb(F, [0, 0.115, 0.17], [0, 0.070, 0.02], [0, 0.085, -0.13], 0.070, 0.118, 0.092, { k: 0.03 }), limb(F, [0, 0.120, 0.18], [0, 0.135, 0.235], [0, 0.165, 0.280], 0.052, 0.034, 0.008, { k: 0.02, flat: [[0, 1, 0], 0.5] }), limb(F, [0, 0.110, -0.135], [0, 0.185, -0.200], [0, 0.255, -0.180], 0.072, 0.040, 0.034, { k: 0.03 }), egg(F, [0, 0.272, -0.196], [0.042, 0.043, 0.055], [0.1, 0, 0], { k: 0.015 }), egg(BILL, [0, 0.258, -0.268], [0.024, 0.010, 0.042], [-0.15, 0, 0]), egg(BILL, [0, 0.268, -0.245], [0.016, 0.014, 0.022], [-0.3, 0, 0], { k: 0.01 })];
	for (const x of [-1, 1]) s.push(limb(WING, [0.082 * x, 0.125, -0.095], [0.108 * x, 0.130, 0.05], [0.045 * x, 0.150, 0.225], 0.044, 0.056, 0.008, { k: 0.004, flat: [[1, 0.35 * x, 0], 0.35] }), ball(EYE, [0.036 * x, 0.284, -0.218], 0.0075, { k: 0.001 }));
	if (wild) s.push(limb(F, [0, 0.150, 0.235], [0, 0.205, 0.255], [0, 0.195, 0.220], 0.010, 0.008, 0.004, { k: 0.006 }));
	return join([skin(s, 0.0072, { ink: 0.008, big: 0.7 })]);
}
function pigeon() {
	const F = feather((p, n) => { const [x, y, z] = p; if (y > 0.140 && z < -0.052) return y < 0.158 ? lerp([0.16, 0.34, 0.24], [0.36, 0.20, 0.40], noise(x * 70, y * 70, z * 70)) : [0.33, 0.37, 0.43]; if (z > 0.135) return [0.16, 0.18, 0.22]; return [0.47, 0.50, 0.56]; }), WING = feather(p => (Math.abs(p[2] - 0.045 - p[1] * 0.12) < 0.006 || Math.abs(p[2] - 0.082 - p[1] * 0.12) < 0.006 ? [0.10, 0.11, 0.14] : p[2] > 0.105 ? [0.17, 0.18, 0.22] : [0.56, 0.59, 0.64]));
	const BILL = { kind: 4, col: () => [0.20, 0.18, 0.18] }, EYE = { kind: 4, col: () => [0.62, 0.28, 0.06] }, LEG = { kind: 0, col: () => [0.58, 0.27, 0.26] };
	const s = [limb(F, [0, 0.098, 0.075], [0, 0.090, 0.0], [0, 0.118, -0.052], 0.036, 0.056, 0.045, { k: 0.02 }), limb(F, [0, 0.095, 0.085], [0, 0.090, 0.125], [0, 0.082, 0.175], 0.026, 0.024, 0.020, { k: 0.012, flat: [[0, 1, 0], 0.35] }), limb(F, [0, 0.125, -0.055], [0, 0.155, -0.078], [0, 0.182, -0.080], 0.040, 0.026, 0.020, { k: 0.015 }), egg(F, [0, 0.188, -0.087], [0.0205, 0.021, 0.026], [0, 0, 0], { k: 0.008 }), limb(BILL, [0, 0.185, -0.110], null, [0, 0.180, -0.127], 0.006, 0.005, 0.002), ball({ kind: 0, col: () => [0.75, 0.72, 0.68] }, [0, 0.190, -0.112], 0.0055)];
	for (const x of [-1, 1]) s.push(limb(WING, [0.040 * x, 0.120, -0.045], [0.054 * x, 0.105, 0.03], [0.020 * x, 0.098, 0.145], 0.024, 0.031, 0.006, { k: 0.003, flat: [[1, 0.3 * x, 0], 0.40] }), ball(EYE, [0.0175 * x, 0.192, -0.095], 0.0042, { k: 0.001 }));
	const parts = [skin(s, 0.0042, { ink: 0.005, big: 0.45 })]; for (const x of [-1, 1]) { parts.push(tube(LEG, [[0.020 * x, 0.055, 0.008], [0.021 * x, 0.006, -0.002]], [0.0042, 0.0034], 5)); for (const a of [-0.5, 0, 0.5, 3.1]) parts.push(tube(LEG, [[0.021 * x, 0.006, -0.002], [0.021 * x + Math.sin(a) * 0.026, 0.003, -0.002 - Math.cos(a) * 0.026]], [0.0032, 0.0016], 4)); }
	return join(parts);
}

// ---------------------------------------------------------------- the sign at the gate (its letters stay the game's, 5 cm before its middle)
function sign() {
	reseed(61); const parts = [skin([limb(LOG, [0.01, -0.1, 0.06], [-0.02, 1.0, 0.065], [0.0, 2.24, 0.06], 0.080, 0.070, 0.060)], 0.018, { ink: 0.02 })];
	[1.47, 1.655, 1.84, 2.025].forEach((y, i) => parts.push(slat([-0.75 - 0.03 * rnd(), y + 0.008 * (rnd() - 0.5), -0.015], [0.75 + 0.03 * rnd(), y + 0.010 * (rnd() - 0.5), -0.015], [0, 0, -1], 0.089, 0.016, i * 2 + 1, [[0.075, 0.175, 0.095], [0.23, 0.22, 0.15]], { n: 30, bare: -0.06, bow: 0.002 })));
	for (const x of [-0.62, 0.62]) parts.push(slat([x, 1.36, 0.018], [x, 2.14, 0.018], [0, 0, -1], 0.035, 0.014, 5, GREY, { n: 6, bare: 0.1 })); for (const x of [-0.62, 0.62]) for (const y of [1.47, 1.655, 1.84, 2.025]) parts.push(tube(IRON, [[x, y, -0.030], [x, y, -0.036]], [0.009, 0.006], 6, { up: [1, 0, 0] }));
	return join(parts);
}
module.exports = { pieces: { lamp, rail, statue: rider, plinth, rim, column, gazebo, railing, finial, frame, swing, blanket, basket, duck_white: () => duck(false), duck_wild: () => duck(true), pigeon, sign } };
for (let i = 0; i < 6; i++) module.exports.pieces['picket' + i] = () => picket(i);
for (let i = 0; i < 4; i++) module.exports.pieces['cope' + i] = () => cope(i);
for (let i = 0; i < 2; i++) module.exports.pieces['lily' + i] = () => lily(i);
