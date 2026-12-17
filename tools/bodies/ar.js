// The assault rifle, the hand cannon's long sibling: the same machine for keeping a fire burning, stretched out for
// a gun that never stops. A cage of four split rails round a twisting fire (the hand cannon has three), coils
// between them that go red hot while you fire, the same pale bladed plates down its back, four prongs at the muzzle
// that flick with every bullet, twelve glass cells round its back (facing you) that fill with fire as it heats, hoses round
// the hand into the wrist, the grenade's tube underneath. The block still slams back in the open receiver.
// Metres, muzzle toward -Z. The bolt, the piston, the magazine, the handle and each prong are parts of their own,
// at their own origin. (The one before it, with the ribs: rifle.js, scenes/weapons/models/kept/rifle_hands_ribs.tscn.)
const { V, tube, join } = require('./sculpt.js');
const { paint } = require('./solid.js');
const { prism, hoop, rect, ngon, around } = require('./hard.js');
const old = require('./rifle.js').parts;
const TAU = Math.PI * 2, Y = 0.062;   // (the bore's height: as the one before, so the hand and the moving parts fit)
const side = p => [p[2], p[1], -p[0]];   // (an outline drawn from the side, its x forward, pushed across)
const tipped = (c, a) => p => { const k = Math.cos(a), s = Math.sin(a); return [c[0] + p[0], c[1] + p[1] * k + p[2] * s, c[2] - p[1] * s + p[2] * k]; };
const RAILS = [45, 135, 225, 315].map(d => d / 360 * TAU);
const FRONT = -0.520, BACK = -0.205;   // (the cage, from the receiver to the muzzle ring)
// How much of the fire's light falls on a thing: what faces it, near it (blue, worn_metal's `inner`).
const lit = (p, n) => { const x = p[0], y = p[1] - Y, l = Math.hypot(x, y) || 1e-4, f = -(n[0] * x + n[1] * y) / l; return Math.max(f * 0.9 + 0.12, 0) * Math.min(1, Math.pow(0.045 / Math.max(l, 0.025), 1.4)); };
const full = () => 1;

// Four split rails, all one size to the muzzle: a holder that glows between its blocks, six blocks on it.
function rails() {
	const all = [], n = 4, len = (BACK - FRONT) / n;
	for (const a of RAILS) {
		const to = around(0, Y, a);
		all.push(prism(rect(-0.010, 0.038, 0.010, 0.056), FRONT, BACK, 0, { to, tint: () => 0.9, green: 0.6 }));
		for (let i = 0; i < n; i++) {
			const z0 = FRONT + i * len + 0.005, z1 = z0 + len - 0.010;
			all.push(prism([[-0.013, 0.035], [0.013, 0.035], [0.022, 0.045], [0.022, 0.054], [0.014, 0.064], [-0.014, 0.064], [-0.022, 0.054], [-0.022, 0.045]], z0, z1, 0.0024, { to, tint: lit }));
			all.push(prism(rect(-0.007, 0.060, 0.007, 0.067), z0 + 0.010, z1 - 0.010, 0.0012, { to }));
		}
	}
	return join(all);
}
// The coils between the rails: they go red hot while you fire.
function coils() { const all = []; for (let i = 0; i < Math.floor((BACK - FRONT - 0.020) / 0.0345); i++) { const z = BACK - 0.016 - i * 0.0345; all.push(hoop(0, Y, 0.0285, 0.0345, z - 0.0055, z + 0.0055, 18, 0.0018, { tint: lit, red: 0.3 })); } return join(all); }
// What holds it: the receiver (an eight-sided case open at the sides, where the block slams back), the ring where
// the cage starts, the muzzle's ring, a wall at its back, what holds the hand and the tube.
function frame() {
	const oct = ngon(0, Y, 0.074, 8, TAU / 16);
	const cap = (up) => { const g = 0.024, P = oct.filter(q => up ? q[1] > Y + g : q[1] < Y - g); const x = oct[0][0]; return up ? [[x, Y + g], ...P, [-x, Y + g]] : [[-x, Y - g], ...P, [x, Y - g]]; };
	return join([
		prism(cap(true), BACK, 0.062, 0.005), prism(cap(false), BACK, 0.062, 0.005),
		prism(oct, 0.062, 0.090, 0.006), prism(ngon(0, Y, 0.060, 8, TAU / 16), 0.090, 0.104, 0.005),   // (its back wall)
		hoop(0, Y, 0.034, 0.084, BACK - 0.030, BACK, 8, 0.004, { tint: lit, turn: TAU / 16 }),   // (where the cage starts)
		hoop(0, Y, 0.034, 0.074, FRONT - 0.034, FRONT, 8, 0.004, { tint: lit, turn: TAU / 16 }), hoop(0, Y, 0.014, 0.036, FRONT - 0.046, FRONT - 0.020, 12, 0.003, { tint: lit }),
		...RAILS.map(a => prism(rect(-0.016, 0.040, 0.016, 0.070), FRONT - 0.030, FRONT + 0.012, 0.003, { to: around(0, Y, a) })),
		prism([[-0.085, -0.074], [0.020, -0.078], [0.034, -0.060], [0.034, -0.010], [-0.085, -0.010]], -0.026, 0.026, 0.004, { to: side }),   // (over the hand)
		...[[[0.018, -0.078], [0.028, -0.136]], [[0.030, -0.134], [-0.058, -0.146]], [[-0.054, -0.146], [-0.072, -0.100]]].map(([a, b]) => { const d = V.norm([b[0] - a[0], b[1] - a[1], 0]), w = 0.0048, n = [-d[1] * w, d[0] * w]; return prism([[a[0] - n[0], a[1] - n[1]], [b[0] - n[0], b[1] - n[1]], [b[0] + n[0], b[1] + n[1]], [a[0] + n[0], a[1] + n[1]]], -0.011, 0.011, 0.0015, { to: side }); }),   // (the trigger guard)
		prism(rect(-0.031, -0.110, 0.031, -0.030), -0.160, -0.060, 0.004),   // (the magazine's mouth)
		...[-0.27, -0.45].map(z => prism(rect(-0.012, -0.012, 0.012, Y - 0.034), z - 0.012, z + 0.012, 0.003)),   // (what holds the tube)
		hoop(0, Y, 0.016, 0.027, 0.104, 0.130, 12, 0.003)]);   // (where the piston comes out)
}
// Down its back: the hand cannon's pale plates, each tucked under the next, each with its blade.
const LINE = [[FRONT + 0.010, 0.121], [-0.420, 0.122], [-0.330, 0.123], [-0.250, 0.126], [-0.170, 0.140], [-0.060, 0.144], [0.040, 0.142], [0.100, 0.128]];
function spine() {
	const at = t => { const u = t * (LINE.length - 1), i = Math.max(0, Math.min(Math.floor(u), LINE.length - 2)), k = u - i; return [LINE[i][0] + (LINE[i + 1][0] - LINE[i][0]) * k, LINE[i][1] + (LINE[i + 1][1] - LINE[i][1]) * k]; };
	const all = [], N = 16;
	for (let i = 0; i < N; i++) {
		const t = (i + 0.5) / N, o = at(t), a = at(t - 0.03), b = at(t + 0.03), lean = -Math.atan2(b[1] - a[1], b[0] - a[0]) - 0.07, g = 0.86 + 0.16 * Math.sin(t * Math.PI), to = tipped([0, o[1], o[0]], lean), L = 0.0225;
		all.push(prism([[-0.030 * g, -0.012], [0.030 * g, -0.012], [0.028 * g, 0.004], [0.016 * g, 0.015 * g], [-0.016 * g, 0.015 * g], [-0.028 * g, 0.004]], -L, L, 0.0022, { to, small: 0.86 }));
		all.push(prism([[-0.017, 0.010], [0.014, 0.010], [-0.026, 0.013 + 0.026 * g]], -0.0038, 0.0038, 0.0016, { to: p => to(side(p)) }));
	}
	return join(all);
}
// One prong, its root at the origin, forward and then in over the muzzle. +Y points out from the bore.
function claw() {
	return join([prism([[-0.012, -0.007], [0.028, -0.007], [0.088, -0.030], [0.085, -0.022], [0.050, 0.008], [0.008, 0.015], [-0.012, 0.010]], -0.0095, 0.0095, 0.0028, { to: side }),
		prism([[0.004, -0.010], [0.028, -0.0095], [0.076, -0.028], [0.028, -0.003], [0.004, -0.003]], -0.0032, 0.0032, 0, { to: side, tint: full }), prism(ngon(0, 0.002, 0.0080, 8), -0.013, 0.013, 0.002, { to: side, red: 0.5 })]);
}
// The fire: four strands twisting down the cage and on into the receiver, round the block.
function core() {
	const all = [];
	for (let s = 0; s < 4; s++) { const pts = [], rad = []; for (let i = 0; i <= 90; i++) { const t = i / 90, a = s / 4 * TAU + t * 22, r = 0.017 + 0.0035 * Math.sin(t * 23 + s * 1.7); pts.push([Math.cos(a) * r, Y + Math.sin(a) * r, 0.060 - t * (0.060 - FRONT + 0.010)]); rad.push(0.0085 + 0.0022 * Math.sin(t * 41 + s * 2.6)); } all.push(tube(pts, rad, 7, 1)); }
	return paint(join(all), () => [0, 1, 0, 0]);
}
// The magazine: the one before's (rifle.js), ribbed, bent forward.
// Its twelve cells in a ring round the back wall, facing you: they fill with fire as it heats, from the bottom left round
// over the top. Blue says which (0 at the bottom left). The ring is open at the bottom, where the hoses leave.
function cells() {
	return join(Array.from({ length: 12 }, (_, i) => { const a = -TAU * 0.36 - i / 11 * TAU * 0.78, x = Math.cos(a) * 0.044, y = Y + Math.sin(a) * 0.044, pts = [], rad = []; for (let k = 0; k <= 8; k++) { const t = k / 8; pts.push([x, y, 0.102 + t * 0.016]); rad.push(0.0072 * Math.sqrt(Math.max(1 - t * t, 0)) + 0.0002); } return paint(tube(pts, rad, 10, 1), () => [0, 1, (i + 0.5) / 12, 0]); }));
}
// Hoses out of its back wall, round the hand, into the wrist (as on the hand cannon).
const HOSE = (s, i) => [s * (0.016 + 0.009 * i), Y - 0.050 - 0.011 * i];   // (under the ring of cells)
function plugs() { return join([-1, 1].flatMap(s => [0, 1, 2].map(i => prism(ngon(...HOSE(s, i), 0.0095, 6), 0.096, 0.118 - i * 0.006, 0.002, { red: 0.4 })))); }
function hoses() {
	const all = [];
	for (const s of [-1, 1]) for (let i = 0; i < 3; i++) {
		const pts = [], rad = [], h = HOSE(s, i), P = [V.mul([h[0] * 1.15, h[1], 0.118 - i * 0.006], BIG), V.mul([s * (0.030 + 0.008 * i), h[1] - 0.012, 0.150 - 0.010 * i], BIG), [s * 0.060, -0.030 - 0.020 * i, 0.150 - 0.020 * i], [s * 0.056, -0.085 - 0.014 * i, 0.128 - 0.012 * i], [s * 0.047, -0.128 - 0.012 * i, 0.136], [s * 0.032, -0.160 - 0.010 * i, 0.146]];
		for (let q = 0; q <= 48; q++) { const u = q / 48 * 5, j = Math.min(Math.floor(u), 4), f = u - j, a = P[Math.max(j - 1, 0)], b = P[j], c = P[j + 1], d = P[Math.min(j + 2, 5)]; pts.push([0, 1, 2].map(m => 0.5 * (2 * b[m] + (c[m] - a[m]) * f + (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * f * f + (3 * b[m] - a[m] - 3 * c[m] + d[m]) * f * f * f))); rad.push((0.0074 - 0.0010 * i) * (q % 2 ? 1.14 : 0.92)); }
		all.push(paint(tube(pts, rad, 8, 1), () => [0.2, 0.9, 0, 0]));
	}
	return join(all);
}
// The grenade's tube: the one before's, pressed shorter to end at the muzzle ring.
const launcher = () => { const m = old.launcher(), k = (FRONT + 0.015 - BACK) / (-0.612 - BACK); m.P = m.P.map(p => [p[0], p[1], p[2] < BACK ? BACK + (p[2] - BACK) * k : p[2]]); return m; };
// All of it is this much bigger than written here (the scene's places too: a heavier gun than the one before, 1.1); the hoses fit the hand.
const BIG = 1.36, big = m => { m.P = m.P.map(p => V.mul(p, BIG)); return m; };
exports.build = () => ({ ...Object.fromEntries(Object.entries({ rails, coils, frame, spine, claw, core, cells, plugs,
	launcher, ready: old.ready, bolt: old.bolt, piston: old.piston, handle: old.handle, mag: old.mag }).map(([n, f]) => [n, big(f())])), hoses: hoses(), casing: old.casing() });
