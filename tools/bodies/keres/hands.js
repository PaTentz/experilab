// Keres's hands: strong black gloves under sharp plates, the fingers set close together. From the wrist: fingers -Y, palm -Z, thumb +X (the left ones are mirrored). Where the fingers close is given by what they hold,
// cut across (y, z): how far a point is outside it. Her hands are drawn BIG times as large as they are here (Hand Size), what they hold isn't: so here it's that much smaller, against the same palm. (Made for a Hand Size of 1.7. It is 1.5 now: her fingers lie 2 mm into the handle, which doesn't show.)
// The middle of what each one holds is its "Grip" in scenes/third_person/keres.tscn: keep the two alike.
const K = require('./kit.js'), { hood, solid } = require('./arms.js'), { V, part, abs, sin, cos, PI, TAU, max, min, hypot, add3, mul, sub, norm, SKIN, PLATE, PALE } = K;
const round = (y, z, r) => (a, b) => hypot(a - y, b - z) - r;
const block = (y, z, hy, hz, r) => (a, b) => { const u = abs(a - y) - hy + r, v = abs(b - z) - hz + r; return hypot(max(u, 0), max(v, 0)) + min(max(u, v), 0) - r; };
const BIG = 1.7, real = v => v / BIG;
const FINGERS = [{ x: .0225, y: -.083, l: [.045, .030, .025], w: .0064 }, { x: .0076, y: -.088, l: [.049, .033, .026], w: .0067 }, { x: -.0072, y: -.086, l: [.046, .031, .026], w: .0064 }, { x: -.0215, y: -.079, l: [.037, .025, .022], w: .0057 }];
const PALM = .0150;   // (how far under the middle of the hand her palm is, for a fist)
const LINE = .0009, BESIDE = .0073;   // (how wide half the ink between two fingers is, and how far that is from the middle of each)
const THICK = 1.25;   // (how much thicker a finger is drawn than the `w` it closes with: outward only, so the side that lies on a weapon stays where it is)
function closes(f, i, o) {   // each joint closes until the finger lies on what it holds
	if (o.fixed && o.fixed[i]) return o.fixed[i];
	const r = []; let a = 0, y = f.y, z = .001;
	for (let j = 0; j < 3; j++) {
		const free = t => { for (let k = 1; k <= 8; k++) { const s = f.l[j] * k / 8; if (o.hold(y - cos(t) * s, z - sin(t) * s) < f.w * .95) return false; } return true; };
		let best = null; for (let t = a - .35; t <= a + [1.45, 1.75, 1.10][j]; t += .02) if (free(t)) best = t; else if (best !== null) break;
		a = best === null ? a : best; r.push(a); y -= cos(a) * f.l[j]; z -= sin(a) * f.l[j];
	}
	return r;
}
function hand(o) {
	const list = [], M = ['chest', 'chest', () => 0], put = (rings, mat, deg, more = {}) => list.push(part(solid(rings), mat, { deg, moves: M, ...(mat === SKIN ? { tone: (p, n, t) => min(t, .60), shut: .2, folds: .4, forms: .4 } : { shut: .3, folds: 0, forms: 0 }), ...more }));   // (no bright streaks on the glove; no ink by itself on parts this small: it came as black dots)
	const plate = (outline, point, ridge, under, more) => list.push({ ...hood(outline, point, ridge, under, { at: (x, y, z) => [x, y, z], fold: 1, glint: 0, ...more }), moves: M, ...more?.part });
	const cut = (c, x, n, w, h, flat = .75) => [[1, -.1], [.62, -flat], [-.62, -flat], [-1, -.1], [-.55, h * .62], [0, h], [.55, h * .62]].map(([a, b]) => add3(c, mul(x, a * w), mul(n, b * w)));   // a finger across: flat under, a fold along its back
	const bone = (p, e, x, n, w, last, beside = 1) => {   // a finger from joint to joint: the glove, and over its back a plate that runs out over the next one. beside: how far (m) the finger next to it is, half of it
		const at = t => V.lerp(p, e, t), long = V.len(sub(e, p)), way = norm(sub(e, p));
		const rim = last ? [[.02, 1.02], [.12, 1.14], [.62, .92], [1.02, .46], [1.20, .07]] : [[.04, 1.06], [.14, 1.18], [.78, 1.0], [1.02, .30]];   // (how wide the plate is along it, as cut below)
		const wide = t => { let i = 1; while (i < rim.length - 1 && t > rim[i][0]) i++; const [a, b] = [rim[i - 1], rim[i]]; return w * (a[1] + (b[1] - a[1]) * max(0, min(1, (t - a[0]) / (b[0] - a[0])))); };
		const ink = q => { const d = sub(q, p), along = V.dot(d, way); return abs(V.dot(sub(d, mul(way, along)), x)) - min(wide(along / long), beside) + LINE; };   // (a line down both its sides: right before your eyes they'd be one black mitten)
		put([cut(at(-.12), x, n, w * .84, .85), cut(at(.5), x, n, w * .88, .85), cut(at(1.06), x, n, w * .78, .85)], SKIN, 60);
		put(last ? [cut(at(.02), x, n, w * 1.02, 1.05), cut(at(.12), x, n, w * 1.14, 1.35), cut(at(.62), x, n, w * .92, 1.2), cut(add3(at(1.02), mul(n, -w * .22)), x, n, w * .46, 1.0), cut(add3(at(1.20), mul(n, -w * .42)), x, n, w * .07, 1.0)]
			: [cut(at(.04), x, n, w * 1.06, 1.2, .1), cut(at(.14), x, n, w * 1.18, 1.36, .1), cut(at(.78), x, n, w * 1.0, 1.2, .1), cut(at(1.02), x, n, w * .30, 2.6, .1)], PLATE, 16, { ink });
	};
	for (let i = 0; i < 4; i++) {
		const f = FINGERS[i], A = closes(f, i, o); let p = [f.x, f.y, .001], w = f.w;
		for (let j = 0; j < 3; j++) { const a = A[j], d = norm([(o.splay || 0) * (1.5 - i) * -.14 * (j < 2 ? 1 : .4), -cos(a), -sin(a)]), e = add3(p, mul(d, f.l[j])); const n = [0, -sin(a), cos(a)], off = mul(n, w * (THICK - 1) * .75); bone(add3(p, off), add3(e, off), [1, 0, 0], n, w * THICK, j === 2, BESIDE); p = e; w *= .94; }
	}
	const sec = (y, w, f, b, s = 0) => [[-w, -f * .4], [-w * .7, -f], [w * .7, -f], [w, -f * .4], [w * .96, b * .4], [w * .5, b], [-w * .5, b], [-w * .96, b * .4]].map(q => [q[0] + s, y, q[1]]);
	put([sec(.010, .0110, .0085, .0080), sec(-.012, .0160, .0115, .0100), sec(-.036, .0235, .0130, .0095, .0012), sec(-.064, .0272, .0120, .0088), sec(-.082, .0262, .0095, .0078), sec(-.088, .0235, .0060, .0050)], SKIN, 45);
	// the back of her hand: a black plate folded along the middle, a pale one that lies on it (seen from behind, it says where her hands are), and one over her knuckles, stepped as they are
	plate([[.001, .012, .0100], [.0165, -.006, .0070], [.0285, -.046, .0045], [.0278, -.068, .0050], [.0030, -.080, .0120], [-.0268, -.064, .0050], [-.0275, -.046, .0045], [-.0155, -.006, .0070]], 4, [[.001, -.008, .0150], [.002, -.045, .0172], [.003, -.068, .0155]], [[0, -.010, .002], [0, -.070, .002]]);
	const edge = [[.001, .002, .0148], [.0105, -.018, .0132], [.0185, -.046, .0112], [.0168, -.061, .0112], [.0028, -.0725, .0150], [-.0152, -.058, .0112], [-.0172, -.044, .0112], [-.0090, -.016, .0132]];
	const toEdge = p => min(...edge.map((a, j) => { const d = sub(edge[(j + 1) % edge.length], a), t = max(0, min(1, V.dot(sub(p, a), d) / V.dot(d, d))); return V.len(sub(p, add3(a, mul(d, t)))); }));
	plate(edge, 4, [[.0012, -.016, .0184], [.002, -.044, .0204], [.0026, -.060, .0186]], [[0, -.020, .006], [0, -.060, .006]], { mat: PALE, part: { lines: [], tone: (p, n) => n[0] > 0 ? .60 : .34, ink: p => .0010 - toEdge(p) } });
	put([...FINGERS].reverse().flatMap(({ x, y, w }) => [-1, 0, 1].map(k => { const q = x + k * .0072, m = k ? 0 : 1, z = (w - .0057) * 2.4 + m * .0022; return [[q, y + .021, .0070 + z], [q, y + .003, .0122 + z], [q, y - .0080 - m * .0050, .0086 + z - m * .001], [q, y - .0090, .0040], [q, y + .016, .0010]]; })), PLATE, 14, { ink: p => min(...FINGERS.map(f => abs(p[0] - f.x))) - BESIDE + LINE });
	const T = o.thumb, out = o.thumbBack || [.6, .2, .6], r0 = [.006, -.012, -.002];
	{ const d = norm(sub(T[1], r0)), x = norm(V.cross(d, out)), n = V.cross(x, d); put([cut(r0, x, n, .0105, .9), cut(V.lerp(r0, T[0], .7), x, n, .0112, .9), cut(V.lerp(T[0], T[1], .4), x, n, .0088, .9)], SKIN, 50); }
	for (let j = 0; j < 3; j++) { const d = norm(sub(T[j + 1], T[j])), n = norm(sub(out, mul(d, V.dot(out, d)))), x = norm(V.cross(d, n)); bone(T[j], T[j + 1], x, n, [.0092, .0087, .0080][j], j === 2); }
	put(Array.from({ length: 9 }, (_, k) => { const t = (k + .25) / 8.5 * PI, r = sin(t) * .0178; return Array.from({ length: 14 }, (_, j) => { const q = j / 14 * TAU; return [sin(q) * r, -cos(t) * .0178, cos(q) * r]; }); }), SKIN, 60);   // (the wrist: a round joint, so it's whole however it's bent)
	return list;
}
const HANDS = {
	round: { hold: round(-.080, -.0222, real(.0142)), thumb: [[.0205, -.024, -.006], [.0370, -.053, -.018], [.0300, -.083, -.0370], [.0070, -.100, -.0440]], thumbBack: [.6, .1, -.5] },   // the sword, the hook launcher
	gun: { hold: block(-.080, -.0257, real(.0290), real(.0225), .004), thumb: [[.0190, -.020, -.006], [.0360, -.033, -.026], [.0350, -.060, -.0460], [.0310, -.093, -.0510]], thumbBack: [.5, .5, -.6], fixed: [[.10, .95, 1.75]] },
	wide: { hold: round(-.076, -.0280, .0142), thumb: [[.0205, -.024, -.006], [.0370, -.051, -.022], [.0290, -.079, -.046], [.0060, -.093, -.055]], thumbBack: [.6, .1, -.5] },   // under the front of a gun (the left one)
	fist: { hold: () => 1, thumb: [[.0205, -.026, -.006], [.0385, -.050, -.026], [.0310, -.074, -.0530], [.0030, -.082, -.0610]], thumbBack: [.5, -.2, -.7], fixed: FINGERS.map((f, i) => { const a = 1.54 - .03 * i, b = 3.24 - .02 * i; return [a, b, PI + Math.asin(max(0, min(.995, (.001 - sin(a) * f.l[0] - sin(b) * f.l[1] + PALM) / (-1.2 * f.l[2]))))]; }) },   // shut: the fingertips press into the palm
	claw: { hold: round(-.088, -.0370, .0175), thumb: [[.0205, -.022, -.005], [.0430, -.040, -.009], [.0480, -.068, -.0130], [.0390, -.092, -.0210]], thumbBack: [.6, .2, .7], splay: .5 },   // a heart she tears out (small in her hand; the thumb lies along the side above it, so you see it)
	open: { hold: () => 1, thumb: [[.0205, -.022, -.008], [.0440, -.042, -.020], [.0560, -.067, -.034], [.0590, -.090, -.046]], thumbBack: [.8, .5, -.2], fixed: [0, 1, 2, 3].map(i => [.30 + .07 * i, .72 + .10 * i, 1.10 + .12 * i]), splay: .8 },
};
exports.build = () => Object.fromEntries(Object.entries(HANDS).map(([n, o]) => ['hand_' + n + '_r', hand(o)]));
