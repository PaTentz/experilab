// The park's old, crooked trees and one bench. This one is made for Tree10 of scenes/levels/vertigo/park.tscn; tree2.js to tree5.js say in global.TREE how theirs differ (new_park.gd stretches each a little to fit where it stands).
// What's solid there (its trunk, its crown as a ball you stand on) stays the game's.
const OWN = global.TREE || {};
const { add, sub, mul, dot, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, ridge, field, limb, ball, egg, shape, skin, tube, bez, join } = require('./carve.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + o * 1.7, p[2] * f - o), tint = (c, k) => c.map(x => x * k);
const TALL = OWN.tall ?? 3.0086, THICK = OWN.thick ?? 0.2655, CROWN = OWN.crown ?? 2.514, SEED = OWN.seed ?? 911, CELL = 0.026, MID = [0, TALL + CROWN * 0.5, 0], BALL = CROWN * 0.85;
const WIND = OWN.lean ?? [0.17, 4.2, 0.10, 0.13, 3.1];
const lean = y => { const t = clamp(y / TALL, 0, 1.3); return [WIND[0] * Math.sin(t * WIND[1]) - 0.02 + WIND[2] * t, WIND[3] * Math.sin(t * WIND[4] + 0.5) - WIND[3] * 0.47]; };   // (how the old trunk winds: its middle at each height)
const along = p => { const a = Math.atan2(p[0], p[2]); return a; };
const BARK = { kind: 6, uv: p => [along(p) * 0.27, p[1]],
	bump: p => { const x = p[0] - lean(p[1])[0], z = p[2] - lean(p[1])[1], a = Math.atan2(x, z), r = Math.hypot(x, z), k = step(0.95, 0.42, r), w = 1.1 * noise(p[1] * 1.5, a * 1.3, 3) + 0.35 * noise(p[1] * 4.5, a * 3, 8), one = ridge(a * 1.592 + w), two = ridge(a * 2.865 - w * 1.3 + 0.4); return k * (0.040 * (Math.pow(one, 0.55) - 0.7) + 0.022 * (Math.pow(two, 0.6) - 0.65)) + 0.016 * (n3(p, 5) - 0.5) * k; },
	col: (p, n, i) => { const x0 = p[0] - lean(p[1])[0], z0 = p[2] - lean(p[1])[1], a0 = Math.atan2(x0, z0), r0 = Math.hypot(x0, z0), w0 = 1.1 * noise(p[1] * 1.5, a0 * 1.3, 3) + 0.35 * noise(p[1] * 4.5, a0 * 3, 8), dark = i.ink; i.ink = p[1] < TALL * 0.92 && r0 < 0.62 ? step(0.34, 0.06, ridge(a0 * 1.592 + w0)) * step(0.62, 0.42, r0) : 0.55 * dark;   // (its furrows: long lines, for the pen)
		let c = lerp([0.31, 0.225, 0.155], [0.50, 0.42, 0.33], step(0.35, 0.95, i.out) * 0.8); c = tint(c, 0.78 + 0.44 * n3([p[0], p[1] * 0.35, p[2]], 7)); const moss = step(0.56, 0.74, n3(p, 3.4, 5) * 0.55 + n3(p, 11, 2) * 0.25 + 0.26 * clamp(n[1]) + 0.16 * step(1.1, 0.0, p[1]) + 0.08 * (n[2] > 0 ? 1 : 0)); c = lerp(c, tint([0.23, 0.31, 0.09], 0.7 + 0.6 * n3(p, 24)), moss * 0.8); return tint(c, 1 - 0.68 * step(0.05, 0.55, dark)); } };
const GREENS = [[0.17, 0.38, 0.10], [0.26, 0.50, 0.12], [0.38, 0.61, 0.14], [0.53, 0.66, 0.20]];

// where the leaves sit: clumps in a shell round the crown's middle, with air between them
const clumps = (() => {
	reseed(SEED + 6); const out = [];
	if (OWN.seed) {   // (layers, each turned on from the last; heavier to one side, holes in it)
		const N = OWN.many ?? 18, R0 = CROWN;
		for (let i = 0; i < N; i++) {
			const y = mix(0.88, OWN.low ?? -0.5, Math.pow(i / (N - 1), 0.85)) + (rnd() - 0.5) * 0.12, a = i * 2.39996 + rnd() * 0.7, heavy = 0.5 + 0.5 * Math.cos(a - (OWN.heavy ?? 1)), q = Math.sqrt(Math.max(1 - y * y, 0.08)) * (0.86 + 0.28 * heavy) * (0.86 + 0.22 * rnd()), r = 0.24 + 0.09 * heavy + 0.05 * rnd();
			if (rnd() < (OWN.holes ?? 0.10) * (1.4 - heavy)) continue;
			const R = R0 * r, far = BALL * 1.10 - R * 0.62; out.push({ c: add(MID, [Math.sin(a) * q * far, y * (BALL * 1.02 - R * 0.5) + 0.02, Math.cos(a) * q * far]), r: R, tone: rnd() });
		}
		for (const [a, y] of [[1.2, 0.05], [3.9, 0.30]]) out.push({ c: add(MID, [Math.sin(a) * 0.42 * BALL, y * BALL, Math.cos(a) * 0.42 * BALL]), r: R0 * 0.32, tone: rnd() });
		return out;
	}
	// [round, up (-1 to 1), how far out, how big]: layers of an old crown, heavier to one side, holes in it
	for (const [a, y, q, r] of [[0.3, 0.86, 0.45, 0.36], [2.1, 0.74, 0.62, 0.31], [4.0, 0.80, 0.60, 0.33], [5.4, 0.55, 0.86, 0.30], [1.1, 0.42, 0.92, 0.34], [2.7, 0.28, 0.98, 0.28], [3.6, 0.36, 0.90, 0.36], [4.7, 0.12, 1.02, 0.30], [0.1, 0.10, 1.04, 0.27], [5.8, -0.08, 0.98, 0.33], [1.8, -0.12, 1.08, 0.31], [3.1, -0.22, 1.02, 0.27], [4.2, -0.38, 0.92, 0.25], [0.8, -0.40, 0.94, 0.23], [2.3, 0.02, 0.45, 0.30], [5.1, 0.30, 0.40, 0.34], [2.5, -0.52, 0.98, 0.17]]) { const R = CROWN * r, far = BALL * 1.10 - R * 0.62; out.push({ c: add(MID, [Math.sin(a) * q * far, y * (BALL * 1.02 - R * 0.5) + 0.02, Math.cos(a) * q * far]), r: R, tone: rnd() }); }
	return out;
})();
const at = (y, o = [0, 0]) => [lean(y)[0] + o[0], y, lean(y)[1] + o[1]], top = at(TALL * 0.80);

function trunk() {
	reseed(SEED);
	const B = BARK, s = [limb(B, at(0.05), at(0.62), at(1.2), THICK * 1.10, THICK * 0.96, THICK * 0.88, { k: 0.12 }), limb(B, at(1.1), at(1.75), at(TALL * 0.82), THICK * 0.89, THICK * 0.86, THICK * 0.92, { k: 0.12 })];
	for (let i = 0; i < 7; i++) { const a = i / 7 * Math.PI * 2 + rnd() * 0.5, o = [Math.sin(a), 0, Math.cos(a)], l = 0.62 + rnd() * 0.42; s.push(limb(B, add(mul(o, 0.13), [0, 0.42 + rnd() * 0.16, 0]), add(mul(o, 0.36), [0, 0.105, 0]), add(add(mul(o, l), mul([o[2], 0, -o[0]], (rnd() - 0.5) * 0.36)), [0, -0.075, 0]), 0.120, 0.098, 0.040, { k: 0.10 })); }
	if (OWN.fork) { const [y0, a, q] = OWN.fork, o = [Math.sin(a), 0, Math.cos(a)]; s.push(limb(B, at(y0), add(add(at((y0 + TALL) * 0.5), mul(o, q)), [0, 0.05, 0]), add(at(TALL * 0.98), mul(o, q * 1.35)), THICK * 0.80, THICK * 0.66, THICK * 0.52, { k: 0.12 })); }   // (a second trunk)
	// boughs: from the top of the trunk (and two lower down) out to the clumps
	const main = [[0.4, 1.15, -0.10], [1.75, 1.35, -0.55], [3.2, 1.25, -0.25], [4.4, 1.05, 0.15], [5.7, 1.30, -0.45], [2.3, 0.35, 0.75]].map(([a, q, y], i) => { const o = [Math.sin(a), 0, Math.cos(a)], m = add(add(top, mul(o, q * 0.52)), [(rnd() - 0.5) * 0.5, 0.30 + 0.45 * rnd(), (rnd() - 0.5) * 0.5]), b = add(add(MID, mul(o, q)), [0, y, 0]); s.push(limb(B, add(top, [0, -0.16, 0]), m, b, 0.175, 0.112, 0.060, { k: 0.09 })); return b; });
	for (const u of clumps) { let best = main[0]; for (const m of main) if (len(sub(m, u.c)) < len(sub(best, u.c))) best = m; const mid = add(lerp(best, u.c, 0.5), [(rnd() - 0.5) * 0.45, -0.16 + 0.2 * rnd(), (rnd() - 0.5) * 0.45]); s.push(limb(B, best, mid, u.c, 0.062, 0.045, 0.028, { k: 0.05 })); }
	for (const [y, a, l] of OWN.stumps ?? [[1.72, 2.5, 0.42], [2.15, 5.2, 0.30]]) { const o = [Math.sin(a), 0, Math.cos(a)]; s.push(limb(B, add(mul(o, 0.10), at(y)), add(mul(o, 0.30), at(y + 0.10)), add(mul(o, l + 0.06), at(y + 0.24)), 0.085, 0.060, 0.048, { k: 0.08 })); }   // (stumps of boughs that broke off)
	const HOLE = OWN.hollow === undefined ? 1.36 : OWN.hollow; if (HOLE) s.push(egg(B, add(at(HOLE), [-0.02, 0, -THICK * 0.94]), [0.082, 0.135, 0.110], [0, 0.2, 0.15], { k: 0.05, cut: true }));   // (a hollow, toward the path)
	return join([skin(s, CELL, { ink: 0.050, big: 3.0 })]);
}
const DARK = { kind: 7, col: (p, n, i) => tint([0.085, 0.175, 0.045], 0.7 + 0.6 * n3(p, 5)) };
function leaves(some = 1, inside = null) {   // (some: only those with a number up to this. The shader makes the others small before it changes to them)
	reseed(SEED + 1);
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [], F: [] }, all = clumps.map(u => ({ ...u, n: Math.round(620 * u.r * u.r / 0.60) }));
	for (const u of all) for (let i = 0; i < u.n; i++) {
		const y = Math.max(-0.78, 1 - 1.88 * rnd()), a = rnd() * 6.283, q = Math.sqrt(1 - y * y), d = [Math.sin(a) * q, y, Math.cos(a) * q], deep = Math.pow(rnd(), 1.6), k = (1.12 - 0.46 * deep) * (0.66 + 0.62 * noise(d[0] * 2.1 + u.tone * 40, d[1] * 2.1, d[2] * 2.1));
		const p = add(u.c, mul([d[0], d[1] * (d[1] > 0 ? 0.72 : 0.50), d[2]], u.r * k)), out = norm(sub(p, MID)), way = norm(add(add(mul(d, 0.75), [(rnd() - 0.5) * 1.5, -0.35 - rnd() * 0.5, (rnd() - 0.5) * 1.5]), mul(out, 0.4)));
		const l = 0.165 + rnd() * 0.085, w = l * (0.30 + rnd() * 0.10), x = norm(cross(way, add(d, [0, 0.35, 0]))), nn = norm(add(add(mul(d, 0.8), mul(out, 0.55)), [0, 0.25, 0])), light = clamp(0.30 + 0.75 * (1 - deep) * (0.55 + 0.45 * step(-0.7, 0.5, d[1])) * (0.62 + 0.38 * step(0.55, 1.05, len(sub(p, MID)) / BALL)));
		const t = clamp(0.15 + 0.62 * u.tone + (rnd() - 0.5) * 0.55 + 0.22 * d[1]) * 2.999, g = lerp(GREENS[Math.floor(t)], GREENS[Math.floor(t) + 1], t % 1), id = 0.001 + 0.999 * rnd(), c = rnd() < 0.018 ? [0.66, 0.46, 0.12] : tint(g, 0.86 + rnd() * 0.28), b = m.P.length;
		if (id > some) continue;
		for (let j = 0; j < 7; j++) m.F.push([...p, id]);
		for (const [f, side] of [[0, 0.14], [0.36, 1], [0.70, 0.72]]) for (const s of [-1, 1]) { m.P.push(add(add(p, mul(way, l * f)), mul(x, s * side * w))); m.UV.push([s * side * w, f * l]); }
		m.P.push(add(p, mul(way, l))); m.UV.push([0, l]);
		for (let j = 0; j < 7; j++) { m.N.push(nn); m.C.push([...c.map(v => clamp(v * (0.86 + 0.05 * j))), light]); m.K.push([7, clamp(0.55 * deep)]); }
		m.idx.push(b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4, b + 3, b + 5, b + 4, b + 4, b + 5, b + 6);
	}
	const core = inside ?? skin(clumps.map(u => egg(DARK, add(u.c, [0, -0.02, 0]), [u.r * 0.58, u.r * 0.36, u.r * 0.58], [0, 0, 0], { k: 0.05 })), 0.13, { ink: 0.1, big: 4 });
	return { ...join([m, core]), F: [...m.F, ...core.P.map(() => [0, 0, 0, 0])], plain: true };
}
// From far off: the same clumps as one leafy mass, with an eighth of the leaves on it, each big.
function far() {
	const L = { kind: 7, bump: p => 0.42 * (n3(p, 1.7, 4) - 0.5) + 0.16 * (n3(p, 4.6) - 0.5), col: (p, n, i) => { let best = clumps[0]; for (const u of clumps) if (len(sub(u.c, p)) - u.r < len(sub(best.c, p)) - best.r) best = u; const t = clamp(0.12 + 0.62 * best.tone + 0.25 * n[1] + 0.35 * (i.out - 0.5) + 0.2 * (n3(p, 6) - 0.5)) * 2.999; return tint(lerp(GREENS[Math.floor(t)], GREENS[Math.floor(t) + 1], t % 1), 0.62 * (1 - 0.45 * i.ink)); } };
	return leaves(0.12, skin(clumps.map(u => egg(L, u.c, [u.r * 0.80, u.r * 0.52, u.r * 0.80], [0, 0, 0], { k: 0.06 })), 0.17, { ink: 0.12, big: 4 }));
}

// ---------------------------------------------------------------- the bench (scenes/level_kit/props/bench.tscn: a seat 1.8 wide, its top at 0.44; forward is -Z)
const IRON = { kind: 8, bump: p => 0.0012 * (n3(p, 60) - 0.5), col: (p, n, i) => tint(lerp(lerp([0.085, 0.105, 0.095], [0.20, 0.22, 0.20], 0.7 * step(0.5, 1, i.out)), [0.42, 0.20, 0.09], step(0.60, 0.72, n3(p, 11, 3) * 0.7 + n3(p, 40) * 0.3 + 0.12 * step(0.12, 0.0, p[1]))), 1 - 0.55 * step(0.1, 0.7, i.ink)) };
function plank(a, b, up, w, t, id) {   // from a to b, its broad side to `up`: old green paint coming off grey wood
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, X = norm(sub(b, a)), Y = norm(up), Z = cross(X, Y), n = 44, R = 0.008;
	const sec = []; for (const [sy, sz] of [[1, -1], [1, 0], [1, 1], [-1, 1], [-1, 0], [-1, -1]]) { if (sz === 0) sec.push([sy * t, 0, [sy, 0]]); else { const c = [[sy * t, sz * (w - R), [sy, 0]], [sy * (t - R), sz * w, [0, sz]]]; sec.push(...((sy > 0) === (sz > 0) ? c : c.reverse())); } }
	for (let i = 0; i <= n; i++) for (let j = 0; j <= sec.length; j++) {
		const [y, z, nn] = sec[j % sec.length], f = i / n, L = len(sub(b, a)) * f, worn = noise(L * 7 + id * 9, z * 60 + id, 1) - 0.5, edge = Math.abs(z) > w - R * 1.5 ? 1 : 0, sag = -0.010 * Math.sin(f * Math.PI) * (id % 3 === 1 ? 1 : 0.3), p = add(add(add(a, mul(X, L)), mul(Y, y * (1 + 0.10 * worn) + sag - (edge && noise(L * 11, id * 5, 3) > 0.74 ? 0.004 : 0))), mul(Z, z * (1 + 0.05 * worn)));
		const grain = noise(L * 5 + id * 3, z * 150 + id * 11, 2), bare = step(0.62, 0.70, noise(L * 1.7 + id * 7, z * 85 + id * 3, 5) * 0.62 + 0.20 * grain + 0.20 * edge * noise(L * 3, id, 4)), c = tint(lerp([0.13, 0.29, 0.17], [0.40, 0.38, 0.28], 0.8 * bare), 0.78 + 0.4 * grain);   // (it comes off in long streaks along the wood: patches look like an army's)
		m.P.push(p); m.N.push(norm(add(mul(Y, nn[0]), mul(Z, nn[1])))); m.C.push([...c.map(v => clamp(v)), y > 0 ? 0.97 : 0.45]); m.UV.push([z + y, L]); m.K.push([5, bare * 0.12]);
	}
	const k = sec.length + 1; for (let i = 0; i < n; i++) for (let j = 0; j < sec.length; j++) { const q = i * k + j; m.idx.push(q, q + 1, q + k, q + 1, q + k + 1, q + k); }
	for (const [i, s] of [[0, -1], [n, 1]]) { const o = m.P.length; for (let j = 0; j < sec.length; j++) { m.P.push(m.P[i * k + j]); m.N.push(mul(X, s)); m.C.push([0.40, 0.33, 0.24, 0.8]); m.UV.push([sec[j][1], sec[j][0]]); m.K.push([5, 0]); } for (let j = 1; j < sec.length - 1; j++) s > 0 ? m.idx.push(o, o + j + 1, o + j) : m.idx.push(o, o + j, o + j + 1); }
	return m;
}
function bench() {
	reseed(913);
	const parts = [], s = [], I = IRON;
	const back = y => 0.262 + (y - 0.5) * 0.10;
	[-0.165, -0.045, 0.075, 0.195].forEach((z, i) => parts.push(plank([-0.90, 0.428 - (i === 0 ? 0.006 : 0), z], [0.90, 0.428 - (i === 0 ? 0.006 : 0), z], [0, 1, i === 0 ? -0.12 : 0], 0.052, 0.0145, i)));
	[0.585, 0.735, 0.885].forEach((y, i) => parts.push(plank([-0.90, y, back(y) - 0.012], [0.90, y, back(y) - 0.012], [0, 0.10, -1], 0.056, 0.0140, 5 + i)));
	for (const x of [-0.80, 0.0, 0.80]) {
		const L = (a, m, b, r0, r1, r2, o) => s.push(limb(I, [x, ...a], [x, ...m], [x, ...b], r0, r1, r2, { k: 0.012, ...o }));
		L([0.395, -0.205], [0.24, -0.265], [0.010, -0.175], 0.022, 0.017, 0.020); L([0.012, -0.175], [0.010, -0.205], [0.030, -0.232], 0.020, 0.018, 0.013);   // front leg, its foot
		L([0.400, 0.235], [0.22, 0.225], [0.010, 0.335], 0.022, 0.018, 0.020); L([0.012, 0.330], [0.010, 0.365], [0.028, 0.388], 0.020, 0.018, 0.013);
		L([0.395, -0.210], [0.398, 0.02], [0.402, 0.250], 0.0165, 0.0165, 0.0190); L([0.400, 0.240], [0.70, 0.283], [0.985, 0.325], 0.019, 0.0165, 0.013); L([0.985, 0.325], [1.018, 0.342], [1.004, 0.372], 0.013, 0.012, 0.014);
		L([0.13, -0.215], [0.225, 0.02], [0.13, 0.265], 0.012, 0.013, 0.012);   // the arch between its legs
		const curl = (cy, cz, r, a0, turns, dir) => { const pts = [], rad = []; for (let i = 0; i <= 26; i++) { const f = i / 26, a = a0 + dir * turns * 6.283 * f, q = r * (1 - 0.72 * f); pts.push([x, cy + Math.sin(a) * q, cz + Math.cos(a) * q]); rad.push(0.0105 - 0.003 * f); } parts.push(tube(I, pts, rad, 6)); };
		curl(0.305, -0.085, 0.062, 1.2, 1.4, 1); curl(0.305, 0.115, 0.062, 1.9, 1.4, -1);
		if (x !== 0) { L([0.640, 0.262], [0.700, 0.02], [0.655, -0.215], 0.0150, 0.0165, 0.0190, {}); L([0.655, -0.215], [0.55, -0.300], [0.405, -0.205], 0.0180, 0.0140, 0.0165); curl(0.555, -0.105, 0.070, 0.9, 1.3, 1); }   // armrests
		for (const z of [-0.165, -0.045, 0.075, 0.195]) s.push(ball(I, [x, 0.444, z], 0.0085)); for (const y of [0.585, 0.735, 0.885]) s.push(ball(I, [x, y, back(y) - 0.026], 0.0085));
	}
	parts.push(skin(s, 0.0115, { ink: 0.014, big: 1.4 }));
	return join(parts);
}
module.exports = { pieces: { trunk, leaves, few: () => leaves(0.36), far, bench }, plank, IRON };
if (OWN.seed) delete module.exports.pieces.bench;
