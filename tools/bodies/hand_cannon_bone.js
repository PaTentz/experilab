// KEPT: the hand cannon before it became a machine (the bone one). Scene: scenes/weapons/models/kept/pistol_hands_bone.tscn
// The pistol: a hand cannon that was grown as much as built. A backbone over the top, iron ribs hanging from it
// round something that burns, claws of bone at the muzzle (five, each its own part: they snap open with every
// shot), and a drum of twelve glowing cells. Hoses run from its back into the hand that holds it.
// Metres, muzzle toward -Z. The drum and the cells turn round Z at their own origin; a claw turns round its root.
const { V, tube, join } = require('./sculpt.js');
const { box, turned, any, cut, solid, paint } = require('./solid.js');
const TAU = Math.PI * 2, Y = 0.095;   // (the bore's height)
const round2 = (u, w) => Math.hypot(Math.max(u, 0), Math.max(w, 0)) + Math.min(Math.max(u, w), 0);
const bar = (x, y, r0, r1, z0, z1, n, b = 0.003, turn = 0) => p => {   // an n-sided bar along Z
	const t = Math.min(Math.max((p[2] - z0) / (z1 - z0), 0), 1), r = r0 + (r1 - r0) * t, a = Math.atan2(p[1] - y, p[0] - x) + turn, l = Math.hypot(p[0] - x, p[1] - y), s = TAU / n, k = a - Math.round(a / s) * s;
	return round2(l * Math.cos(k) - r + b, Math.max(z0 - p[2], p[2] - z1) + b) - b;
};
const rod = (x, y, r, z0, z1, b = 0.002) => p => round2(Math.hypot(p[0] - x, p[1] - y) - r + b, Math.max(z0 - p[2], p[2] - z1) + b) - b;
// How much of the burning core's light falls on the iron: what faces it, near it (blue, worn_metal's `inner`).
const lit = (p, n) => { const x = p[0], y = p[1] - Y, l = Math.hypot(x, y) || 1e-4, in_ = -(n[0] * x + n[1] * y) / l, along = p[2] < -0.185 ? 1 : 0; return along * Math.max(in_ * 0.85 + 0.15, 0) * Math.min(1, Math.pow(0.05 / Math.max(l, 0.03), 1.3)); };

// One rib: a blade bent round the bore from the backbone to a point under it, swept back as it goes down.
const rib = (z, R, reach, thick) => p => {
	const x = p[0], y = p[1] - Y, a = Math.abs(Math.atan2(x, y)), t = a / reach, l = Math.hypot(x, y);
	const rr = R * (1 + 0.10 * Math.sin(Math.min(t, 1) * Math.PI)), w = 1 - 0.72 * Math.min(t, 1.15) ** 2;
	const d = round2(Math.abs(l - rr) - 0.0125 * w * thick, Math.abs(p[2] - z - 0.045 * t * t) - 0.0072 * thick * Math.max(w, 0.2)) - 0.0022;
	return Math.max(d, (a - reach) * l) * 0.8;
};
function ribs() {
	const all = [];
	for (let i = 0; i < 5; i++) { const t = i / 4; all.push(rib(-0.240 - t * 0.215, 0.098 - 0.022 * t, 2.55 - 0.15 * t, 1.25 - 0.25 * t)); }
	const f = any(...all, rod(0, Y - 0.071, 0.0095, -0.50, -0.17, 0.003), rod(0, Y + 0.080, 0.013, -0.50, -0.17, 0.004));
	return solid(f, [-0.115, -0.02, -0.515], [0.115, 0.205, -0.17], 0.0040, lit);
}
// The iron that holds it: a collar in front of the drum and one at the muzzle, a strap over and under the
// drum, a thick wall behind it, and the neck that goes down into the hand.
function frame() {
	const f = any(
		cut(bar(0, Y, 0.098, 0.090, -0.214, -0.178, 8, 0.006), rod(0, Y, 0.050, -0.30, -0.187)),
		cut(any(bar(0, Y, 0.074, 0.080, -0.532, -0.494, 10, 0.006), bar(0, Y, 0.066, 0.066, -0.548, -0.52, 10, 0.004)), rod(0, Y, 0.047, -0.6, -0.48)),
		box([0, Y + 0.119, -0.085], [0.020, 0.011, 0.118], 0.004), box([0, Y - 0.117, -0.085], [0.026, 0.011, 0.118], 0.004),
		cut(bar(0, Y, 0.070, 0.058, -0.012, 0.052, 8, 0.008), rod(0, Y, 0.036, 0.030, 0.08)),
		box([0, Y + 0.085, 0.012], [0.020, 0.044, 0.024], 0.006),
		p => box([0, Y - 0.092, 0.035], [0.029, 0.062, 0.047], 0.016)([p[0], p[1], p[2] + (p[1] - 0.04) * 0.35]));
	const guard = [[0, -0.020, -0.075], [0, -0.052, -0.082], [0, -0.078, -0.062], [0, -0.084, -0.028], [0, -0.072, 0.008], [0, -0.050, 0.028]];
	return join([solid(f, [-0.11, -0.07, -0.555], [0.11, 0.24, 0.11], 0.0044, lit), paint(tube(guard, guard.map(() => 0.0075), 7, 1, { up: [1, 0, 0], flat: 1.5 }), c => [0.6, c[1], 0, 0])]);
}
// Over it all: a backbone, thick at the back and thin at the muzzle, each bone with its thorn and two wings.
// Its last bones bend down over the hand.
const LINE = [[0, 0.183, -0.500], [0, 0.190, -0.40], [0, 0.200, -0.30], [0, 0.214, -0.20], [0, 0.230, -0.10], [0, 0.228, -0.01], [0, 0.198, 0.062], [0, 0.140, 0.104], [0, 0.080, 0.118]];
function spine() {
	const at = t => { const u = t * (LINE.length - 1), i = Math.min(Math.floor(u), LINE.length - 2), k = u - i, a = LINE[Math.max(i - 1, 0)], b = LINE[i], c = LINE[i + 1], d = LINE[Math.min(i + 2, LINE.length - 1)];
		return [0, 1, 2].map(q => 0.5 * (2 * b[q] + (c[q] - a[q]) * k + (2 * a[q] - 5 * b[q] + 4 * c[q] - d[q]) * k * k + (3 * b[q] - a[q] - 3 * c[q] + d[q]) * k * k * k)); };
	const parts = [], N = 15;
	for (let i = 0; i < N; i++) {
		const t = i / (N - 1), o = at(t), n = at(Math.min(t + 0.01, 1)), m = at(Math.max(t - 0.01, 0)), dz = n[2] - m[2], dy = n[1] - m[1], L = Math.hypot(dz, dy), c = dz / L, s = dy / L;
		const g = 0.62 + 0.55 * Math.sin(Math.min(t * 1.15, 1) * Math.PI * 0.62), thorn = (0.030 + 0.016 * Math.sin(t * Math.PI)) * g;
		parts.push(p => { const y0 = p[1] - o[1], z0 = p[2] - o[2], q = [p[0], y0 * c - z0 * s, z0 * c + y0 * s];   // (its own upright)
			if (Math.abs(q[0]) > 0.08 || Math.hypot(q[1], q[2]) > 0.09) return Math.hypot(...q) - 0.06;
			const waist = 0.0135 * g * (1 + 0.28 * Math.min(1, (q[2] / (0.013 * g)) ** 2));
			const body = round2(Math.hypot(q[0] * 0.85, q[1]) - waist + 0.003, Math.abs(q[2]) - 0.0125 * g + 0.003) - 0.003;
			const h = Math.min(Math.max(q[1] / thorn, 0), 1), spike = Math.hypot(q[0] * 1.3, Math.max(q[1] - thorn, 0), (q[2] - 0.018 * h * h * g) * 0.62) - 0.0075 * g * (1 - h * 0.9) - 0.0006;
			const ax = Math.abs(q[0]), k = Math.min(ax / (0.034 * g), 1), wing = Math.hypot(Math.max(ax - 0.034 * g, 0), q[1] - 0.004 + 0.010 * k * k, (q[2] - 0.010 * k) * 0.7) - 0.0070 * g * (1 - k * 0.75) - 0.0005;
			return Math.min(body, spike * 0.8, wing * 0.8); });
	}
	return solid(any(...parts), [-0.055, 0.05, -0.53], [0.055, 0.295, 0.165], 0.0036);
}
// One claw, from its root (the origin) forward: out, then over the muzzle's middle like a beak. +Y is outward.
function claw() {
	const pts = [], rad = [];
	for (let i = 0; i <= 12; i++) { const t = i / 12; pts.push([0, 0.020 * Math.sin(t * Math.PI * 0.75) - 0.046 * t * t * t, 0.014 - 0.135 * t]); rad.push(0.0155 * Math.pow(1 - t, 0.62) * (i === 0 ? 0.75 : 1) + 0.0007); }
	return paint(tube(pts, rad, 9, 1, { up: [1, 0, 0], flat: 1.15 }), (c, p) => [0.35 + 0.5 * Math.min(1, -p[2] / 0.11), 1, p[1] < 0.0 && p[2] < -0.01 ? 0.35 : 0, 0]);
}
// What burns in it: strands wound round each other from the drum to the muzzle.
function core() {
	const all = [];
	for (let s = 0; s < 5; s++) { const pts = [], rad = []; for (let i = 0; i <= 60; i++) { const t = i / 60, a = s / 5 * TAU + t * 9 + Math.sin(t * 23 + s * 2) * 0.35, r = 0.0285 + 0.008 * Math.sin(t * 17 + s * 1.7); pts.push([Math.cos(a) * r, Y + Math.sin(a) * r, -0.180 - t * 0.335]); rad.push(0.0135 + 0.0040 * Math.sin(t * 31 + s * 2.6)); } all.push(tube(pts, rad, 8, 1)); }
	const b = [], r = []; for (let i = 0; i <= 10; i++) { const a = i / 10 * Math.PI / 2; b.push([0, Y, 0.022 + 0.026 * Math.sin(a)]); r.push(0.0345 * Math.cos(a) + 0.0003); } all.push(tube(b, r, 20, 1));   // (and its lens at the back, towards you)
	return paint(join(all), () => [0, 1, 0, 0]);
}
const slot = i => [Math.cos(TAU / 4 + i / 12 * TAU) * 0.0865, Math.sin(TAU / 4 + i / 12 * TAU) * 0.0865];
function drum() {
	const f = any(bar(0, 0, 0.100, 0.100, -0.070, -0.048, 24, 0.005), bar(0, 0, 0.100, 0.100, 0.040, 0.062, 24, 0.005), bar(0, 0, 0.074, 0.074, -0.07, 0.066, 24, 0.004), bar(0, 0, 0.091, 0.091, -0.006, 0.006, 24, 0.003));
	return solid(cut(f, ...Array.from({ length: 12 }, (_, i) => rod(...slot(i), 0.0172, -0.1, 0.1)), rod(0, 0, 0.030, 0.052, 0.1)), [-0.106, -0.106, -0.076], [0.106, 0.106, 0.072], 0.0038);
}
// Twelve cells: glass with the same fire in it. Blue says which one it is (0 at the top, then round to the left).
function cells() {
	const all = [];
	for (let i = 0; i < 12; i++) { const [x, y] = slot(i), pts = [], rad = []; for (let k = 0; k <= 14; k++) { const t = k / 14, e = Math.min(t, 1 - t) * 14; pts.push([x, y, -0.056 + t * 0.126]); rad.push(0.0150 * Math.sqrt(Math.min(1, e / 2.2)) + 0.0003); } all.push(paint(tube(pts, rad, 12, 1), () => [0, 1, (i + 0.5) / 12, 0])); }
	return join(all);
}
function brass() {   // the cells' collars, and the ring round the lens at the back
	return solid(any(...Array.from({ length: 12 }, (_, i) => any(...[-0.044, 0.051].map(z => cut(rod(...slot(i), 0.0178, z - 0.0055, z + 0.0055, 0.002), rod(...slot(i), 0.0135, -0.2, 0.2)))))), [-0.108, -0.108, -0.053], [0.108, 0.108, 0.060], 0.0036);
}
function ring() { return solid(any(cut(rod(0, Y, 0.043, 0.040, 0.060, 0.003), rod(0, Y, 0.0325, 0, 0.1)), ...[0, 1, 2, 3, 4, 5].map(i => { const a = (i + 0.5) / 6 * TAU; return p => Math.hypot(p[0] - Math.cos(a) * 0.048, p[1] - Y - Math.sin(a) * 0.048, (p[2] - 0.050) * 0.8) - 0.0062; })), [-0.06, Y - 0.06, 0.035], [0.06, Y + 0.06, 0.068], 0.0032); }
function hoses() {   // out of its back, round the hand, into the wrist
	const all = [];
	for (const s of [-1, 1]) for (let i = 0; i < 3; i++) {
		const k = i - 1, pts = [], rad = [], P = [[s * (0.030 + 0.009 * i), Y - 0.030 - 0.016 * i, 0.044], [s * (0.052 + 0.006 * i), Y - 0.045 - 0.018 * i, 0.094 - 0.010 * i], [s * 0.060, -0.010 - 0.022 * i, 0.120 - 0.022 * i], [s * 0.056, -0.070 - 0.016 * i, 0.112 - 0.014 * i], [s * 0.047, -0.118 - 0.013 * i, 0.128 + 0.004 * k], [s * 0.032, -0.150 - 0.010 * i, 0.146]];
		for (let q = 0; q <= 40; q++) { const u = q / 40 * 5, j = Math.min(Math.floor(u), 4), f = u - j, a = P[Math.max(j - 1, 0)], b = P[j], c = P[j + 1], d = P[Math.min(j + 2, 5)]; pts.push([0, 1, 2].map(m => 0.5 * (2 * b[m] + (c[m] - a[m]) * f + (2 * a[m] - 5 * b[m] + 4 * c[m] - d[m]) * f * f + (3 * b[m] - a[m] - 3 * c[m] + d[m]) * f * f * f))); rad.push((0.0078 - 0.0012 * i) * (q % 2 ? 1.16 : 0.92)); }
		all.push(paint(tube(pts, rad, 8, 1), (c, p) => [0.2, 0.9, 0, 0]));
	}
	return join(all);
}
function butt() {   // under the hand: the end of the backbone, a hooked bone
	const pts = [], rad = []; for (let i = 0; i <= 14; i++) { const t = i / 14; pts.push([0, -0.130 - 0.085 * t - 0.012 * Math.sin(t * 3), 0.112 + 0.052 * t + 0.075 * t * t * t]); rad.push((0.034 - 0.010 * Math.sin(t * Math.PI)) * Math.pow(1 - t, 0.45) + 0.001); }
	return paint(tube(pts, rad, 11, 1, { up: [1, 0, 0], flat: 1.25 }), (c, p) => [0.3 + Math.min(0.5, Math.max(0, -p[1] - 0.16) * 6), 1, 0, 0]);
}
// All of it is this much bigger than written here, but for what fits the hand (the hoses, the butt).
const BIG = 1.2, big = m => { m.P = m.P.map(p => V.mul(p, BIG)); return m; };
exports.build = () => ({ ribs: big(ribs()), frame: big(frame()), spine: big(spine()), claw: big(claw()), core: big(core()), drum: big(drum()), cells: big(cells()), brass: big(brass()), ring: big(ring()), hoses: hoses(), butt: butt() });
