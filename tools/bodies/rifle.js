// The assault rifle: cold till you hold the trigger. A slab of chipped armour, open at the sides, so you see the
// block inside it slam back with every bullet; a barrel through a stack of cooling plates that go red hot while you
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
	const post = z => both(s => [prism(rect(s * 0.052 - 0.005, 0.008, s * 0.052 + 0.005, 0.108), z - 0.006, z + 0.006, 0.0015)]);
	return join([
		prism(rect(-0.046, 0.010, 0.046, 0.020), -0.164, 0.084, 0.001), prism(rect(-0.046, 0.098, 0.046, 0.106), -0.164, 0.084, 0.001), ...post(-0.084), ...post(0.004),
		prism(rect(-0.014, 0.150, 0.014, 0.160), -0.205, 0.120, 0.002), ...Array.from({ length: 11 }, (_, i) => prism(rect(-0.019, 0.158, 0.019, 0.1685), -0.200 + i * 0.0295, -0.184 + i * 0.0295, 0.002)),
		prism([[-0.085, -0.074], [0.020, -0.078], [0.034, -0.060], [0.034, -0.040], [-0.085, -0.040]], -0.026, 0.026, 0.004, { to: side }),   // (over the hand)
		...[[[0.018, -0.078], [0.028, -0.136]], [[0.030, -0.134], [-0.058, -0.146]], [[-0.054, -0.146], [-0.072, -0.100]]].map(([a, b]) => { const d = V.norm([b[0] - a[0], b[1] - a[1], 0]), w = 0.0048, n = [-d[1] * w, d[0] * w]; return prism([[a[0] - n[0], a[1] - n[1]], [b[0] - n[0], b[1] - n[1]], [b[0] + n[0], b[1] + n[1]], [a[0] + n[0], a[1] + n[1]]], -0.011, 0.011, 0.0015, { to: side }); }),
		prism(rect(-0.029, -0.108, 0.029, -0.076), -0.158, -0.062, 0.004),   // (the magazine's mouth)
		hoop(0, Y, 0.027, 0.047, 0.146, 0.166, 16, 0.003), hoop(0, Y, 0.016, 0.027, 0.146, 0.190, 12, 0.003)]);   // (its back: where the piston comes out)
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
// What's behind the block: a spark that never sits still.
function arc() {
	const all = [];
	for (let s = 0; s < 3; s++) for (const y of [0.030, 0.092]) { const pts = [], rad = []; for (let i = 0; i <= 40; i++) { const t = i / 40, a = s * 2.1 + t * 22 + y * 90; pts.push([Math.sin(a) * 0.030 + Math.sin(a * 2.3 + s) * 0.006, y + Math.cos(a * 1.4) * 0.0055, -0.158 + t * 0.238]); rad.push(0.0022 + 0.0011 * Math.sin(t * 37 + s)); } all.push(tube(pts, rad, 5, 1)); }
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
exports.build = () => ({ shell: shell(), frame: frame(), plates: plates(), barrel: barrel(), muzzle: muzzle(), launcher: launcher(), ready: ready(), bolt: bolt(), piston: piston(), arc: arc(), lamps: lamps(), mag: mag(), handle: handle(), cable: cable() });
