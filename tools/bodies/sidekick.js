// Sidekick: a man stitched out of saddle leather who runs on his hands, upside down, half a step ahead of you. His pieces; metres; he runs along -Z, up is Y.
//   bash tools/comic/make.sh sidekick
const { V, MEAT, BONE, DARK, muscle, ball, hole, spike, tube, bez, both, join, field, tag, skin, bar, strap, frame, circle, box, mirrored } = require('../comic/kit.js');
const L = { arm: 0.82, forearm: 0.74, thigh: 0.98, shin: 0.95 };
const LEATHER = 0, STRAP = 1, BRASS = 2, IRON = 3, TOOTH = 4, EYE = 5, PUPIL = 6;
// a band round what `s` makes, at height y
function ring(s, mirror, y, w, o = {}) {
	const pts = [], n = o.n || 30;
	for (let i = 0; i <= n; i++) { const a = i / n * Math.PI * 2, d = [Math.sin(a), 0, -Math.cos(a)]; let r = 0.02; while (r < 0.9 && field(s, [d[0] * r, y, d[2] * r], mirror) < 0) r += 0.006; r += o.off ?? 0.008; pts.push([d[0] * r, y, d[2] * r]); }
	const m = tag(tube(pts, Array(n + 1).fill(o.thick || 0.011), 6, MEAT, { flat: w / (o.thick || 0.011), up: [0, 1, 0], ao: 0.9 }), o.id ?? STRAP); m.front = pts[0]; return m;
}
const loop = (c, w, h, r) => frame(c, w, h, r, BRASS);

const PIVOT = { chest: [0, 1.95, 0.02], belly: [0, 2.44, 0], hips: [0, 2.72, 0] };
function chest() {
	const s = [
		muscle([0, 1.60, 0.02], [0, 1.95, 0.03], [0, 2.38, 0.0], 0.30, 0.37, 0.23, MEAT, { k: 0.08, tendon: 0 }),
		muscle([0, 1.66, 0.02], null, [0.44, 1.64, 0.0], 0.21, 0.20, 0.17, MEAT, { k: 0.07 }),
		muscle([0.05, 1.70, -0.24], [0.20, 1.76, -0.36], [0.42, 1.68, -0.14], 0.12, 0.15, 0.10, MEAT, { k: 0.045 }),
		muscle([0.09, 1.70, 0.28], [0.30, 1.88, 0.34], [0.12, 2.32, 0.16], 0.12, 0.15, 0.09, MEAT, { k: 0.05 }),
		muscle([0.36, 1.76, 0.0], [0.40, 1.98, 0.0], [0.20, 2.32, -0.02], 0.10, 0.12, 0.08, MEAT, { k: 0.05 }),
	];
	for (let i = 0; i < 5; i++) s.push(muscle([0.03, 1.93 + i * 0.075, -0.33 + i * 0.022], [0.30, 1.99 + i * 0.07, -0.30 + i * 0.02], [0.34 - i * 0.03, 2.03 + i * 0.065, 0.02], 0.022, 0.030, 0.018, MEAT, { k: 0.022 }));   // (ribs under it)
	const m = [skin(s, 0.034, { mirror: true, id: LEATHER })];
	const g1 = ring(s, true, 2.00, 0.050), g2 = ring(s, true, 2.29, 0.042);
	m.push(g1, g2, loop(V.add(g1.front, [0, 0, -0.03]), 0.075, 0.075, 0.015), loop(V.add(g2.front, [0, 0, -0.028]), 0.06, 0.06, 0.013));
	// (a strap over each shoulder, down his chest)
	for (const q of both(tag(tube(Array.from({ length: 10 }, (_, i) => { const y = 1.56 + i * 0.05; let r = 0.1; while (field(s, [0.24, y, -r], true) < 0 && r < 0.7) r += 0.006; return [0.24, y, -r - 0.006]; }), Array(10).fill(0.036), 6, MEAT, { flat: 0.36, up: [0, 0, 1], ao: 0.9 }), STRAP))) m.push(q);
	return join(m, PIVOT.chest);
}
function belly() {
	const s = [muscle([0, 2.30, 0], null, [0, 2.64, 0], 0.21, 0.20, 0.22, MEAT, { k: 0.05, tendon: 0 })];
	for (let i = 0; i < 4; i++) s.push(muscle([0, 2.33 + i * 0.085, -0.19], [0.17, 2.34 + i * 0.085, -0.13], [0.2, 2.35 + i * 0.083, 0.08], 0.042, 0.046, 0.03, MEAT, { k: 0.02 }));
	return join([skin(s, 0.028, { mirror: true, id: LEATHER })], PIVOT.belly);
}
function hips() {   // a saddle: its horn in front, its back rest behind
	const s = [
		muscle([0, 2.72, 0], null, [0.25, 2.74, 0], 0.22, 0.24, 0.19, MEAT, { k: 0.06, tendon: 0 }),
		muscle([0, 2.84, -0.16], [0, 2.96, -0.24], [0, 3.10, -0.27], 0.10, 0.055, 0.045, MEAT, { k: 0.05 }),
		muscle([0, 2.84, 0.18], [0.0, 2.98, 0.27], [0.24, 2.92, 0.20], 0.09, 0.085, 0.06, MEAT, { k: 0.05 }),
		muscle([0.10, 2.70, 0.16], null, [0.22, 2.56, 0.14], 0.10, 0.13, 0.08, MEAT, { k: 0.05 }),
	];
	const m = [skin(s, 0.032, { mirror: true, id: LEATHER }), tag(tube([[0, 3.10, -0.27], [0, 3.125, -0.275], [0, 3.15, -0.28]], [0.075, 0.098, 0.06], 12, BONE, { ao: 1 }), STRAP)];
	const b = ring(s, true, 2.60, 0.055); m.push(b, loop(V.add(b.front, [0, 0, -0.03]), 0.085, 0.08, 0.016));
	return join(m, PIVOT.hips);
}
function arm() {
	const s = [muscle([0, 0.04, 0], [0.02, -0.36, 0], [0, -0.80, 0], 0.17, 0.155, 0.10, MEAT, { k: 0.05 }), ball([0.03, 0.0, 0], 0.20, MEAT, { k: 0.06 }),
		muscle([0.0, -0.10, 0.07], [0.02, -0.38, 0.14], [0, -0.74, 0.05], 0.09, 0.115, 0.05, MEAT, { k: 0.03 }), muscle([0, -0.12, -0.07], [0.0, -0.44, -0.13], [0, -0.74, -0.04], 0.08, 0.105, 0.05, MEAT, { k: 0.03 }), ball([0, -L.arm, 0.03], 0.105)];
	const b = ring(s, false, -0.30, 0.036); return join([skin(s, 0.03, { id: LEATHER }), b, loop(V.add(b.front, [0, 0, -0.02]), 0.05, 0.05, 0.011)]);
}
function forearm() {
	const s = [muscle([0, 0.02, 0], [0.01, -0.26, 0], [0, -L.forearm, 0], 0.105, 0.125, 0.075, MEAT, { k: 0.04 }), muscle([0.05, -0.02, 0], [0.08, -0.25, -0.03], [0.02, -0.60, 0], 0.07, 0.09, 0.04, MEAT, { k: 0.03 }), muscle([-0.05, -0.02, 0.03], [-0.07, -0.25, 0.05], [-0.02, -0.60, 0.02], 0.06, 0.085, 0.04, MEAT, { k: 0.03 })];
	const m = [skin(s, 0.027, { id: LEATHER })]; for (const y of [-0.56, -0.64]) m.push(ring(s, false, y, 0.026)); return join(m);
}
function hand() {   // flat on the floor, fingers along -Z; the floor 0.125 under its wrist; a horseshoe nailed under the palm
	const s = [muscle([0, 0.02, 0.0], [0, -0.02, -0.04], [0, -0.045, -0.20], 0.085, 0.105, 0.075, MEAT, { k: 0.05 }), muscle([-0.08, -0.05, 0.02], [0, -0.05, 0.05], [0.08, -0.05, 0.02], 0.065, 0.07, 0.065, MEAT, { k: 0.05 }), muscle([-0.09, -0.05, -0.17], null, [0.09, -0.05, -0.17], 0.058, 0.062, 0.058, MEAT, { k: 0.04 })];
	const F = [[-0.105, -0.05, 0.34], [-0.04, -0.012, 0.40], [0.035, 0.012, 0.39], [0.105, 0.055, 0.33]];
	for (const [x, dx, l] of F) s.push(muscle([x, -0.03, -0.17], [x + dx * 0.5 + x * 0.35, 0.035, -0.17 - l * 0.5], [x + dx + x * 0.65, -0.085, -0.17 - l], 0.047, 0.045, 0.032, MEAT, { k: 0.012 }));
	s.push(muscle([-0.10, -0.04, -0.02], [-0.21, 0.0, -0.07], [-0.27, -0.085, -0.18], 0.052, 0.05, 0.034, MEAT, { k: 0.02 }));
	const u = Array.from({ length: 15 }, (_, i) => { const a = (-0.80 + i / 14 * 1.6) * Math.PI; return [Math.sin(a) * 0.165, -0.105, 0.0 + Math.cos(a) * 0.165 - 0.05]; });
	return join([skin(s, 0.02, { id: LEATHER }), tag(tube(u, Array(15).fill(0.042), 6, BONE, { flat: 0.42, up: [0, 1, 0], ao: 1 }), IRON)]);
}
function thigh() {
	const s = [muscle([0, 0.02, 0], [0.02, -0.40, -0.02], [0, -L.thigh, 0], 0.20, 0.185, 0.115, MEAT, { k: 0.05 }), muscle([0.02, -0.06, -0.09], [0.03, -0.45, -0.16], [0, -0.90, -0.05], 0.10, 0.12, 0.06, MEAT, { k: 0.035 }), muscle([0, -0.06, 0.10], [0.0, -0.40, 0.17], [0, -0.88, 0.05], 0.10, 0.12, 0.05, MEAT, { k: 0.035 }), ball([0, -L.thigh, -0.05], 0.115, MEAT, { k: 0.05 })];
	const b = ring(s, false, -0.34, 0.045); return join([skin(s, 0.034, { id: LEATHER }), b, loop(V.add(b.front, [0, 0, -0.025]), 0.062, 0.062, 0.013)]);
}
function shin() {   // his boot, up to the knee
	const s = [muscle([0, -0.02, 0], [0, -0.34, 0.03], [0, -L.shin, 0.0], 0.135, 0.145, 0.088, MEAT, { k: 0.04 }), muscle([0, -0.08, 0.05], [0, -0.32, 0.11], [0, -0.72, 0.03], 0.09, 0.115, 0.05, MEAT, { k: 0.04 })];
	return join([skin(s, 0.03, { id: LEATHER }), ring(s, false, -0.055, 0.045, { thick: 0.024, off: 0.012 }), ring(s, false, -0.80, 0.024), ring(s, false, -0.87, 0.024)]);
}
function foot() {   // (origin: the ankle, toes along -Z, the sole 0.19 under it)
	const s = [muscle([0, 0.03, 0.03], [0, -0.05, -0.06], [0, -0.105, -0.28], 0.098, 0.105, 0.075, MEAT, { k: 0.04 }), muscle([0, -0.105, -0.24], [0, -0.10, -0.34], [0, -0.115, -0.47], 0.072, 0.06, 0.022, MEAT, { k: 0.03 }), ball([0, -0.06, 0.085], 0.09, MEAT, { k: 0.05 })];
	const m = [skin(s, 0.024, { id: LEATHER }), tag(tube([[0, -0.115, 0.095], [0, -0.15, 0.10], [0, -0.205, 0.105]], [0.078, 0.070, 0.062], 10, BONE, { ao: 0.9 }), STRAP), tag(tube([[0, -0.165, -0.02], [0, -0.17, -0.16], [0, -0.17, -0.30], [0, -0.145, -0.46]], [0.045, 0.072, 0.072, 0.018], 8, BONE, { flat: 0.24, up: [0, 1, 0], ao: 0.9 }), STRAP)];
	// the spur: a band round his heel, a neck, a star with eight points
	m.push(tag(tube(Array.from({ length: 11 }, (_, i) => { const a = (-0.5 + i / 10) * Math.PI; return [Math.sin(a) * 0.108, -0.045, 0.06 + Math.cos(a) * 0.125]; }), Array(11).fill(0.016), 6, BONE, { ao: 1 }), IRON));
	m.push(tag(tube([[0, -0.045, 0.18], [0, -0.03, 0.25], [0, -0.035, 0.31]], [0.024, 0.02, 0.017], 6, BONE, { ao: 1 }), IRON));
	for (let i = 0; i < 8; i++) { const a = i / 8 * Math.PI * 2; m.push(tag(spike([0, -0.035 + Math.sin(a) * 0.03, 0.34 + Math.cos(a) * 0.03], [0, Math.sin(a), Math.cos(a)], 0.10, 0.026, [0, 0, 0], 4, { n: 2, root: 0 }), IRON)); }
	m.push(tag(tube([[-0.022, -0.035, 0.34], [0, -0.035, 0.34], [0.022, -0.035, 0.34]], [0.03, 0.052, 0.03], 10, BONE, { ao: 1 }), IRON));
	return join(m);
}
const MOUTH = t => { const u = 1 - t, a = [0, -0.185, -0.325], b = [0.15, -0.195, -0.315], c = [0.232, -0.045, -0.155]; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * b[k] + t * t * c[k]); };
function head() {   // the right way up, looking along -Z; origin in its middle
	const s = [
		muscle([0, 0.10, 0.07], [0, 0.19, 0.02], [0, 0.09, -0.09], 0.215, 0.235, 0.19, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.09, 0.02, -0.20], [0.16, -0.01, -0.21], [0.215, 0.03, -0.07], 0.07, 0.085, 0.06, MEAT, { k: 0.05 }),   // (cheeks, pushed up by the grin)
		muscle([0.02, 0.165, -0.255], [0.10, 0.205, -0.245], [0.205, 0.135, -0.13], 0.034, 0.042, 0.03, MEAT, { k: 0.028 }),
		muscle([0, 0.13, -0.27], [0, 0.02, -0.33], [0, -0.035, -0.345], 0.03, 0.045, 0.052, MEAT, { k: 0.03 }), ball([0.034, -0.04, -0.325], 0.032, MEAT, { k: 0.02 }),
		muscle([0.19, 0.0, 0.0], [0.205, -0.20, -0.05], [0.07, -0.335, -0.205], 0.075, 0.085, 0.075, MEAT, { k: 0.05 }), muscle([0, -0.335, -0.23], null, [0.05, -0.335, -0.22], 0.078, 0.08, 0.075, MEAT, { k: 0.05 }),
		muscle([0, -0.08, -0.17], [0.10, -0.1, -0.16], [0.16, -0.08, -0.08], 0.12, 0.13, 0.10, MEAT, { k: 0.06, tendon: 0 }), muscle([0, -0.24, -0.12], null, [0.10, -0.22, -0.08], 0.12, 0.12, 0.10, MEAT, { k: 0.06, tendon: 0 }),
		Object.assign(muscle(V.add(MOUTH(0), [0, 0, -0.03]), V.add(MOUTH(0.55), [0.012, 0, -0.03]), V.add(MOUTH(1), [0.014, 0.004, -0.02]), 0.070, 0.066, 0.016, DARK), { cut: true, k: 0.014 }),
		hole([0.098, 0.085, -0.20], [0.108, 0.085, -0.38], 0.060, 0.058, 0.014),
	];
	const m = [skin(s, 0.0165, { mirror: true, id: LEATHER })];
	const tooth = (c, w, h, d, tilt) => tag(tube([V.add(c, [0, h, 0]), V.add(c, [tilt * 0.3, h * 0.2, 0]), V.add(c, [tilt, -h, 0])], [w * 0.92, w, w * 0.88], 8, BONE, { flat: d / w, up: [0, 0, 1], ao: 1 }), TOOTH);
	for (let i = 0; i < 6; i++) { const t = 0.055 + i * 0.158, q = MOUTH(t), g = 0.050 * (1 - t * 0.62), w = 0.0265 * (1 - t * 0.25); m.push(...both(tooth(V.add(q, [0, g * 0.62, 0.026]), w, g * 0.64, 0.016, (i % 3 - 1) * 0.004)), ...both(tooth(V.add(q, [0.004, -g * 0.66, 0.030]), w * 0.94, g * 0.60, 0.016, (1 - i % 3) * 0.004))); }
	for (const e of both(tag(tube([-1, -0.86, -0.5, 0, 0.5, 0.86, 1].map(t => [0.099, 0.085, -0.222 + t * 0.055]), [0.002, 0.028, 0.0476, 0.055, 0.0476, 0.028, 0.002], 12, BONE, { ao: 1 }), EYE))) { e.N = e.P.map(p => V.norm(V.sub(p, [Math.sign(p[0]) * 0.099, 0.085, -0.222]))); m.push(e); }
	for (const e of both(tag(tube([[0.096, 0.083, -0.262], [0.096, 0.083, -0.2795], [0.096, 0.083, -0.2815]], [0.026, 0.021, 0.0], 12, BONE, { ao: 1 }), PUPIL))) m.push(e);
	// the bridle: rings hooked in the corners of his mouth, straps that pull them back
	const c = MOUTH(1), R = V.add(c, [0.030, 0.002, 0.002]), out = V.norm([0.85, 0, -0.45]), side = V.norm(V.cross([0, 1, 0], out));
	m.push(...both(circle(R, 0.047, 0.011, BRASS, side, [0, 1, 0])));
	const over = (pts, w) => tag(tube(pts.map(p => { let q = p.slice(); const d = V.norm(V.sub(p, [0, p[1] * 0.4, 0.0])); for (let k = 0; k < 80 && field(s, q, true) < 0.004; k++) q = V.add(q, V.mul(d, 0.004)); for (let k = 0; k < 60 && field(s, q, true) > 0.012; k++) q = V.sub(q, V.mul(d, 0.004)); return q; }), Array(pts.length).fill(0.011), 6, MEAT, { flat: w / 0.011, up: [0, 1, 0], ao: 0.95 }), STRAP);
	m.push(...both(over(bez([0.262, -0.035, -0.12], [0.30, 0.02, 0.02], [0.02, 0.08, 0.34], 10), 0.026)));   // (straight back)
	const up = bez([0.255, 0.0, -0.13], [0.33, 0.20, 0.02], [0.0, 0.44, 0.02], 12).map(p => { let q = p.slice(); const d = V.norm(V.sub(p, [0, 0.05, 0])); for (let k = 0; k < 80 && field(s, q, true) < 0.004; k++) q = V.add(q, V.mul(d, 0.004)); for (let k = 0; k < 80 && field(s, q, true) > 0.012; k++) q = V.sub(q, V.mul(d, 0.004)); return q; });
	m.push(...both(tag(tube(up, Array(up.length).fill(0.026), 6, MEAT, { flat: 0.42, up: [1, 0.6, 0], ao: 0.95 }), STRAP)));   // (and over the top of his head)
	const h = join(m); h.P = h.P.map(p => V.mul(p, 1.32)); return h;
}

// His neck is a wrung strap of leather: a stretch of it, hanging down from its top. Several in a row make it whole, however it bends (its wringing meets up at both ends).
const NECK = 0.24;
function neck() {
	const n = 8, sides = 18, pts = Array.from({ length: n + 1 }, (_, i) => [0, 0.02 - (NECK + 0.04) * i / n, 0]), m = tube(pts, Array(n + 1).fill(0.082), sides, MEAT, { up: [0.3, 0.2, 1], ao: 1 });
	for (let i = 0; i <= n; i++) for (let k = 0; k <= sides; k++) { const q = i * (sides + 1) + k, a = k / sides * Math.PI * 2 * 3 + i * Math.PI / 4, d = V.sub(m.P[q], pts[i]); m.P[q] = V.add(pts[i], V.mul(d, 1 + 0.24 * Math.cos(a))); m.C[q] = [0, Math.min(1, Math.max(0.1, 0.55 + 0.5 * Math.cos(a))), 0, LEATHER]; }
	return m;
}
// His stirrup straps: a stretch of one, hanging from its top; and the stirrup at its end.
const rein = () => strap([[0, 0.02, 0], [0, -0.10, 0], [0, -0.20, 0], [0, -0.32, 0]], 0.060, STRAP);
const stirrup = () => join([tag(tube([[-0.03, 0], [-0.13, -0.14], [-0.145, -0.30], [0.145, -0.30], [0.13, -0.14], [0.03, 0], [-0.03, 0]].map(q => [q[0], q[1], 0]), [0.022, 0.022, 0.034, 0.034, 0.022, 0.022, 0.022], 6, BONE, { ao: 1 }), IRON)]);

exports.build = () => {
	const o = { chest: chest(), belly: belly(), hips: hips(), head: head(), neck: neck(), rein: rein(), stirrup: stirrup() };
	for (const [k, m] of Object.entries({ arm: arm(), forearm: forearm(), hand: hand(), thigh: thigh(), shin: shin(), foot: foot() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};
const limb = long => ({ rings: [[-0.06, 4, 0.10], [-long * 0.95, 4, 0.10]] });
exports.comic = {
	big: 0.5, texel: 0.0030,
	ink: { shut: 0.8, black: 0.54, nicks: 7, mats: { [BRASS]: { shut: 0.35, light: 0.05 }, [IRON]: { shut: 0.4 }, [TOOTH]: { shut: 0.45, folds: 1.2, under: 0, light: 0.12 }, [EYE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true, light: 0.1 }, [STRAP]: { light: -0.02 } } },
	pieces: { chest: { nicks: 12 }, head: { apart: 0.006, long: 0.016, nicks: 4 }, hand_r: { apart: 0.006, long: 0.014, nicks: 4 }, foot_r: { apart: 0.006, long: 0.014, nicks: 3 }, arm_r: limb(L.arm), forearm_r: limb(L.forearm), thigh_r: limb(L.thigh), shin_r: limb(L.shin), neck: { nicks: 0, shut: 0.95 }, rein: { nicks: 0 }, stirrup: { nicks: 0 } },
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['3f1f1c', '8a4a30', 'bd7a4a'], ['1d1416', '3b2a2a', '5d4642'], ['5a3a12', 'c08a2c', 'f0cd6a'], ['24232c', '555660', '8f929c'], ['8d7d55', 'e2d3a2', 'f8efcf'], ['c9c4b2', 'f6f1e2', 'fffdf4', 0.5], ['3a2408', '6a430c', '6a430c', 0.0]],
};
