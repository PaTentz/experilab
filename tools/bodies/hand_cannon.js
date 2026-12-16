// The pistol: a hand cannon, a machine for keeping something burning inside it. Three split rails round the
// fire with coils between them, prongs at the muzzle (three, each its own part: they snap open with every shot),
// armour plates over its back, a drum of twelve glowing cells, and a little screen towards you with what's left.
// Metres, muzzle toward -Z. The drum and the cells turn round Z at their own origin; a prong turns round its root.
// (The one before it, half bone: hand_cannon_bone.js.)
const { V, tube, join } = require('./sculpt.js');
const { cut, any, solid, paint } = require('./solid.js');
const { prism, hoop, rect, ngon, around } = require('./hard.js');
const TAU = Math.PI * 2, Y = 0.095;   // (the bore's height)
const round2 = (u, w) => Math.hypot(Math.max(u, 0), Math.max(w, 0)) + Math.min(Math.max(u, w), 0);
const bar = (x, y, r, z0, z1, n, b = 0.003) => p => { const a = Math.atan2(p[1] - y, p[0] - x), l = Math.hypot(p[0] - x, p[1] - y), s = TAU / n, k = a - Math.round(a / s) * s; return round2(l * Math.cos(k) - r + b, Math.max(z0 - p[2], p[2] - z1) + b) - b; };
const rod = (x, y, r, z0, z1, b = 0.002) => p => round2(Math.hypot(p[0] - x, p[1] - y) - r + b, Math.max(z0 - p[2], p[2] - z1) + b) - b;
const side = p => [p[2], p[1], -p[0]];   // (an outline drawn from the side, its x forward, pushed across)
const tipped = (c, a) => p => { const k = Math.cos(a), s = Math.sin(a); return [c[0] + p[0], c[1] + p[1] * k + p[2] * s, c[2] - p[1] * s + p[2] * k]; };   // (leaned back by a, round c)
const RAILS = [90, 210, 330].map(d => d / 360 * TAU);
// How much of the fire's light falls on a thing: what faces it, near it (blue, worn_metal's `inner`).
const lit = (p, n) => { const x = p[0], y = p[1] - Y, l = Math.hypot(x, y) || 1e-4, f = -(n[0] * x + n[1] * y) / l; return p[2] < -0.185 ? Math.max(f * 0.9 + 0.12, 0) * Math.min(1, Math.pow(0.055 / Math.max(l, 0.03), 1.4)) : 0; };
const full = () => 1;

function rails() {
	const all = [];
	for (const a of RAILS) {
		const to = around(0, Y, a);
		all.push(prism(rect(-0.015, 0.056, 0.015, 0.081), -0.500, -0.195, 0, { to, tint: () => 0.9, green: 0.6 }));   // (what holds the blocks: it glows between them)
		[[-0.497, -0.440], [-0.433, -0.376], [-0.369, -0.302], [-0.295, -0.205]].forEach(([z0, z1], i) => { const k = 0.88 + i * 0.05;
			all.push(prism([[-0.019, 0.051], [0.019, 0.051], [0.031 * k, 0.066], [0.031 * k, 0.078], [0.020 * k, 0.092 * (0.94 + i * 0.02)], [-0.020 * k, 0.092 * (0.94 + i * 0.02)], [-0.031 * k, 0.078], [-0.031 * k, 0.066]], z0, z1, 0.0028, { to, tint: lit }));
			all.push(prism(rect(-0.010, 0.085, 0.010, 0.0925 * (0.94 + i * 0.02) + 0.003), z0 + 0.012, z1 - 0.012, 0.0015, { to })); });
	}
	return join(all);
}
function coils() { const all = []; for (let i = 0; i < 9; i++) { const z = -0.222 - i * 0.0335; all.push(hoop(0, Y, 0.0425, 0.0505, z - 0.0065, z + 0.0065, 20, 0.002, { tint: lit, red: 0.3 })); } return join(all); }
// What holds it: rings before the drum and at the muzzle, a beam over and under the drum, a wall behind it, the neck.
function frame() {
	const wall = (r, z0, z1, b) => prism(ngon(0, Y, r, 8, TAU / 16), z0, z1, b);
	return join([
		hoop(0, Y, 0.046, 0.099, -0.208, -0.178, 12, 0.004, { tint: lit, turn: TAU / 24 }), hoop(0, Y, 0.046, 0.076, -0.528, -0.498, 12, 0.004, { tint: lit, turn: TAU / 24 }), hoop(0, Y, 0.045, 0.062, -0.540, -0.526, 12, 0.002, { tint: lit }),
		...RAILS.map(a => prism(rect(-0.020, 0.060, 0.020, 0.088), -0.536, -0.494, 0.004, { to: around(0, Y, a) })),
		prism(rect(-0.024, Y + 0.107, 0.024, Y + 0.124), -0.205, 0.046, 0.004), prism(rect(-0.028, Y - 0.126, 0.028, Y - 0.108), -0.205, 0.046, 0.004),
		wall(0.080, -0.012, 0.030, 0.005), wall(0.066, 0.030, 0.052, 0.005), prism(rect(-0.021, Y + 0.040, 0.021, Y + 0.120), -0.010, 0.044, 0.004),
		prism([[-0.098, -0.022], [-0.004, -0.030], [0.030, -0.018], [0.024, 0.045], [-0.048, 0.050], [-0.092, 0.018]], -0.028, 0.028, 0.006, { to: side }),
		prism(rect(-0.044, -0.034, 0.044, 0.034), -0.030, 0.0, 0.005, { to: tipped([0, Y + 0.004, 0.072], 0.42) }),   // (the screen's case)
		...[-1, 1].map(s => prism(rect(s * 0.0475 - 0.0035, -0.026, s * 0.0475 + 0.0035, 0.026), -0.022, 0.005, 0.0018, { to: tipped([0, Y + 0.004, 0.072], 0.42) })),
		...[[[-0.076, -0.020], [-0.070, -0.074]], [[-0.072, -0.074], [0.000, -0.082]], [[-0.002, -0.082], [0.026, -0.026]]].map(([a, b]) => { const d = V.norm([b[0] - a[0], b[1] - a[1], 0]), w = 0.0045, n = [-d[1] * w, d[0] * w]; return prism([[-a[0] - n[0], a[1] - n[1]], [-b[0] - n[0], b[1] - n[1]], [-b[0] + n[0], b[1] + n[1]], [-a[0] + n[0], a[1] + n[1]]].reverse(), -0.011, 0.011, 0.0015, { to: side }); })]);
}
// Over its back: armour plates, each tucked under the next, each with its blade.
const LINE = [[-0.515, 0.181], [-0.42, 0.190], [-0.32, 0.196], [-0.21, 0.213], [-0.10, 0.224], [-0.01, 0.224], [0.045, 0.206]];
function plates() {
	const at = t => { const u = t * (LINE.length - 1), i = Math.min(Math.floor(u), LINE.length - 2), k = u - i; return [LINE[i][0] + (LINE[i + 1][0] - LINE[i][0]) * k, LINE[i][1] + (LINE[i + 1][1] - LINE[i][1]) * k]; };
	const all = [], N = 12;
	for (let i = 0; i < N; i++) {
		const t = (i + 0.5) / N, o = at(t), a = at(t - 0.04), b = at(t + 0.04), lean = -Math.atan2(b[1] - a[1], b[0] - a[0]) - 0.07, g = 0.66 + 0.42 * Math.sin(Math.min(t * 1.2, 1) * Math.PI * 0.6), to = tipped([0, o[1], o[0]], lean), L = 0.0255;
		all.push(prism([[-0.033 * g, -0.012], [0.033 * g, -0.012], [0.031 * g, 0.004], [0.017 * g, 0.016 * g], [-0.017 * g, 0.016 * g], [-0.031 * g, 0.004]], -L, L, 0.0022, { to, small: 0.86 }));
		all.push(prism([[-0.019, 0.010], [0.016, 0.010], [-0.030, 0.014 + 0.032 * g]], -0.0042, 0.0042, 0.0016, { to: p => to(side(p)) }));
	}
	return join(all);
}
// One prong, its root at the origin, forward and then over the muzzle's middle. +Y points out from the bore.
function claw() {
	return join([prism([[-0.014, -0.008], [0.034, -0.008], [0.124, -0.040], [0.120, -0.030], [0.066, 0.010], [0.010, 0.018], [-0.014, 0.012]], -0.0115, 0.0115, 0.0032, { to: side }),
		prism([[0.004, -0.012], [0.034, -0.0115], [0.108, -0.0375], [0.034, -0.004], [0.004, -0.004]], -0.0038, 0.0038, 0, { to: side, tint: full }), prism(ngon(0, 0.002, 0.0095, 8), -0.0155, 0.0155, 0.002, { to: side, red: 0.5 })]);
}
function core() {
	const all = [];
	for (let s = 0; s < 4; s++) { const pts = [], rad = []; for (let i = 0; i <= 60; i++) { const t = i / 60, a = s / 4 * TAU + t * 14, r = 0.0205 + 0.004 * Math.sin(t * 17 + s * 1.7); pts.push([Math.cos(a) * r, Y + Math.sin(a) * r, -0.180 - t * 0.335]); rad.push(0.0105 + 0.0025 * Math.sin(t * 31 + s * 2.6)); } all.push(tube(pts, rad, 8, 1)); }
	return paint(join(all), () => [0, 1, 0, 0]);
}
// Thin burning lines: along the beam, down the rails, in the wall behind the drum.
function lines() {
	const all = [], o = { green: 1 };
	for (const s of [-1, 1]) { all.push(prism(rect(s * 0.0242 - 0.0012, Y + 0.1135, s * 0.0242 + 0.0012, Y + 0.1175), -0.185, 0.030, 0, o)); for (let i = 0; i < 3; i++) all.push(prism(rect(s * 0.0738 - 0.0014, Y - 0.020 + i * 0.013, s * 0.0738 + 0.0014, Y - 0.013 + i * 0.013), -0.004, 0.022, 0, o)); }
	for (const a of RAILS) for (const s of [-1, 1]) all.push(prism(rect(s * 0.0285 - 0.0008, 0.0705, s * 0.0285 + 0.0008, 0.0735), -0.288, -0.212, 0, { to: around(0, Y, a) }));
	return join(all);
}
const slot = i => [Math.cos(TAU / 4 + i / 12 * TAU) * 0.0865, Math.sin(TAU / 4 + i / 12 * TAU) * 0.0865];
function drum() {
	const f = any(bar(0, 0, 0.100, -0.070, -0.048, 24, 0.004), bar(0, 0, 0.100, 0.040, 0.062, 24, 0.004), bar(0, 0, 0.074, -0.07, 0.066, 24, 0.003), bar(0, 0, 0.091, -0.006, 0.006, 24, 0.002));
	return solid(cut(f, ...Array.from({ length: 12 }, (_, i) => rod(...slot(i), 0.0172, -0.1, 0.1)), rod(0, 0, 0.030, 0.052, 0.1)), [-0.106, -0.106, -0.076], [0.106, 0.106, 0.072], 0.0038);
}
// Twelve cells of glass. Blue says which one it is (0 at the top, then round to the left).
function cells() {
	const all = [];
	for (let i = 0; i < 12; i++) { const [x, y] = slot(i), pts = [], rad = []; for (let k = 0; k <= 14; k++) { const t = k / 14, e = Math.min(t, 1 - t) * 14; pts.push([x, y, -0.056 + t * 0.126]); rad.push(0.0150 * Math.sqrt(Math.min(1, e / 2.2)) + 0.0003); } all.push(paint(tube(pts, rad, 12, 1), () => [0, 1, (i + 0.5) / 12, 0])); }
	return join(all);
}
function collars() { return join(Array.from({ length: 12 }, (_, i) => [-0.044, 0.051].map(z => hoop(...slot(i), 0.0142, 0.0180, z - 0.0055, z + 0.0055, 10, 0.0015, { red: 0.4 }))).flat()); }
const HOSE = (s, i) => [s * (0.040 + 0.010 * i), Y - 0.034 - 0.018 * i];   // (where they leave its back)
function plugs() { return join([-1, 1].flatMap(s => [0, 1, 2].map(i => prism(ngon(...HOSE(s, i), 0.0105, 6), 0.030, 0.066 - i * 0.008, 0.002, { red: 0.4 })))); }
function hoses() {   // out of its back, round the hand, into the wrist
	const all = [];
	for (const s of [-1, 1]) for (let i = 0; i < 3; i++) {
		const k = i - 1, pts = [], rad = [], h = HOSE(s, i), P = [[h[0] * 1.2, h[1] * 1.2, 0.068 - i * 0.008], [s * (0.056 + 0.008 * i), h[1] * 1.1 - 0.010, 0.112 - 0.012 * i], [s * 0.063, -0.010 - 0.022 * i, 0.124 - 0.022 * i], [s * 0.058, -0.070 - 0.016 * i, 0.112 - 0.014 * i], [s * 0.049, -0.118 - 0.013 * i, 0.128 + 0.004 * k], [s * 0.034, -0.150 - 0.010 * i, 0.140]];
		for (let q = 0; q <= 48; q++) { const u = q / 48 * 5, j = Math.min(Math.floor(u), 4), f = u - j, a = P[Math.max(j - 1, 0)], b = P[j], c = P[j + 1], d = P[Math.min(j + 2, 5)]; pts.push([0, 1, 2].map(m => 0.5 * (2 * b[m] + (c[m] - a[m]) * f + (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * f * f + (3 * b[m] - a[m] - 3 * c[m] + d[m]) * f * f * f))); rad.push((0.0080 - 0.0012 * i) * (q % 2 ? 1.14 : 0.92)); }
		all.push(paint(tube(pts, rad, 8, 1), () => [0.2, 0.9, 0, 0]));
	}
	return join(all);
}
function butt() { return join([prism([[-0.168, -0.212], [-0.092, -0.188], [-0.070, -0.146], [-0.128, -0.130], [-0.168, -0.168]], -0.037, 0.037, 0.006, { to: side }), prism([[-0.150, -0.188], [-0.100, -0.172], [-0.099, -0.166], [-0.149, -0.182]], -0.0378, 0.0378, 0, { to: side, tint: full })]); }
// All of it is this much bigger than written here, but for what fits the hand (the hoses, the butt).
const BIG = 1.2, big = m => { m.P = m.P.map(p => V.mul(p, BIG)); return m; };
exports.build = () => ({ rails: big(rails()), coils: big(coils()), frame: big(frame()), plates: big(plates()), claw: big(claw()), core: big(core()), lines: big(lines()), drum: big(drum()), cells: big(cells()), collars: big(collars()), plugs: big(plugs()), hoses: hoses(), butt: butt() });
