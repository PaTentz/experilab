// The assault rifle: nearly cold till you hold the trigger. A slab of blue-black armour, open at the sides, and pale
// ribs round the opening (the hand cannon has the spine): the block slams back with every bullet inside them, embers behind it; a barrel through a stack of cooling plates that go red hot while you
// fire; a ring of twelve lamps on its back that fills with the heat; the grenade's tube underneath.
// Metres, muzzle toward -Z. The bolt, the piston, the magazine and the handle are parts of their own, at their own origin.
const { V, tube, join } = require('./sculpt.js');
const { paint } = require('./solid.js');
const { face, empty, prism, hoop, rect, ngon } = require('./hard.js');
const TAU = Math.PI * 2, Y = 0.062, T = -0.052;   // (the barrel's height, the grenade tube's)
const side = p => [p[2], p[1], -p[0]];   // (an outline drawn from the side, its x forward, pushed across)
const both = f => [-1, 1].flatMap(f);
const full = () => 1;
// The barrel's heat on what stands near it (blue, worn_metal's `inner`): most on what's close to it.
const lit = p => { const l = Math.hypot(p[0], p[1] - Y); return Math.min(1, Math.pow(0.026 / Math.max(l, 0.026), 1.45)); };
const panel = (s, x0, x1, poly, b = 0.003, o = {}) => prism(poly, s > 0 ? x0 : -x1, s > 0 ? x1 : -x0, b, { to: side, ...o });

// The armour: a lower shell, a cowl over it, a nose and a back; between them both sides are open.
function shell() {
	const low = [[-0.034, -0.082], [0.034, -0.082], [0.058, -0.052], [0.058, 0.004], [0.050, 0.012], [-0.050, 0.012], [-0.058, 0.004], [-0.058, -0.052]];
	const top = [[-0.056, 0.104], [0.056, 0.104], [0.060, 0.112], [0.060, 0.126], [0.034, 0.152], [-0.034, 0.152], [-0.060, 0.126], [-0.060, 0.112]];
	const ring = [[-0.034, -0.084], [0.034, -0.084], [0.062, -0.054], [0.062, 0.126], [0.036, 0.154], [-0.036, 0.154], [-0.062, 0.126], [-0.062, -0.054]];
	return join([
		prism(low, -0.155, 0.075, 0.005), prism(top, -0.155, -0.048, 0.005), prism(top, -0.042, 0.075, 0.005),
		prism(ring, -0.216, -0.162, 0.007), prism(ring, 0.082, 0.122, 0.007), prism(ring.map(q => [q[0] * 0.86, 0.040 + (q[1] - 0.040) * 0.84]), 0.120, 0.150, 0.006),
		...both(s => [panel(s, 0.058, 0.067, [[0.208, 0.000], [0.172, -0.044], [0.172, 0.060], [0.186, 0.104], [0.208, 0.104]].reverse()),   // (cheeks over the nose and the back)
			panel(s, 0.058, 0.067, [[-0.088, -0.040], [-0.116, -0.022], [-0.116, 0.104], [-0.106, 0.118], [-0.088, 0.118]].reverse())])]);
}
// What's bare steel: the floor of the opening, its posts, the carrying rail, what holds the tube and the hand.
function frame() {
	return join([
		prism(rect(-0.046, 0.010, 0.046, 0.020), -0.164, 0.084, 0.001), prism(rect(-0.046, 0.098, 0.046, 0.106), -0.164, 0.084, 0.001),
		prism(rect(-0.014, 0.150, 0.014, 0.160), -0.205, 0.120, 0.002), ...Array.from({ length: 11 }, (_, i) => prism(rect(-0.019, 0.158, 0.019, 0.1685), -0.200 + i * 0.0295, -0.184 + i * 0.0295, 0.002)),
		prism([[-0.085, -0.074], [0.020, -0.078], [0.034, -0.060], [0.034, -0.040], [-0.085, -0.040]], -0.026, 0.026, 0.004, { to: side }),   // (over the hand)
		...[[[0.018, -0.078], [0.028, -0.136]], [[0.030, -0.134], [-0.058, -0.146]], [[-0.054, -0.146], [-0.072, -0.100]]].map(([a, b]) => { const d = V.norm([b[0] - a[0], b[1] - a[1], 0]), w = 0.0048, n = [-d[1] * w, d[0] * w]; return prism([[a[0] - n[0], a[1] - n[1]], [b[0] - n[0], b[1] - n[1]], [b[0] + n[0], b[1] + n[1]], [a[0] + n[0], a[1] + n[1]]], -0.011, 0.011, 0.0015, { to: side }); }),
		prism(rect(-0.029, -0.108, 0.029, -0.076), -0.158, -0.062, 0.004),   // (the magazine's mouth)
		hoop(0, Y, 0.027, 0.047, 0.146, 0.166, 16, 0.003), hoop(0, Y, 0.016, 0.027, 0.146, 0.190, 12, 0.003)]);   // (its back: where the piston comes out)
}
// The ribs: four pale ones a side, from its back over the opening to a point under it, swept forward as they go down.
// Each is four plates, one tucked under the next.
const RIBS = 4, ribZ = i => -0.122 + i * 0.058;
const RIB = [[0.020, 0.160, 0.010], [0.044, 0.157, 0.008], [0.069, 0.136, 0.004], [0.080, 0.106, -0.001], [0.083, 0.070, -0.008], [0.080, 0.036, -0.017], [0.072, 0.008, -0.028], [0.061, -0.020, -0.042]];
function ribs() {
	const all = [], last = RIB.length - 1;
	const on = t => { const i = Math.min(Math.floor(t), last - 1), k = t - i; return [0, 1, 2].map(m => RIB[i][m] + (RIB[i + 1][m] - RIB[i][m]) * k); };
	const inside = (p, n) => Math.max(0, -(n[0] * p[0] + n[1] * (p[1] - Y)) / (Math.hypot(p[0], p[1] - Y) || 1)) * 0.9;
	for (const s of [-1, 1]) for (let r = 0; r < RIBS; r++) {
		const big = 1 - 0.05 * Math.abs(r - 1.5);
		[[0, 1.9], [1.7, 3.7], [3.45, 5.4], [5.1, last]].forEach(([a, b], k) => {
			const N = 4, rings = [];
			for (let q = 0; q <= N; q++) {
				const t = a + (b - a) * q / N, p = on(t), e = on(Math.min(t + 0.2, last)), f = on(Math.max(t - 0.2, 0)), d = V.norm([e[0] - f[0], e[1] - f[1], 0]), out = [-d[1], d[0]], u = t / last;
				const w = big * (k === 3 ? 0.0080 * (1 - q / N) + 0.0010 : 0.0092 - 0.0016 * u) * (k < 3 ? 1.08 - 0.26 * q / N : 1), h = (k === 3 ? 0.0062 * (1 - q / N) + 0.0012 : 0.0058) + (k < 3 ? q : N - q) / N * 0.0022, c = 0.0028;
				const at = (o, z) => { const x = p[0] + out[0] * o, y = p[1] + out[1] * o; return [s * x, y, ribZ(r) + p[2] + z]; };
				const m = Math.min(c, w * 0.5), n = Math.min(c, h * 0.5);
				rings.push([at(h, -w + m), at(h, w - m), at(h - n, w), at(-h + n, w), at(-h, w - m), at(-h, -w + m), at(-h + n, -w), at(h - n, -w)]);
			}
			const m = empty(), put = (P, red) => face(m, s > 0 ? P : P.slice().reverse(), red, 1, inside);
			for (let q = 0; q < N; q++) for (let j = 0; j < 8; j++) { const A = rings[q], B = rings[q + 1], i = (j + 1) % 8; put([A[j], A[i], B[i], B[j]], j % 2 ? 0.95 : 0.15); }
			put(rings[0].slice().reverse(), 0.6); put(rings[N], 0.8);
			all.push(m);
		});
	}
	return join(all);
}
// The spent shell (its own origin: its middle): a rim, a groove, a body, a neck you can see into.
function casing() {
	const L = [[0, 0.043], [0.0150, 0.043], [0.0160, 0.041], [0.0160, 0.038], [0.0125, 0.036], [0.0125, 0.033], [0.0155, 0.030], [0.0142, -0.018], [0.0098, -0.028], [0.0096, -0.043], [0.0080, -0.043], [0.0080, -0.020], [0, -0.020]], m = empty(), n = 12;
	const at = (q, i) => { const a = i / n * TAU; return [Math.cos(a) * q[0], Math.sin(a) * q[0], q[1]]; };
	for (let k = 0; k < L.length - 1; k++) for (let i = 0; i < n; i++) { const a = L[k], b = L[k + 1], P = [at(a, i), at(b, i), at(b, i + 1), at(a, i + 1)].filter((p, j, all) => all.findIndex(q => V.norm && Math.hypot(...V.sub(p, q)) < 1e-6) === j); face(m, P, [1, 2, 8, 9].includes(k) ? 0.9 : 0.35, k > 9 ? 0.25 : 1); }
	return m;
}
// The cooling plates: thin, pointed, smaller toward the muzzle; the barrel runs through them.
const PLATES = 13, plateZ = i => -0.238 - i * 0.0355;
function plates() {
	const all = [];
	for (let i = 0; i < PLATES; i++) {
		const k = 1 - 0.50 * i / (PLATES - 1), z = plateZ(i), h = 0.128 * k, w = 0.086 * k;
		const P = [[-0.020 * k, Y - 0.048 * k], [0.020 * k, Y - 0.048 * k], [w, Y - 0.006], [w * 0.92, Y + 0.030 * k], [0.013 * k, Y + h], [-0.013 * k, Y + h], [-w * 0.92, Y + 0.030 * k], [-w, Y - 0.006]];
		all.push(prism(P, z - 0.0060, z + 0.0060, 0.0018, { tint: lit }));
		for (const s of [-1, 1]) {   // (its two faces again in rings round the barrel, or the heat couldn't fall off along them)
			const at = (j, f) => { const q = P[j % 8]; return [q[0] * f * 0.965, Y + (q[1] - Y) * f * 0.965, z + s * 0.0062]; };
			for (let j = 0; j < 8; j++) for (let f = 0; f < 5; f++) { const a = at(j, f / 5), b = at(j, (f + 1) / 5), c = at(j + 1, (f + 1) / 5), d = at(j + 1, f / 5), q = f ? [a, b, c, d] : [a, b, c]; face(all.faces || (all.faces = empty()), s > 0 ? q : q.slice().reverse(), 0.12, 1, lit); }
		}
	}
	return join([...all, all.faces]);
}
function barrel() {
	const bars = both(s => [prism(rect(s * 0.030 - 0.004, Y - 0.026, s * 0.030 + 0.004, Y - 0.018), -0.700, -0.200, 0.001, { tint: lit })]);
	return join([hoop(0, Y, 0.010, 0.0225, -0.800, -0.160, 14, 0.002, { tint: full }), ...bars]);
}
// Its mouth: a blunt block, slotted at the sides, two jaws in front.
function muzzle() {
	const b = [[-0.024, Y - 0.032], [0.024, Y - 0.032], [0.038, Y - 0.016], [0.038, Y + 0.020], [0.020, Y + 0.040], [-0.020, Y + 0.040], [-0.038, Y + 0.020], [-0.038, Y - 0.016]];
	const jaw = s => prism([[0.700, -0.020], [0.846, -0.010], [0.858, 0.004], [0.846, 0.016], [0.700, 0.026]].map(q => [q[0], q[1] + Y]), s > 0 ? 0.028 : -0.043, s > 0 ? 0.043 : -0.028, 0.004, { to: side, tint: p => lit(p) * 0.8 });
	return join([...[[-0.722, -0.698], [-0.752, -0.732], [-0.782, -0.762], [-0.812, -0.792]].map(([z0, z1]) => prism(b, z0, z1, 0.004, { tint: lit })), prism(rect(-0.012, Y + 0.030, 0.012, Y + 0.046), -0.812, -0.698, 0.003), jaw(-1), jaw(1)]);
}
// The grenade's tube: wide, ribbed, hung under the barrel; its breech sits in the nose.
function launcher() {
	const t = { turn: TAU / 24 };
	return join([hoop(0, T, 0.033, 0.0405, -0.590, -0.205, 12, 0.003, t), hoop(0, T, 0.031, 0.047, -0.612, -0.576, 12, 0.004, t), ...[0, 1, 2, 3].map(i => hoop(0, T, 0.038, 0.0455, -0.350 - i * 0.030, -0.336 - i * 0.030, 12, 0.003, t)),
		hoop(0, T, 0.030, 0.050, -0.275, -0.210, 12, 0.005, t), ...[-0.30, -0.55].map(z => prism(rect(-0.014, T + 0.034, 0.014, Y - 0.018), z - 0.012, z + 0.012, 0.003)),
		prism(rect(-0.013, T - 0.056, 0.013, T - 0.036), -0.550, -0.250, 0.003)]);
}
// Lights down the tube's sides (the next grenade is ready).
function ready() { return join(both(s => [0, 1, 2].map(i => prism(rect(s * 0.0500 - 0.0022, T - 0.008, s * 0.0500 + 0.0022, T + 0.008), -0.266 + i * 0.0155, -0.257 + i * 0.0155, 0)))); }
// The block that slams back (its own origin: its middle).
function bolt() {
	const b = [[-0.026, -0.026], [0.026, -0.026], [0.036, -0.014], [0.036, 0.014], [0.026, 0.026], [-0.026, 0.026], [-0.036, 0.014], [-0.036, -0.014]];
	return join([prism(b, -0.062, 0.062, 0.004, { red: 0.45 }), ...[0, 1, 2, 3].map(i => prism(b.map(q => [q[0] * 1.12, q[1] * 1.12]), -0.050 + i * 0.016, -0.042 + i * 0.016, 0.0015, { red: 0.6 })), prism(ngon(0, 0, 0.013, 8), -0.130, -0.060, 0.002, { red: 0.7 })]);
}
function piston() { return join([prism(ngon(0, 0, 0.0145, 10), -0.10, 0.030, 0.002, { red: 0.6 }), prism(ngon(0, 0, 0.0185, 10), 0.026, 0.040, 0.003, { red: 0.4 })]); }
// What's behind the block: embers, strands that writhe.
function arc() {
	const all = [];
	for (let s = 0; s < 3; s++) for (const y of [0.030, 0.092]) { const pts = [], rad = []; for (let i = 0; i <= 40; i++) { const t = i / 40, a = s * 2.1 + t * 13 + y * 90; pts.push([Math.sin(a) * 0.030 + Math.sin(a * 2.3 + s) * 0.006, y + Math.cos(a * 1.4) * 0.0055, -0.158 + t * 0.238]); rad.push(0.0048 + 0.0014 * Math.sin(t * 29 + s * 2.1)); } all.push(tube(pts, rad, 5, 1)); }
	return paint(join(all), () => [0, 1, 0, 0]);
}
// Twelve lamps round the piston. Blue says which (0 at the bottom left, then round over the top).
function lamps() {
	return join(Array.from({ length: 12 }, (_, i) => { const a = -TAU * 0.36 - i / 11 * TAU * 0.78, x = Math.cos(a) * 0.0385 * 1, y = Y + Math.sin(a) * 0.0385, pts = [], rad = []; for (let k = 0; k <= 8; k++) { const t = k / 8; pts.push([x, y, 0.160 + t * 0.0145]); rad.push(0.0066 * Math.sqrt(Math.max(1 - t * t, 0)) + 0.0002); } return paint(tube(pts, rad, 10, 1), () => [0, 1, (i + 0.5) / 12, 0]); }));
}
// The magazine (its own origin: the middle of its top): bent forward, ribbed, a slot down its back.
function mag() {
	const all = [];
	for (let i = 0; i < 5; i++) { const y = -i * 0.034, f = 0.0022 * i * i; all.push(prism([[-0.040 + f, y - 0.033], [0.040 + f, y - 0.033 + 0.004], [0.040 + f * 0.6, y], [-0.040 + f * 0.6, y - 0.002]], -0.0215 - (i % 2) * 0.002, 0.0215 + (i % 2) * 0.002, 0.003, { to: side })); }
	return join([...all, prism([[-0.012, -0.186], [0.084, -0.176], [0.080, -0.160], [-0.008, -0.168]], -0.027, 0.027, 0.004, { to: side, red: 0.3 })]);
}
function handle() { return join([prism(rect(-0.030, -0.006, 0.008, 0.006), -0.010, 0.010, 0.002, { red: 0.5 }), prism(ngon(-0.034, 0, 0.0105, 8), -0.014, 0.014, 0.003, { red: 0.5 })]); }
// A fat cable from its back to the tube's breech, down the side you see.
function cable() {
	const P = [[-0.050, 0.004, 0.104], [-0.084, -0.022, 0.084], [-0.083, -0.050, 0.000], [-0.080, -0.062, -0.080], [-0.076, -0.072, -0.160], [-0.052, -0.066, -0.232]], all = [];
	for (let c = 0; c < 2; c++) { const pts = [], rad = []; for (let q = 0; q <= 60; q++) { const u = q / 60 * 5, j = Math.min(Math.floor(u), 4), f = u - j, a = P[Math.max(j - 1, 0)], b = P[j], e = P[j + 1], d = P[Math.min(j + 2, 5)]; const r = [0, 1, 2].map(m => 0.5 * (2 * b[m] + (e[m] - a[m]) * f + (2 * a[m] - 5 * b[m] + 4 * e[m] - d[m]) * f * f + (3 * b[m] - a[m] - 3 * e[m] + d[m]) * f * f * f)); pts.push([r[0] + c * 0.006, r[1] - c * 0.0145, r[2] + c * 0.004]); rad.push(0.0078 * (q % 2 ? 1.13 : 0.93)); } all.push(tube(pts, rad, 8, 1)); }
	return paint(join(all), () => [0.2, 0.9, 0, 0]);
}
// All of it is this much bigger than written here (the scene's places too), but for the shell.
const BIG = 1.1, big = m => { m.P = m.P.map(p => V.mul(p, BIG)); return m; };
exports.BIG = BIG;
exports.parts = { bolt, piston, handle, launcher, ready, casing, mag };   // (the new AR, ar.js, reuses these)
exports.build = () => ({ ...Object.fromEntries(Object.entries({ shell, frame, ribs, plates, barrel, muzzle, launcher, ready, bolt, piston, arc, lamps, mag, handle, cable }).map(([n, f]) => [n, big(f())])), casing: casing() });
