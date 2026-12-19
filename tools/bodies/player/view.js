//   node tools/bodies/player/view.js <folder>   writes <folder>/view.json (view.sh does it and saves the game's files: assets/models/player/)
// What you see of him through his own eyes: his arms, his hands closed on what they hold, his legs, boots and chest.
// The same parts as the whole body (player.js); only the hands are made anew, finer: they are right in front of you.
// Each part stands at its own joint (0, 0, 0), runs down its -Y, its front is -Z: PlayerBody and BodyArm place them.
process.argv[3] = process.argv[2]; process.argv[2] = 'view';
const B = require('./player.js'), { M, K, add, wire, join } = B, { S, D, V, bag, loft, shell, mesh, shade, clamp } = K;
const { sin, cos, abs, pow, PI, max, min, hypot } = Math, TAU = PI * 2, mix = (a, b, t) => a + (b - a) * t, norm = V.norm, mul = V.mul, sub = V.sub, add3 = (...v) => v.reduce(V.add);
const out = {}, grips = {};
function part(name, make, o = {}) {
	for (const k of Object.keys(M)) M[k].length = 0;
	const more = make() || {}, kinds = {}; for (const k of Object.keys(M)) if (M[k].length) kinds[k] = join(M[k]);
	for (const [k, m] of Object.entries(more)) kinds[k] = m;
	if (o.keep) for (const m of Object.values(kinds)) { const i2 = []; for (let i = 0; i < m.idx.length; i += 3) { const t = [0, 1, 2].map(j => m.P[m.idx[i + j]]); if (t.every(o.keep)) i2.push(...m.idx.slice(i, i + 3)); } m.idx = i2; }
	for (const [k, m] of Object.entries(kinds)) if (!m.idx.length) delete kinds[k]; else if (k !== 'cloth') m.C = m.C.map(c => [c[0] || 0, 1, 0, 0]); else m.C = m.C.map(c => [c[0] || 0, 1, c[2] || 0, 0]);
	shade(Object.values(kinds)); let tris = 0, bad = 0; const js = {};
	for (const [k, m] of Object.entries(kinds)) {   // (only the points it still uses)
		const at = new Map(), P = [], N = [], UV = [], C = [], I = []; for (const i of m.idx) { if (!at.has(i)) { at.set(i, at.size); P.push(...m.P[i]); N.push(...m.N[i]); UV.push(...m.UV[i]); const c = m.C[i]; C.push(c[0], k === 'cloth' ? .45 + .55 * c[1] : max(c[1], .14), c[2], 0); if (![...m.P[i], ...m.N[i]].every(Number.isFinite)) bad++; } I.push(at.get(i)); }
		tris += I.length / 3; const r = (a, n) => a.map(x => +x.toFixed(n)); js[k] = { p: r(P, 5), n: r(N, 4), uv: r(UV, 4), c: r(C, 3), i: I };
	}
	out[name] = js; console.log(name.padEnd(14), 'triangles', tris, Object.keys(js).join(' '), bad ? 'BAD POINTS ' + bad : '');
}
// ================================================================ a hand: from the wrist, fingers -Y, palm -Z, its thumb +X (the left one: mirrored)
// what it holds, cut across (y, z): how far a point is outside it
const round = (y, z, r) => (a, b) => hypot(a - y, b - z) - r;
const block = (y, z, hy, hz, r) => (a, b) => { const u = abs(a - y) - hy + r, v = abs(b - z) - hz + r; return hypot(max(u, 0), max(v, 0)) + min(max(u, v), 0) - r; };
const FINGER = [{ x: .0240, y: -.084, l: [.044, .029, .024], w: .0074 }, { x: .0080, y: -.088, l: [.048, .032, .025], w: .0078 }, { x: -.0080, y: -.086, l: [.045, .030, .025], w: .0075 }, { x: -.0235, y: -.080, l: [.036, .024, .021], w: .0066 }];
function angles(f, i, o) {   // each joint closes until the finger lies on what it holds
	if (o.fixed && o.fixed[i]) return o.fixed[i];
	const r = []; let a = 0, y = f.y, z = .001;
	for (let j = 0; j < 3; j++) {
		const free = t => { for (let k = 1; k <= 8; k++) { const s = f.l[j] * k / 8; if (o.hold(y - cos(t) * s, z - sin(t) * s) < f.w * .92) return false; } return true; };
		let t = a - .35, best = null; for (; t <= a + [1.45, 1.75, 1.10][j]; t += .02) { if (free(t)) best = t; else if (best !== null) break; }
		a = best === null ? a : best; r.push(a); y -= cos(a) * f.l[j]; z -= sin(a) * f.l[j];
	}
	return r;
}
function hand(o, left) {
	const F = { at: p => p, way: p => p }, put = (kind, b, deg = 28) => add(kind, b, deg, F, left), m = p => left ? [-p[0], p[1], p[2]] : p, line = (kind, pts, r, sides = 8, red = .35) => wire(kind, pts.map(m), r, sides, red);
	// a slice across a finger: flat under, a ridge along its back
	const slice = (c, n, w, k, ridge = 1) => [[-1, -.20], [-.80, -.72], [0, -.94], [.80, -.72], [1, -.20], [.82, .62], [.34, .98 * ridge], [-.34, .98 * ridge], [-.82, .62]].map(([x, h]) => add3(c, [x * w * k, 0, 0], mul(n, h * w * k)));
	for (let i = 0; i < 4; i++) {
		const f = FINGER[i], A = angles(f, i, o), core = bag(), plate = bag(); let p = [f.x, f.y, .001], w = f.w; const mids = [add3(p, [0, .018, .0])];
		for (let j = 0; j < 3; j++) {
			const a = A[j], d = [(o.splay || 0) * (1.5 - i) * -.14 * (j < 2 ? 1 : .4), -cos(a), -sin(a)], dn = norm(d), back = [0, -sin(a), cos(a)], l = f.l[j], e = add3(p, mul(dn, l)), at = t => V.lerp(p, e, t);
			loft(core, [slice(at(-.10), back, w, .70), slice(at(.5), back, w, .78), slice(at(1.04), back, w, .66)], { ringRed: [.2, .2, .2] });
			// the armour on it: two plates on the long one, one on the others, the last a blunt claw
			const seg = (t0, t1, k0, k1, tip) => loft(plate, tip ? [slice(at(t0), back, w, k0 * .88), slice(at(t0 + .07), back, w, k0, 1.1), slice(at(mix(t0, t1, .55)), back, w, mix(k0, k1, .45), 1.1), slice(add3(at(t1), mul(back, -w * .25)), back, w, .30), slice(add3(at(t1 + .10), mul(back, -w * .35)), back, w, .05)]
				: [slice(at(t0), back, w, k0 * .88), slice(at(t0 + .06), back, w, k0, 1.14), slice(at(t1 - .06), back, w, k1, 1.08), slice(at(t1), back, w, k1 * .86)], { ringRed: tip ? [.55, .9, .3, .75, 1] : [.6, .95, .35, .8] });
			if (j === 0) { seg(.10, .52, 1.12, 1.06); seg(.56, .88, 1.06, .98); } else if (j === 1) seg(.14, .86, 1.04, .96); else seg(.14, 1.0, 1.0, .82, true);
			if (j) { const b = bag(), r = (q, x) => Array.from({ length: 10 }, (_, k) => { const t = k / 10 * TAU; return [p[0] + x, p[1] + cos(t) * q, p[2] + sin(t) * q]; }); loft(b, [r(w * .52, -w * 1.08), r(w * .66, -w * .98), r(w * .66, w * .98), r(w * .52, w * 1.08)], { ringRed: [.9, .6, .6, .9] }); put('alloy', b, 30); }
			mids.push(add3(p, mul(back, w * .95))); p = e; w *= .93;
		}
		put('dark', core, 50); put('steel', plate, 24);
		// its knuckle: a round joint with a small hood
		const k = bag(), q = (r, x) => Array.from({ length: 12 }, (_, n) => { const t = n / 12 * TAU; return [f.x + x, f.y + cos(t) * r, .001 + sin(t) * r]; }); loft(k, [q(.0060, -.0074), q(.0078, -.0062), q(.0078, .0062), q(.0060, .0074)], { ringRed: [.8, .5, .5, .8] }); put('alloy', k, 30);
		const h = bag(), hd = (y, z, x) => [[-x, y, z - .0035], [x, y, z - .0035], [x * .72, y, z], [-x * .72, y, z]].map(v => add3(v, [f.x, 0, 0])); loft(h, [hd(f.y - .0075, .0072, .0044), hd(f.y - .002, .0118, .0066), hd(f.y + .012, .0122, .0066), hd(f.y + .020, .0098, .0048)], { ringRed: [.9, .9, .5, .7] }); put('steel', h, 20);
		line('alloy', [[f.x * .44, -.014, .0125], [f.x * .70, -.040, .0142], [f.x * .98, f.y + .016, .0118]], .0017, 6, .5);   // its cord over the back of the hand
	}
	// the palm, and the back of the hand: two plates with a light between them
	const sec = (y, w, f, b, s = 0) => [[-w, -f * .6], [-w * .8, -f], [w * .8, -f], [w, -f * .6], [w * 1.02, b * .3], [w * .62, b], [-w * .62, b], [-w * 1.02, b * .3]].map(q => [q[0] + s, y, q[1]]);
	const pl = bag(); loft(pl, [sec(.012, .0130, .010, .010), sec(-.012, .0170, .011, .011), sec(-.040, .0265, .012, .011, .001), sec(-.066, .0300, .012, .010), sec(-.080, .0290, .010, .009)], { ringRed: [.3, .2, .15, .2, .3] }); put('dark', pl, 40);
	for (const g of [1, -1]) { const b = bag(), r = (y, x0, x1, z, t) => [[g * x0, y, z], [g * x1, y, z - .0045], [g * x1, y, z - .0045 - t], [g * x0, y, z - t]]; loft(b, [r(-.010, .0022, .0125, .0122, .004), r(-.016, .0020, .0150, .0150, .005), r(-.046, .0020, .0235, .0160, .005), r(-.066, .0020, .0270, .0140, .005), r(-.071, .0024, .0250, .0122, .004)], { ringRed: [.9, .55, .35, .6, .95] }); put('steel', b, 20); }
	line('ember', [[0, -.013, .0125], [0, -.040, .0140], [0, -.068, .0120]], .0016, 6, 0);
	for (const [y, w] of [[-.0245, .0180], [-.0560, .0265]]) line('dark', [[-w, y, .0085], [-w * .5, y, .0158], [w * .5, y, .0158], [w, y, .0085]], .0012, 6, .5);
	const pad = bag(); loft(pad, [sec(-.050, .0225, .0135, -.008), sec(-.054, .0250, .0150, -.008), sec(-.074, .0255, .0150, -.008), sec(-.078, .0230, .0130, -.008)], { ringRed: [.5, .3, .3, .5] }); put('leather', pad, 30);
	// the thumb: a ball at its root, three parts
	const T = o.thumb, ball = bag(); for (const [a, b, r0, r1] of [[[.008, -.014, -.002], T[0], .0105, .0115], [T[0], V.lerp(T[0], T[1], .35), .0115, .0090]]) { const d = norm(sub(b, a)), s = norm(V.cross(d, [0, 0, 1])), n = V.cross(d, s), c = (p, r) => Array.from({ length: 10 }, (_, k) => { const t = k / 10 * TAU; return add3(p, mul(s, cos(t) * r), mul(n, sin(t) * r)); }); loft(ball, [c(a, r0 * .8), c(V.lerp(a, b, .2), r0), c(V.lerp(a, b, .8), r1), c(b, r1 * .8)], { ringRed: [.2, .3, .3, .4] }); } put('dark', ball, 50);
	for (let j = 0; j < 3; j++) {
		const p = T[j], e = T[j + 1], d = norm(sub(e, p)), w = [.0092, .0086, .0080][j], away = norm(sub(o.thumbBack || [.6, .2, .6], mul(d, V.dot(o.thumbBack || [.6, .2, .6], d)))), x = norm(V.cross(d, away)), at = t => V.lerp(p, e, t), sl = (t, k, r = 1) => [[-1, -.20], [-.80, -.72], [0, -.94], [.80, -.72], [1, -.20], [.82, .62], [.34, .98 * r], [-.34, .98 * r], [-.82, .62]].map(([a, h]) => add3(at(t), mul(x, a * w * k), mul(away, h * w * k))), c = bag(), b = bag();
		loft(c, [sl(-.08, .72), sl(.5, .80), sl(1.04, .68)], { ringRed: [.2, .2, .2] }); put('dark', c, 50);
		loft(b, j === 2 ? [sl(.12, .90), sl(.20, 1.02, 1.1), sl(.60, .92, 1.1), sl(1.0, .40), sl(1.10, .06)] : [sl(.12, .94), sl(.19, 1.08, 1.14), sl(.80, 1.0, 1.08), sl(.88, .86)], { ringRed: j === 2 ? [.55, .9, .3, .75, 1] : [.6, .95, .35, .8] }); put('steel', b, 24);
		if (j) { const k = bag(), r = (q, s) => Array.from({ length: 10 }, (_, n) => { const t = n / 10 * TAU; return add3(p, mul(x, s), mul(d, cos(t) * q), mul(away, sin(t) * q)); }); loft(k, [r(w * .52, -w * 1.1), r(w * .68, -w), r(w * .68, w), r(w * .52, w * 1.1)], { ringRed: [.9, .6, .6, .9] }); put('alloy', k, 30); }
	}
	// the wrist: a ring, a lit line round it, four cords into the arm
	const ring = (q, y) => Array.from({ length: 18 }, (_, k) => { const t = k / 18 * TAU; return [sin(t) * q * 1.06, y, cos(t) * q * .86]; }), wr = bag(), bl = bag(); loft(wr, [ring(.0155, -.004), ring(.0190, -.001), ring(.0195, .007), ring(.0165, .010)], { ringRed: [.8, .6, .5, .8] }); put('alloy', wr, 30); loft(bl, [ring(.0120, .006), ring(.0145, .014), ring(.0150, .024), ring(.0120, .034)], { ringRed: [.2, .2, .2, .2] }); put('dark', bl, 60);
	line('ember', ring(.0200, .0030).concat([ring(.0200, .0030)[0]]), .0011, 5, 0);
}
const HANDS = {   // how each holds (its Grip: the middle of what it holds)
	round: { hold: round(-.076, -.0280, .0142), grip: [0, -.076, -.0280], thumb: [[.0205, -.024, -.006], [.0370, -.051, -.022], [.0290, -.079, -.046], [.0060, -.093, -.055]], thumbBack: [.6, .1, -.5] },
	gun: { hold: block(-.076, -.0350, .0290, .0225, .006), grip: [0, -.076, -.0350], thumb: [[.0190, -.020, -.006], [.0360, -.027, -.037], [.0350, -.050, -.0665], [.0310, -.086, -.0700]], thumbBack: [.5, .5, -.6], fixed: [[.10, .95, 1.75]] },
	fist: { hold: () => 1, grip: [0, -.060, -.020], thumb: [[.0205, -.026, -.006], [.0385, -.050, -.026], [.0310, -.076, -.0555], [.0030, -.084, -.0640]], thumbBack: [.5, -.2, -.7], fixed: [0, 1, 2, 3].map(i => [1.42 - .03 * i, 3.02 - .02 * i, 4.05]) },
	claw: { hold: round(-.092, -.0500, .0330), grip: [0, -.092, -.0500], thumb: [[.0205, -.022, -.010], [.0430, -.042, -.036], [.0440, -.070, -.0640], [.0260, -.088, -.0830]], thumbBack: [.8, .5, -.2], splay: 1 },
};
for (const [n, sides] of [['round', 'rl'], ['gun', 'r'], ['fist', 'l'], ['claw', 'l']]) for (const s of sides) { part('hand_' + n + '_' + s, () => hand(HANDS[n], s === 'l')); grips['hand_' + n + '_' + s] = HANDS[n].grip; }
// ================================================================ the arms, the legs, the boots: his own
const o = [0, 0, 0], front = [0, 0, -1], X = [1, 0, 0];
part('upper_arm', () => B.upperArm(o, [0, -.300, 0], front));
for (const s of 'rl') part('forearm_' + s, () => B.foreArm(o, [0, -.310, 0], front, X, s === 'r'));
part('thigh', () => {
	B.thigh(o, [0, -.455, 0], X);
	// plates down its front, like the ones on his ribs, a lit line between them: from above it's the first thing you see
	const R = y => mix(.0600, .0300, clamp((-y - .05) / .36, 0, 1) ** 1.15);
	for (let i = 0; i < 6; i++) for (const q of [1, -1]) { const b = bag(), y0 = -.045 - i * .054; shell(b, (u, t) => { const a = q * mix(.13, 1.25 - i * .05, u), y = y0 + .034 * u - t * (.050 - .006 * u), r = R(y) + .006 + .007 * t; return [sin(a) * r, y, -cos(a) * r]; }, 8, 2, .0032, { bevel: .0024, red: .42 }); add(i % 2 ? 'steel' : 'armour', b, 26); }
	for (let i = 0; i < 6; i++) { const b = bag(), y = -.066 - i * .054, r = (s, o2) => [[-.0060, .019], [.0060, .019], [.0072, 0], [.0060, -.019], [-.0060, -.019], [-.0072, 0]].map(([x, h]) => [x * s, y + h * s, -(R(y + h * s) + .0075 + o2)]); loft(b, [r(1, 0), r(1, .004), r(.7, .006)], { ringRed: [.2, .6, .6] }); add('alloy', b, 15); }
	wire('ember', Array.from({ length: 16 }, (_, i) => { const y = -.040 - i * .0205; return [0, y, -(R(y) + .0095)]; }), .0021, 6, 0);
	const s = []; s.push(S.muscle([0, 0, 0], null, [0, -.410, 0], .062, .054, .028, S.MEAT, { k: .025 })); return { suit: D.paint(S.skin(s, .010), () => [.1, 1, 0, 0]) }; });
part('shin', () => B.shin(o, [0, -.490, 0], front, X));
for (const s of 'rl') part('boot_' + s, () => B.boot(o, [0, 1, 0], [0, 0, -1], s === 'r' ? 1 : -1));
part('chest', () => { B.torso(); const b = bag(), r = (k, y) => Array.from({ length: 28 }, (_, i) => { const a = i / 28 * TAU; return [sin(a) * .112 * k, y, -cos(a) * .094 * k]; }); loft(b, [r(1, 1.325), r(1, 1.335), r(.7, 1.356), r(.2, 1.366)], { ringRed: [.1, .1, .1, .1] }); add('vest', b, 80); return { suit: B.flesh() }; }, { keep: p => p[1] > .93 && p[1] < 1.37 });   // (up to his ribs, closed on top: higher up he would fill your view)
require('fs').writeFileSync((process.argv[3] || '.') + '/view.json', JSON.stringify({ parts: out, grips }));
