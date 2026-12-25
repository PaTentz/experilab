// Heartthrob: a ribcage on two leg bones, a stub of spine on top, a big heart between its ribs. No head, no arms. Its pieces; metres; it looks along -Z, up is Y.
// Everything hangs on the middle of its hips (HIPS over the floor): each half of the ribs on its own line of the spine (they open like two doors), each leg on its hip.
//   bash tools/comic/make.sh heartthrob
const { V, BONE, muscle, ball, tube, both, join, tag, skin, clamp } = require('../comic/kit.js');
const PALE = 0, HEART = 1, PIPE = 2, MARROW = 3, BLACK = 4;
const HIPS = 0.86, HIP = [0.155, -0.03, 0.02], DOOR = [0.07, 0, 0.34], HEART_AT = [0.0, 0.50, -0.03];
const h1 = (i, s) => { const x = Math.sin(i * 127.1 + s * 311.7) * 43758.5453; return x - Math.floor(x); };

// Its ribs, from the lowest up: [how high it leaves the spine, half as wide, half as deep, how thick, where its end is (x), how far that end curls up]
const RIBS = [[0.21, 0.42, 0.33, 0.054, 0.185, 0.045], [0.44, 0.55, 0.41, 0.060, 0.050, 0.0], [0.69, 0.565, 0.42, 0.060, 0.046, 0.012], [0.92, 0.42, 0.33, 0.055, 0.050, 0.03]];
const ROUND = 12, SIDES = 7;
// One rib of the right half: from the spine, round the side, to the front. `to`: how far round it goes (1 = to the middle in front).
function rib([y, w, d, r, end, curl], n, to = 1) {
	const pts = [], rad = [], last = Math.PI - Math.asin(clamp(end / w, 0, 1));
	for (let i = 0; i <= ROUND; i++) {
		const t = i / ROUND * to, a = 0.16 + (last - 0.16) * t, s = Math.sin(a), c = Math.cos(a), low = Math.sin(Math.PI * Math.min(t * 1.15, 1));
		pts.push([w * Math.sign(s) * Math.pow(Math.abs(s), 0.94), y - 0.110 * low + 0.018 * (h1(i, n) - 0.5) + curl * Math.pow(t, 5) - 0.035 * t, 0.02 + d * Math.sign(c) * Math.pow(Math.abs(c), 0.94)]);
		rad.push(r * (0.86 + 0.26 * Math.pow(Math.abs(t - 0.42) / 0.58, 2) + 0.07 * (h1(i, n + 7) - 0.5)));
	}
	return { pts, rad };
}
// The inside of the cage gets no light: it's drawn black, so the heart stands out between the ribs.
const shaded = m => { m.C = m.C.map((c, i) => { const p = m.P[i], n = m.N[i], l = Math.hypot(p[0], p[2]) || 1; return [c[0], n[0] * -p[0] / l + n[2] * -p[2] / l > 0.42 ? 0.05 : c[1], c[2], c[3]]; }); return m; };
const oval = (pts, rad, id) => tag(tube(pts, rad, SIDES, BONE, { ao: 1, flat: 1.22 }), id);
// Its end: rounded off, or broken off with the marrow showing and two long splinters.
function ends({ pts, rad }, broken) {
	const n = pts.length - 1, way = V.norm(V.sub(pts[n], pts[n - 1])), r = rad[n];
	if (!broken) return [oval([...pts, V.add(pts[n], V.mul(way, r * 0.55)), V.add(pts[n], V.mul(way, r * 0.92))], [...rad, r * 0.80, 0.004], PALE)];
	return [oval(pts, rad, PALE), oval([pts[n], V.add(pts[n], V.mul(way, -0.02))], [r * 0.99, 0.002], MARROW),
		...[[[0.2, 1, 0], 0.62, 0.15], [[0.5, -0.9, 0], 0.55, 0.09], [[-1, 0.1, 0], 0.5, 0.06]].map(([o, k, long]) => { const c = V.add(pts[n], V.mul(V.norm(o), r * k)); return tag(tube([V.add(c, V.mul(way, -0.05)), V.add(c, V.mul(way, 0.01)), V.add(c, V.mul(way, long))], [r * 0.50, r * 0.48, 0.002], 5, BONE, { ao: 1 }), PALE); })];
}
function cage(broken) {
	const m = RIBS.flatMap((of, n) => ends(rib(of, n + (broken ? 20 : 0), n === broken ? 0.70 : 1), n === broken));
	const bar = RIBS.map(of => rib(of, 0).pts[0]);   // (a knobbly bar beside the spine holds the four of them together)
	m.push(tag(tube([V.add(bar[0], [0.01, -0.05, 0]), ...bar.map(p => V.add(p, [0.012, 0, 0.0])), V.add(bar[3], [0.01, 0.05, 0])], [0.012, 0.046, 0.044, 0.044, 0.046, 0.010], 6, BONE, { ao: 1, up: [0, 0, 1] }), PALE));
	const all = shaded(join(m)); all.P = all.P.map(p => V.sub(p, DOOR)); return all;
}
const flip = m => ({ ...m, P: m.P.map(p => [-p[0], p[1], p[2]]), N: m.N.map(p => [-p[0], p[1], p[2]]), idx: m.idx.map((x, i, a) => i % 3 === 1 ? a[i + 1] : i % 3 === 2 ? a[i - 1] : x) });

// The spine: from its hips up its back, over the top of the cage and out of it, a stub that leans to one side.
const LINE = [[0, 0.02, 0.05], [0, 0.12, 0.17], [0, 0.26, 0.28], [0, 0.42, 0.335], [0, 0.58, 0.350], [0, 0.74, 0.330], [0, 0.89, 0.265], [0.004, 1.015, 0.165], [0.018, 1.125, 0.095], [0.040, 1.235, 0.060]];
function spine() {
	const pts = [], rad = [], light = [], m = [];
	LINE.forEach((p, i) => {
		const q = LINE[i + 1]; if (!q) return; const big = i > 6 ? 0.074 : 0.068;
		for (const [t, r, l] of [[0.0, 0.62, 0.05], [0.16, 0.98, 1], [0.5, 0.84, 1], [0.84, 0.98, 1]]) { pts.push(V.lerp(p, q, t)); rad.push(big * r); light.push(l); }
		const way = V.norm(V.sub(q, p)), back = V.norm(V.cross(way, [1, 0, 0])), c = V.lerp(p, q, 0.5), out = back[2] > 0 ? back : V.mul(back, -1);
		if (i < 8) m.push(tag(tube([V.add(c, V.mul(out, 0.03)), V.add(c, V.add(V.mul(out, 0.115), V.mul(way, -0.030))), V.add(c, V.add(V.mul(out, 0.165), V.mul(way, -0.060)))], [0.040, 0.030, 0.006], 5, BONE, { ao: 1, up: way }), PALE));
	});
	const top = LINE[LINE.length - 1], way = V.norm(V.sub(top, LINE[LINE.length - 2])); pts.push(top, V.add(top, V.mul(way, 0.030)), V.add(top, V.mul(way, 0.044))); rad.push(0.080, 0.060, 0.004); light.push(1, 1, 1);
	const row = 8, bone = tag(tube(pts, rad, row - 1, BONE, { ao: 1, up: [1, 0, 0] }), PALE); bone.C = bone.C.map((c, i) => [c[0], light[Math.floor(i / row)], c[2], c[3]]);
	return join([bone, ...m]);
}
// Its hips turn with its legs, not with its cage.
const hips = () => skin([ball([0, 0.0, 0.03], 0.070), muscle([0.03, 0.0, 0.03], [0.10, -0.015, 0.015], HIP, 0.052, 0.050, 0.066), muscle([0.06, 0.02, 0.05], [0.16, 0.055, 0.05], [0.235, 0.125, 0.07], 0.042, 0.046, 0.034)], 0.040, { mirror: true, id: PALE });
// One leg in one piece, bent at the knee: a knob in the hip, two at the knee, a long foot with three toes. It hangs on its hip.
const leg = () => skin([
	ball([0, 0, 0], 0.062), muscle([0, 0, 0], [0.032, -0.18, -0.055], [0.022, -0.370, -0.105], 0.053, 0.050, 0.054), ball([-0.010, -0.385, -0.112], 0.050), ball([0.056, -0.385, -0.104], 0.050),
	muscle([0.022, -0.420, -0.095], [0.026, -0.60, -0.02], [0.010, -0.745, 0.050], 0.055, 0.046, 0.045), ball([0.010, -0.765, 0.062], 0.050), muscle([0.010, -0.775, 0.06], [0.014, -0.765, -0.02], [0.018, -0.790, -0.10], 0.046, 0.042, 0.036),
	...[-0.062, 0.018, 0.092].map((x, i) => muscle([0.016, -0.780, -0.05], null, [x, -0.797, -0.205 + 0.03 * Math.abs(i - 1)], 0.032, 0.032, 0.033, BONE, { k: 0.018 }))], 0.036, { id: PALE });
// Its heart, on its own middle: two halves that run to one point, an ear on each, and the two big pipes it was torn off by.
function heart() {
	const meat = skin([muscle([0.082, 0.070, 0.0], [0.080, -0.03, -0.01], [-0.045, -0.250, -0.035], 0.120, 0.150, 0.040), muscle([-0.085, 0.065, -0.015], [-0.098, -0.04, -0.03], [-0.050, -0.235, -0.04], 0.108, 0.125, 0.045),
		ball([0.158, 0.145, -0.030], 0.062), ball([-0.155, 0.135, -0.040], 0.058)], 0.042, { id: HEART, swell: p => clamp(1.15 - Math.max(0, -p[1] - 0.10) * 2.2, 0.55, 1.15) });
	const pipe = (pts, r) => { const n = pts.length - 1, m = [tag(tube([...pts, V.lerp(pts[n], pts[n - 1], 0.02)], [...pts.map((_, i) => r * (i === n ? 1.14 : i === n - 1 ? 0.96 : 1)), r * 0.70], 8, BONE, { ao: 1, up: [0, 0, 1] }), PIPE),
		tag(tube([pts[n], V.lerp(pts[n], pts[n - 1], 0.40)], [r * 0.74, 0.004], 8, BONE, { ao: 1, up: [0, 0, 1] }), BLACK)]; m.forEach(x => x.C = x.C.map(c => [0.45, c[1], c[2], c[3]])); return m; };
	return join([meat, ...pipe([[0.030, 0.10, 0.02], [0.045, 0.215, 0.015], [0.085, 0.300, 0.0], [0.105, 0.372, -0.010]], 0.060), ...pipe([[-0.035, 0.09, 0.0], [-0.052, 0.195, -0.010], [-0.112, 0.265, -0.020], [-0.165, 0.305, -0.030]], 0.047)]);
}
// Its bones take all of the shader's swelling: far off they're drawn thicker (HeartthrobRig, Far Off), or their outlines would leave nothing of them.
const bones = m => { m.C = m.C.map(c => [1, c[1], c[2], c[3]]); return m; };
exports.build = () => ({ ribs_r: bones(cage(-1)), ribs_l: bones(flip(cage(2))), spine: bones(spine()), hips: bones(hips()), leg_r: bones(leg()), leg_l: { mirrored: 'leg_r' }, heart: heart() });
Object.assign(exports, { HIPS, HIP, DOOR, HEART_AT });

// ---------------------------------------------------------------- its drawing
const BIG = 0.5;
const each = (q, fn) => { for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const a = q.I[q.own[i]]; fn(i, Math.round(q.C[a * 4 + 3] * 10), [q.X[i * 3] / BIG, q.X[i * 3 + 1] / BIG, q.X[i * 3 + 2] / BIG], [q.N[a * 3], q.N[a * 3 + 1], q.N[a * 3 + 2]]); } };
// Cracks in its ribs: [which rib, how far round it, how long, which way it runs on]. A few thick strokes that run out thin.
const cracks = list => (q, S, T) => {
	for (const [n, at, long, way] of list) {
		const { pts, rad } = rib(RIBS[n], n), i = Math.round(at * ROUND), c = pts[i], out = V.norm([c[0], 0.5, c[2] - 0.02]), on = V.norm(V.sub(pts[i + 1], pts[i])), p = V.sub(V.add(c, V.mul(out, rad[i] * 1.1)), DOOR);
		q.run(V.mul(p, BIG), out, V.add(V.mul(on, way[0]), [0, way[1], 0]), long * BIG, 0.0105 * BIG, { bend: 0.7, shape: k => Math.pow(1 - k, 0.7) });
		q.run(V.mul(V.add(p, V.mul(on, 0.03 * way[0])), BIG), out, V.add(V.mul(on, way[0] * 0.3), [0, -way[1], 0]), long * 0.45 * BIG, 0.007 * BIG, { bend: 0.4, shape: k => Math.pow(1 - k, 0.7) });
	}
};
// The veins on its heart, thick brush lines over its front (and its back): out of the cleft, down, with branches.
const VEINS = [[[[0.012, 0.150], [0.030, 0.075], [-0.006, 0.000], [0.016, -0.085], [-0.022, -0.165], [-0.040, -0.215]], 0.0150], [[[0.000, 0.005], [0.052, -0.035], [0.106, -0.022], [0.150, -0.060]], 0.0110], [[[0.012, -0.075], [-0.038, -0.078], [-0.080, -0.042], [-0.125, -0.050]], 0.0100], [[[0.062, -0.036], [0.082, -0.090]], 0.0075]];
const veins = (q, S, T) => each(q, (i, id, p) => {
	if (id !== HEART) return; const x = p[2] < -0.02 ? p[0] : -p[0] * 0.9 + 0.01;
	for (const [line, wide] of VEINS) for (let k = 0; k + 1 < line.length; k++) {
		const a = line[k], b = line[k + 1], d = [b[0] - a[0], b[1] - a[1]], u = T.clamp(((x - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1]), 0, 1), along = (k + u) / (line.length - 1);
		const v = (wide * Math.pow(1 - along, 0.65) + 0.002 * (T.noise(p[0] * 40, p[1] * 40, 3) - 0.5) - Math.hypot(x - a[0] - d[0] * u, p[1] - a[1] - d[1] * u)) * BIG; if (v > q.ink[i]) q.ink[i] = v;
	}
});
// flat tones: 0 = its dark paint, 0.5 = its own, 1 = where it catches light
const boneTone = (p, n, s, T) => { const big = T.noise(p[0] * 6 + 3, p[1] * 6, p[2] * 6) - 0.5, up = n[1] + 0.35 * big; return up > 0.62 ? 0.9 : up < -0.30 ? 0.1 : 0.5; };
const heartTone = (p, n, s, T) => {
	const big = T.noise(p[0] * 7, p[1] * 7, p[2] * 7) - 0.5, lit = n[0] * 0.42 + n[1] * 0.55 - n[2] * 0.42 + 0.22 * big;
	return lit > 0.74 ? 0.95 : p[0] * -0.9 - p[1] * 0.55 + 0.05 * big > 0.075 || lit < -0.42 ? 0.1 : 0.5;
};
const bone = o => ({ nicks: 0, apart: 0.013, long: 0.030, shut: 0.95, folds: 0.7, forms: 0.4, under: 0.12, mats: { [PALE]: { tone: boneTone }, [MARROW]: { shut: 0.2, folds: 0, forms: 0, tone: () => 0.5 } }, ...o });
exports.comic = {
	big: BIG, texel: 0.0030, ink: { shut: 0.7, black: 0.50 },
	pieces: { ribs_r: bone({ hand: cracks([[1, 0.50, 0.17, [1, -0.25]], [2, 0.30, 0.13, [-1, -0.4]], [3, 0.62, 0.10, [1, -0.5]]]) }), ribs_l: bone(), spine: bone(), hips: bone(), leg_r: bone(),
		heart: { nicks: 0, apart: 0.013, long: 0.03, hand: veins, mats: { [HEART]: { shut: 0.4, folds: 0.7, forms: 0.4, tone: heartTone }, [PIPE]: { shut: 0.3, folds: 0.3, forms: 0.2, tone: (p, n) => n[0] * 0.6 + n[1] * 0.3 - n[2] * 0.5 > 0.55 ? 0.95 : n[0] < -0.55 ? 0.1 : 0.5 }, [BLACK]: { plain: true, tone: () => 0.1 } } } },
	//        its dark places, its own colour, where it catches light
	paints: [['a08f72', 'e9dfc4', 'fffbec'], ['55209a', '8b43da', 'c9a0f6'], ['5a2296', '9a58dd', 'd3b0f8'], ['1c0a20', '3a1234', '5b2350'], ['07040a', '0d0714', '1a1024']],
};
