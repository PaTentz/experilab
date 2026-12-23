//   node tools/bodies/player/player.js <hunt|run|ready> <folder>   writes <folder>/<pose>.json (look.sh does it and takes pictures)
// The player's body: long, very thin, leaning into it; everything on him sharp and swept back by his own speed.
const K = require('./kit.js'), { S, D, V, clamp, bag, put, mesh, loft, shell, sheet, horn, frame, placed, table, shade } = K;
const { muscle, skin, tube, MEAT } = S, { solid, noise } = D;
const { sin, cos, abs, pow, PI, max, min, sign } = Math, TAU = PI * 2, mix = (a, b, t) => a + (b - a) * t;
const POSE = process.argv[2] || 'hunt';
const join = list => { const o = { P: [], N: [], UV: [], C: [], idx: [] }; for (const m of list) { const b = o.P.length; for (const k of ['P', 'N', 'UV', 'C']) for (const x of m[k]) o[k].push(x); for (const i of m.idx) o.idx.push(i + b); } return o; };
const add3 = (...v) => v.reduce(V.add), norm = V.norm, mul = V.mul, sub = V.sub;
// ================================================================ how he stands (metres; forward -Z, his right +X)
const P = {
	hunt: {
		spine: [[0, 1.0, .02], [0, 1.30, -.01], [.01, 1.565, -.185]], yaw: [-.05, .22], look: [.50, -.16],
		ankR: [.25, .665, -.36], poleR: [.35, .5, -1], toeR: [.25, .02, -1], ankL: [-.25, .1225, .16], poleL: [-.35, 0, -1], toeL: [-.50, .02, -1],
		wrR: [.385, 1.700, -.300], elR: [.8, -1, .25], dirR: [.04, .985, -.10], thumbR: [-.55, .1, .80],
		wrL: [-.440, 1.075, -.200], elL: [-.6, 0, 1], dirL: [.30, -.92, -.20], thumbL: [-.85, -.50, -.14],
		wind: [-1, .02, .30], gravity: .85, spread: .30, strong: 1,
		over: [[.50, [.17, 1.12, -.20], [.262, 1.135, -.350], [.335, .93, -.40], [.385, .62, -.34]], [1.05, [.235, 1.07, -.11], [.345, 1.00, -.22], [.435, .74, -.20], [.50, .42, -.08]]],
	},
	run: {
		spine: [[0, .93, .02], [0, 1.19, -.13], [0, 1.365, -.40]], yaw: [.12, -.28], look: [.06, .10],
		ankR: [.085, .42, -.50], poleR: [.1, 1, -.9], toeR: [.05, .12, -1], ankL: [-.09, .25, .655], poleL: [-.05, -.4, -1], toeL: [0, -.80, -.60],
		wrR: [.200, 1.330, -.880], elR: [.5, -1, .1], dirR: [-.02, .02, -1], thumbR: [-.12, 1, 0],
		wrL: [-.430, 1.030, .020], elL: [-.7, .5, 1], dirL: [-.10, -.80, .50], thumbL: [-.52, -.30, .80],
		wind: [0, .10, 1], gravity: .22, spread: .16, strong: 1.15, over: [],
	},
	view: {   // (straight and still: view.js takes the parts for your own view from him)
		spine: [[0, 1.0, 0], [0, 1.30, 0], [0, 1.60, 0]], yaw: [0, 0], look: [0, 0],
		ankR: [.10, .1225, 0], poleR: [.1, 0, -1], toeR: [0, .02, -1], ankL: [-.10, .1225, 0], poleL: [-.1, 0, -1], toeL: [0, .02, -1],
		wrR: [.30, 1.0, 0], elR: [.8, -.1, 1], dirR: [0, -1, 0], thumbR: [0, 0, -1], wrL: [-.30, 1.0, 0], elL: [-.8, -.1, 1], dirL: [0, -1, 0], thumbL: [0, 0, -1],
		wind: [0, 0, 1], gravity: 1.2, spread: .24, strong: .10, over: [],
	},
	ready: {
		spine: [[0, .965, .03], [0, 1.25, .0], [0, 1.535, -.125]], yaw: [0, .0], look: [0, -.02],
		ankR: [.170, .1225, -.200], poleR: [.35, 0, -1], toeR: [.38, .02, -1], ankL: [-.165, .1225, .250], poleL: [-.35, 0, -1], toeL: [-.42, .02, -1],
		wrR: [.345, 1.035, -.130], elR: [.8, -.1, 1], dirR: [.12, -.96, -.26], thumbR: [-.45, .12, -.90],
		wrL: [-.350, 1.035, -.130], elL: [-.8, -.1, 1], dirL: [.14, -.94, -.28], thumbL: [-.42, -.44, -.80],
		wind: [-.42, .06, .90], gravity: .95, spread: .30, strong: .8, over: [],
	},
}[POSE];
// ================================================================ his spine: the torso is made straight, then bent along it
const [S0, S1, S2] = P.spine, Y0 = 1.0, Y1 = 1.60;
const bez1 = t => [0, 1, 2].map(k => (1 - t) * (1 - t) * S0[k] + 2 * t * (1 - t) * S1[k] + t * t * S2[k]), dbez = t => norm([0, 1, 2].map(k => 2 * (1 - t) * (S1[k] - S0[k]) + 2 * t * (S2[k] - S1[k])));
function spineFrame(y) {
	const t = (y - Y0) / (Y1 - Y0), c = clamp(t, 0, 1), Y = dbez(c), o = add3(bez1(c), mul(Y, (t - c) * (Y1 - Y0))), w = mix(P.yaw[0], P.yaw[1], c * c * (3 - 2 * c));
	const r = [cos(w), 0, -sin(w)], X = norm(sub(r, mul(Y, V.dot(r, Y)))), Z = V.cross(X, Y); return { o, X, Y, Z };
}
const bend = p => { const f = spineFrame(p[1]); return add3(f.o, mul(f.X, p[0]), mul(f.Z, p[2])); };
const bendWay = (n, y) => { const f = spineFrame(y); return add3(mul(f.X, n[0]), mul(f.Y, n[1]), mul(f.Z, n[2])); };
const bent = b => ({ f: b.f.map(f => { const p = f.p.map(bend), a = V.cross(sub(p[1], p[0]), sub(p[2], p[0])), c = p.length === 4 ? V.cross(sub(p[2], p[0]), sub(p[3], p[0])) : [0, 0, 0], s = V.add(a, c); return { ...f, p, n: V.len(s) > 1e-12 ? norm(s) : f.n, w: V.len(s) }; }) });
// ---------------------------------------------------------------- where things go
const M = { steel: [], alloy: [], cable: [], armour: [], lace: [], dark: [], leather: [], vest: [], cloth: [], ember: [], boot: [], rubber: [] };
const add = (kind, b, deg = 26, F = null, flip = false) => M[kind].push(mesh(F ? placed(b, F, flip) : b, deg));
const addT = (kind, b, deg = 26) => M[kind].push(mesh(bent(b), deg));   // (on the torso)
const wire = (kind, pts, r, sides = 6, red = .35) => M[kind].push(D.paint(tube(pts, Array.isArray(r) ? r : pts.map(() => r), sides, 1), () => [red, 1, 0, 0]));
const curve = (pts, t) => { const n = pts.length - 1, f = clamp(t, 0, 1) * n, i = min(Math.floor(f), n - 1), u = f - i, p = k => pts[clamp(k, 0, n)], a = p(i - 1), b = p(i), c = p(i + 1), d = p(i + 2); return [0, 1, 2].map(k => { const A = i === 0 ? 2 * b[k] - c[k] : a[k], Z = i === n - 1 ? 2 * c[k] - b[k] : d[k]; return .5 * (2 * b[k] + (c[k] - A) * u + (2 * A - 5 * b[k] + 4 * c[k] - Z) * u * u + (3 * b[k] - A - 3 * c[k] + Z) * u * u * u); }); };
const along = (pts, n) => Array.from({ length: n + 1 }, (_, i) => curve(pts, i / n));
function ik(a, b, l1, l2, pole) { let d = V.len(sub(b, a)); const w = norm(sub(b, a)), L = (l1 + l2) * .998; if (d > L) { d = L; b = V.add(a, mul(w, d)); } const c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), q = norm(sub(pole, mul(w, V.dot(pole, w)))); return [add3(a, mul(w, l1 * c), mul(q, l1 * Math.sqrt(max(1 - c * c, 0)))), b]; }
const J = {};
for (const q of ['R', 'L']) { const g = q === 'R' ? 1 : -1; J['sh' + q] = bend([g * .142, 1.535, .002]); J['hip' + q] = bend([g * .066, .985, 0]); [J['el' + q], J['wr' + q]] = ik(J['sh' + q], P['wr' + q], .300, .310, P['el' + q]); [J['kn' + q], J['an' + q]] = ik(J['hip' + q], P['ank' + q], .455, .490, P['pole' + q]); }
// ================================================================ a blade-like bar: sharp in front, hollow behind
const KITE = [[0, -1.30], [.50, -.50], [.66, .18], [.22, -.02], [-.22, -.02], [-.66, .18], [-.50, -.50]];
function blade(F, L, r, t0, t1, n, prof, o = {}) {
	const b = bag(), R = [], red = [];
	for (let i = 0; i <= n; i++) { const k = i / n, t = mix(t0, t1, k), w = r * prof(k), off = (o.off || (() => 0))(k); R.push(KITE.map(([x, z]) => [x * w * (o.wide || 1), -t * L, z * w - off])); red.push(i === 0 || i === n ? .8 : .30); }
	loft(b, R, { ringRed: red }); add(o.kind || 'steel', b, 18, F);
	wire('alloy', R.slice(1, -1).map(g => F.at(g[2])), .0016, 5, .3); if (o.led) wire('ember', R.slice(o.led[0], o.led[1]).map(g => F.at(V.lerp(g[5], g[6], .35))), .0021, 5, 0);
}
function rod(F, L, pts, r, kind = 'dark') { wire(kind, pts.map(([x, t, z]) => F.at([x, -t * L, z])), r, 8, .3); }
function collar(F, y, x, z, r, h = .008, kind = 'alloy') { const b = bag(), c = (q, yy) => Array.from({ length: 12 }, (_, k) => { const a = k / 12 * TAU; return [x + sin(a) * q, yy, z - cos(a) * q]; }); loft(b, [c(r * .9, y + h * .6), c(r, y + h * .4), c(r, y - h * .4), c(r * .9, y - h * .6)], { ringRed: [.8, .5, .5, .8] }); add(kind, b, 30, F); }
function hinge(p, axis, r, w) {
	const ax = norm(axis), u = norm(V.cross(ax, abs(ax[1]) > .8 ? [1, 0, 0] : [0, 1, 0])), v = V.cross(ax, u), ring = (q, h) => Array.from({ length: 24 }, (_, k) => { const a = k / 24 * TAU; return add3(p, mul(ax, h), mul(u, cos(a) * q), mul(v, sin(a) * q)); });
	const b = bag(), d = bag(), e = bag(); for (const s of [1, -1]) { loft(b, [ring(r * .90, s * w * .40), ring(r, s * w * .50), ring(r, s * w * .84), ring(r * .86, s * w)], { ringRed: [.2, .5, .6, .6] }); loft(e, [ring(r * .66, s * w * .9), ring(r * .66, s * w * 1.03)]); loft(d, [ring(r * .54, s * w), ring(r * .50, s * w * 1.12), ring(r * .20, s * w * 1.14)], { ringRed: [.3, .6, .2] }); }
	loft(d, [ring(r * .62, -w * .8), ring(r * .62, w * .8)]); add('alloy', b, 25); add('ember', e, 30); add('dark', d, 30);
}
// ================================================================ the body under it
const T = [[.94, .098, .076], [1.02, .096, .076], [1.10, .077, .065], [1.16, .072, .061], [1.25, .086, .073], [1.36, .108, .090], [1.46, .116, .092], [1.53, .104, .078], [1.58, .066, .056], [1.62, .038, .040], [1.72, .032, .036]];
const body = (a, y, off = 0) => { const [x, z] = table(T, y); return [sin(a) * (x + off), y, -cos(a) * (z + off)]; };
function flesh() {
	const s = [], m = (a, b, r0, r1, r2) => s.push(muscle(a, null, b, r0, r1, r2, MEAT, { k: .025 })), B = (a, b, ...r) => m(bend(a), bend(b), ...r);
	B([-.045, 1.0, 0], [.045, 1.0, 0], .072, .076, .072); B([0, 1.0, 0], [0, 1.16, 0], .070, .062, .060); B([0, 1.16, 0], [0, 1.42, 0], .060, .080, .080); B([-.05, 1.44, 0], [.05, 1.44, 0], .078, .084, .078); B([-.125, 1.535, .002], [.125, 1.535, .002], .030, .040, .030); B([0, 1.52, .01], [0, 1.62, .004], .045, .034, .028);
	for (const q of ['R', 'L']) { m(J['hip' + q], V.lerp(J['hip' + q], J['kn' + q], .90), .062, .054, .028); m(J['sh' + q], V.lerp(J['sh' + q], J['el' + q], .45), .032, .028, .022); }
	return D.paint(skin(s, .010), () => [.1, 1, 0, 0]);
}
// ================================================================ torso: ribs of black leather, straps, belts, brass
function strap(path, w, n = 26, kind = 'leather', th = .004) { const b = bag(), at = (t, s) => { const e = .004, A = path(max(t - e, 0)), B = path(min(t + e, 1)), p = body(...path(t)), d = norm(sub(body(...B), body(...A))), o = norm([p[0], 0, p[2]]), x = norm(V.cross(d, o)); return V.add(p, mul(x, s * w)); }; shell(b, (u, v) => at(u, v - .5), n, 1, th, { bevel: .0018, red: .28 }); addT(kind, b, 40); }
function buckle(p, out, way, w, h, t = 0, place = addT) {
	const z = norm(out), x = norm(sub(way, mul(z, V.dot(way, z)))), y = V.cross(z, x), to = q => add3(p, mul(x, q[0]), mul(y, q[1]), mul(z, q[2])), W1 = w * 1.35, oct = (a, b, c, hh, dy = 0) => [[-a, -b + c], [-a + c, -b], [a - c, -b], [a, -b + c], [a, b - c], [a - c, b], [-a + c, b], [-a, b - c]].map(([i, j]) => to([i, j + dy, hh]));
	const b = bag(), d = bag(), e = bag(), c = h * .42; loft(b, [oct(W1, h, c, 0), oct(W1, h, c, .0065), oct(W1 - .003, h - .003, c * .9, .0095)], { ringRed: [.1, .55, .4] }); loft(d, [oct(W1 * .70, h * .60, c * .5, .009), oct(W1 * .66, h * .54, c * .5, .0115)], { ringRed: [.2, .5] });
	for (const s of [1, -1]) loft(b, [oct(W1 * .34, .0035, .001, .001, s * (h + .0025)), oct(W1 * .34, .0035, .001, .0065, s * (h + .0025))], { ringRed: [.2, .7] }); loft(e, [oct(W1 * .42, .0017, .0004, .0112), oct(W1 * .42, .0014, .0004, .0126)]); place('alloy', b, 22); place('dark', d, 22); place('ember', e, 30);
}
function chain(pts, size = 1) {
	const q = along(pts, 26); wire('cable', q, .0046 * size, 7, .15); for (const [a, b] of [[q[0], q[2]], [q[26], q[24]]]) wire('alloy', [a, V.lerp(a, b, .5), b], .0072 * size, 8, .5); for (const i of [8, 18]) wire('alloy', [q[i], V.lerp(q[i], q[i + 1], .7)], .0060 * size, 8, .5);
}
const W = norm(P.wind), gale = P.strong;
const sag = (a, b, d) => [a, ...[.25, .5, .75].map(t => add3(V.lerp(a, b, t), [0, -d * sin(PI * t), 0], mul(W, .25 * d * sin(PI * t)))), b];
function gear(p, out, r) {
	const z = norm(out), x = norm(V.cross([0, 1, .1], z)), y = V.cross(z, x), ring = (q, h, n, tw = 0) => Array.from({ length: n }, (_, k) => { const a = k / n * TAU + tw; return add3(p, mul(x, cos(a) * q), mul(y, sin(a) * q), mul(z, h)); }), b = bag(), e = bag(), d = bag();
	loft(b, [ring(r, 0, 6), ring(r, .009, 6), ring(r * .86, .013, 6)], { ringRed: [.1, .6, .4] }); loft(e, [ring(r * .58, .012, 24), ring(r * .58, .0148, 24)]); loft(d, [ring(r * .44, .012, 24), ring(r * .40, .0175, 24)], { ringRed: [.2, .5] }); add('alloy', b, 20); add('ember', e, 30); add('dark', d, 30);
}
function cell(p, out, way, l, r) { const z = norm(out), d = norm(way), at = t => add3(p, mul(z, r * .8), mul(d, l * t)); wire('alloy', [at(0), at(.26)], r, 12, .5); wire('ember', [at(.24), at(.74)], r * .72, 12, 0); wire('alloy', [at(.72), at(1)], r, 12, .5); for (const t of [.40, .57]) wire('dark', [at(t), at(t + .05)], r * .92, 12, .4); for (const q of [-1, 1]) { const s = mul(V.cross(z, d), q * r * .85); wire('dark', [V.add(at(.1), s), V.add(at(.9), s)], r * .22, 5, .5); } }
function torso() {
	const v = bag(); for (const q of [1, -1]) shell(v, (u, t) => body(q * (.0 + u * 3.10), mix(1.03, 1.585, t), .005 + .0012 * sin(t * 60 + u * 9)), 20, 20, .003, { bevel: .002, red: .1 }); addT('vest', v, 50);
	for (const q of [1, -1]) for (let i = 0; i < 9; i++) { const y = 1.520 - i * .041, b = bag(), w = .036 - i * .0010, a1 = i < 1 ? 1.5 : 2.5; shell(b, (u, t) => body(q * mix(.10 + i * .004, a1, u), y - .058 * pow(1 - u, 1.4) + .012 * sin(u * PI) - t * w, .0085 + .0085 * t + .004 * (1 - u)), 14, 2, .0035, { bevel: .0026, red: .45 }); addT('armour', b, 26); }   // lames like ribs, falling to the middle
	for (let i = 0; i < 9; i++) { const y = 1.492 - i * .041, b = bag(), r = (s, o) => [[-.011 * s, .011 * s], [-.005 * s, .017 * s], [.005 * s, .017 * s], [.011 * s, .011 * s], [.011 * s, -.011 * s], [.005 * s, -.017 * s], [-.005 * s, -.017 * s], [-.011 * s, -.011 * s]].map(([x, h]) => { const p = body(0, y + h, .014 + o); return [x, p[1], p[2]]; }); loft(b, [r(1, 0), r(1, .006), r(.70, .009)], { ringRed: [.2, .5, .5] }); addT('steel', b, 15); }   // a spine of small steel down the front
	wire('ember', Array.from({ length: 14 }, (_, i) => bend(body(0, 1.500 - i * .0265, .0155))), .0026, 6, 0);
	strap(t => [mix(-.80, 1.25, t), mix(1.560, 1.135, t), .026], .022); strap(t => [mix(.85, -1.2, t), mix(1.555, 1.22, t), .023], .013); strap(t => [mix(-1.4, 1.4, t), 1.395 - .030 * cos(t * PI - PI / 2), .024], .012);
	for (const [a, y, o, way, w, h] of [[.28, 1.335, .031, [.75, -.5, 0], .017, .017], [-.42, 1.365, .028, [.8, .4, 0], .012, .011], [-.86, 1.378, .028, [.5, 0, -.8], .011, .010], [.92, 1.378, .028, [.5, 0, .8], .011, .010]]) { const p = body(a, y, o); buckle(p, [p[0], 0, p[2]], way, w, h, .0045); }
	const belt = (y, w, off, tilt, turn) => { const f = a => [a, y + tilt * cos(a - turn), off]; strap(t => f(t * TAU), w, 48, 'leather', .005); return (a, o = 0) => body(a, f(a)[1], off + o); };
	const B0 = belt(1.162, .026, .020, .003, 0), B1 = belt(1.112, .040, .022, .006, .5), B2 = belt(1.060, .030, .030, .034, 1.3), B3 = belt(1.045, .024, .037, .046, -1.2);
	for (const [B, a, w, h] of [[B1, .10, .027, .027], [B0, -.12, .014, .016], [B2, .85, .020, .021], [B3, -.62, .019, .019], [B2, -.30, .015, .019]]) { const p = B(a, .003); buckle(p, [p[0], 0, p[2]], sub(B(a + .1), B(a)), w, h); }
	const at = (B, a, o) => bend(B(a, o)), up = a => bendWay([sin(a), 0, -cos(a)], 1.05);
	chain(sag(at(B1, .30, .010), at(B2, 1.5, .012), .09)); chain(sag(at(B1, -.10, .010), at(B3, -1.35, .012), .10)); chain(sag(at(B2, .1, .012), at(B3, -1.1, .012), .13), .85); chain(sag(bend(body(-.85, 1.52, .032)), bend(body(.75, 1.43, .032)), .07), .75); chain(sag(bend(body(-1.0, 1.50, .032)), bend(body(.45, 1.30, .032)), .06), .75);
	const hip = at(B3, -.95, .018); gear(hip, up(-.95), .030); gear(at(B2, 1.15, .014), up(1.15), .022); for (let i = 0; i < 4; i++) { const a = 1.50 + i * .20; cell(at(B1, a, .012), up(a), [0, -1, -.08], .082, .0105); cell(at(B1, -1.40 - i * .20, .012), up(-1.40 - i * .20), [0, -1, -.08], .082, .0105); }
	for (const [B, a, l, w] of [[B1, .22, .42, .022], [B3, -.50, .34, .016], [B2, 1.25, .30, .015]]) {   // loose ends of belts, blown
		const p = at(B, a, .010), o = up(a), dw = norm(add3([0, -1 * P.gravity - .25, 0], mul(W, .55 * gale), mul(o, .35))), dn = norm(add3([0, -.6 * P.gravity, 0], mul(W, 1.1 * gale), mul(o, .10))), path = [p, add3(p, mul(dw, l * .33)), add3(p, mul(dw, l * .62), mul(dn, l * .08)), add3(p, mul(dw, l * .75), mul(dn, l * .32))];
		const b = bag(), e = bag(), pt = (u, v) => { const c = curve(path, v), d = norm(sub(curve(path, min(v + .02, 1)), curve(path, max(v - .02, 0)))), s = norm(V.cross(d, o)); return add3(c, mul(s, (u - .5) * w), mul(o, .006 * sin(v * 9))); }; shell(b, pt, 2, 16, .0035, { bevel: .0018, red: .3, out: () => o }); add('leather', b, 40); const c1 = pt(.5, 1); loft(e, [pt(0, .94), pt(.5, 1.05), pt(1, .94)].length ? [[pt(-.05, .93), pt(1.05, .93), pt(1.05, .97), pt(-.05, .97)].map(q => V.add(q, mul(o, -.005))), [pt(-.05, .93), pt(1.05, .93), pt(1.05, .97), pt(-.05, .97)].map(q => V.add(q, mul(o, .003)))] : []); add('alloy', e, 25);
	}
	// his neck: cables, and one brass ring
	for (let i = 0; i < 7; i++) { const a = i / 7 * TAU + .3; wire('dark', along([bend([sin(a) * .036, 1.575, -cos(a) * .036]), bend([sin(a) * .024, 1.625, -cos(a) * .024 + .004]), HF.at([sin(a) * .022, -.055, .035 - cos(a) * .022])], 8), .0078, 6, .3); }
	{ const b = bag(), r = (q, y) => Array.from({ length: 16 }, (_, k) => { const a = k / 16 * TAU; return [sin(a) * q, y + .006 * cos(a), -cos(a) * q]; }); loft(b, [r(.041, 1.590), r(.045, 1.594), r(.045, 1.601), r(.040, 1.605)], { ringRed: [.3, .6, .6, .3] }); addT('alloy', b); wire('ember', Array.from({ length: 25 }, (_, k) => { const a = k / 24 * TAU; return bend([sin(a) * .0455, 1.5975 + .006 * cos(a), -cos(a) * .0455]); }), .0020, 5, 0); }
}
// ================================================================ head: a narrow prow of a mask, its crest torn back by the wind
const neckTop = bend([0, 1.640, 0]), HC = add3(neckTop, [0, .070, -.030]), [LY, LN] = P.look, yc = cos(LY), ys = sin(LY), nc = cos(LN), ns = sin(LN), HS = .94;
const turn = p => { const y = p[1] * nc - p[2] * ns, z = p[1] * ns + p[2] * nc; return [p[0] * yc + z * ys, y, -p[0] * ys + z * yc]; }, HF = { at: p => V.add(turn(mul(p, HS)), HC), way: turn };
const smax = (a, b, k) => { const h = max(k - abs(a - b), 0) / k; return max(a, b) + h * h * k * .25; };
const FACE = [[1, 0, 0, .053], [.80, 0, -.60, .0690], [.64, -.52, -.56, .1010], [0, .62, -.78, .1100], [0, 1, 0, .094], [0, .72, .69, .108], [0, .1, 1, .096], [0, -.75, .66, .062], [0, -1, 0, .122], [.74, .67, 0, .089], [.80, -.50, .33, .0560], [0, -.45, -.89, .1050]].map(q => { const l = Math.hypot(q[0], q[1], q[2]); return [q[0] / l, q[1] / l, q[2] / l, q[3]]; });
const face = p => { const x = abs(p[0]); let d = -1; for (const q of FACE) d = smax(d, x * q[0] + p[1] * q[1] + p[2] * q[2] - q[3], .009); return d; };
const eye = p => { const x = abs(p[0]), t = clamp((x - .007) / .044, 0, 1); return max(abs(p[1] - (-.004 + .52 * (x - .007))) - (.0008 + .0044 * pow(max(sin(PI * (.06 + .90 * pow(1 - t, .7))), 0), .8)), .007 - x, x - .051, p[2] + .012); };
function shard(F, a, way, len, w, up, o = {}) {   // a long flat blade, its back edge torn
	const d = norm(way), n = 24, b = bag(), hot = bag(), bendBy = o.bend || [0, 0, 0], R = [], Q = [], teeth = o.teeth ?? 3;
	for (let i = 0; i <= n; i++) { const k = i / n, c = add3(a, mul(d, len * k), mul(bendBy, k * k * len)), u = norm(sub(up, mul(d, V.dot(up, d)))), s = V.cross(d, u), g = pow(1 - k, .72) + .004, saw = teeth ? (k * teeth + .15) % 1 : 0, hi = w * g * .62, lo = -w * g * (.45 + .75 * saw), th = .0052 * (1 - .75 * k), at = (y, x) => add3(c, mul(u, y), mul(s, x)); R.push([at(hi, 0), at(hi * .2, th), at(lo * .6, th * .6), at(lo, 0), at(lo * .6, -th * .6), at(hi * .2, -th)]); const l2 = -w * g * .98; Q.push([at(0, th * .5), at(l2, 0), at(0, -th * .5)]); }
	loft(b, R, { ringRed: R.map((_, i) => .28 + .5 * i / n) }); add(o.kind || 'steel', b, 16, F); if (o.hot) { loft(hot, Q.slice(0, Math.round(n * .62))); add('ember', hot, 30, F); }
}
function head() {
	const lines = p => { const x = abs(p[0]); let d = 1; for (let i = 0; i < 3; i++) d = min(d, max(abs(p[1] + .040 + i * .017 - .5 * (x - .02)) - .0022, .016 - x, x - .040 + i * .006, p[2])); return d; };
	const m = solid(p => { const d = face(p); return max(d, -max(eye(p), -d - .016), -max(lines(p), -d - .0045)); }, [-.066, -.135, -.130], [.066, .105, .108], .0034);
	const e = solid(p => max(eye(p) - .0012, abs(face(p) + .007) - .0035), [-.06, -.02, -.13], [.06, .045, .0], .0019), place = x => { x.P = x.P.map(HF.at); x.N = x.N.map(HF.way); return x; };
	M.steel.push(place(m));
	for (const g of [1, -1]) {
		const f = q => [g * q[0], q[1], q[2]];
		shard(HF, f([.001, .012, -.130]), f([.060, .050, .118]), .155, .019, f([.5, 1, -.5]), { teeth: 0, bend: f([.10, .22, .1]) });   // the brow, hard over his eyes
		shard(HF, f([.018, -.030, -.094]), f([.46, -.10, 1]), .150, .017, f([.5, 1, 0]), { teeth: 2, hot: true });                // cheek
		for (const [a, d, l, w] of [[[.016, .080, -.074], [.12, .40, 1], .265, .040], [[.038, .060, -.060], [.27, .20, 1], .290, .042], [[.050, .026, -.040], [.33, .02, 1], .225, .034]]) shard(HF, f(a), f(d), l * (g < 0 && a[1] === .060 ? .62 : 1), w, f([.30, 1, 0]), { hot: true, teeth: 4, bend: [0, .06, 0] });
	}
	shard(HF, [0, .088, -.072], [0, .62, 1], .200, .036, [0, 1, 0], { bend: [0, .06, 0], hot: true });
	return place(e);
}
// ================================================================ boots: worn open, never tied
function boot(an, up, toe, g) {
	const X = norm(V.cross(toe, [0, 1, .0001])), U = V.cross(X, toe), way = p => add3(mul(X, p[0]), mul(U, p[1]), mul(toe, -p[2])), B = { at: p => V.add(an, way(p)), way }, H = .225;
	const F = frame(V.add(an, mul(up, H)), an, toe);
	// the foot, in slices from the sole up to the ankle: height, how far the front and the back reach, half width, squareness in front, where it is widest
	const T = [[-.1030, .1740, .0500, .0430, 6, .095], [-.0950, .1775, .0530, .0450, 6, .095], [-.0800, .1775, .0535, .0455, 6, .092], [-.0670, .1740, .0520, .0445, 5.5, .088], [-.0585, .1660, .0510, .0425, 5, .080], [-.0535, .1530, .0500, .0405, 4.2, .070], [-.0480, .1330, .0490, .0390, 3.4, .055], [-.0390, .1090, .0475, .0380, 2.9, .040], [-.0260, .0850, .0455, .0375, 2.5, .025], [-.0120, .0640, .0430, .0375, 2.3, .012], [.0000, .0490, .0410, .0380, 2.1, .004], [.0110, .0405, .0390, .0375, 2, 0], [.0350, .0350, .0350, .0350, 2, 0]];
	const row = t => { const q = clamp(t, 0, T.length - 1.0001), n = Math.floor(q), u = q - n, g4 = k => T[clamp(n + k, 0, T.length - 1)]; return T[0].map((_, c) => { const [a, b, d, f] = [-1, 0, 1, 2].map(k => g4(k)[c]); return b + .5 * u * (d - a + u * (2 * a - 5 * b + 4 * d - f + u * (3 * (b - d) + f - a))); }); };
	const raw = (r, k) => Array.from({ length: 121 }, (_, j) => { const [, zf, zb, w, n, z0] = r, a = j / 120 * PI, c = cos(a), n1 = c > 0 ? n : 2.5, fw = c > 0 ? z0 + (zf - z0) * pow(c, 2 / n1) : z0 - (z0 + zb) * pow(-c, 2 / n1), low = clamp((-.045 - r[0]) / .03, 0, 1);
		const waist = 1 - low * (.15 * Math.exp(-pow((fw - .030) / .040, 2)) + .10 * clamp((.02 - fw) / .05, 0, 1)); return [sign(sin(a)) * (abs(sin(a)) < 1e-6 ? 0 : pow(abs(sin(a)), 2 / n1)) * w * waist * k, (fw - .062) * (1 + (k - 1) * .4) + .062]; });
	const HALF = 44, cut = (r, k = 1) => { const p = raw(r, k), at = [0]; for (let j = 1; j < p.length; j++) at.push(at[j - 1] + Math.hypot(p[j][0] - p[j - 1][0], p[j][1] - p[j - 1][1])); const L = at[120], key = at.map((d, j) => .55 * d / L + .45 * j / 120), h = []; let j = 1;   // (evenly spread, a little closer together in the corners)
		for (let i = 0; i <= HALF; i++) { const g = i / HALF; while (j < 120 && key[j] < g) j++; h.push(V.lerp([...p[j - 1], 0], [...p[j], 0], clamp((g - key[j - 1]) / (key[j] - key[j - 1]), 0, 1)).slice(0, 2)); } h[0][0] = h[HALF][0] = 0; return [...h, ...h.slice(1, HALF).reverse().map(([x, f]) => [-x, f])]; };
	const put3 = (y, [x, f]) => { const t = clamp((y + .012) / .035, 0, 1), N = norm(V.lerp(U, up, t * t * (3 - 2 * t))), D3 = norm(sub(toe, mul(N, V.dot(toe, N)))); return add3(an, mul(y < 0 ? U : up, y), mul(X, x), mul(D3, f)); };
	const RN = 60, rows = Array.from({ length: RN + 1 }, (_, k) => { const r = row(k / RN * (T.length - 1)), fold = clamp(1 - abs(r[0] + .030) / .022, 0, 1); r[1] += .0022 * fold * sin(r[0] * 520); return r; }), ft = bag();
	const rings = rows.map(r => cut(r).map(p => put3(r[0], p))); for (let k = 1; k < rings.length; k++) rings[k] = rings[k].map((p, j) => { const d = V.dot(sub(p, rings[k - 1][j]), U); return d < .0005 ? add3(p, mul(U, .0005 - d)) : p; });   // (a bent ankle stacks the leather up, it never folds through itself)
	loft(ft, rings, { ringRed: rows.map(r => r[0] > -.062 && r[0] < -.050 ? .34 : .10) }); add('boot', ft, 60);
	// the toe cap: two sewn lines over the front
	for (const zs of [.1180, .1225]) { const side = []; for (const r of rows) { if (r[0] < -.0985 || r[1] < zs) continue; const c = cut(r).slice(0, HALF + 1); for (let j = 1; j <= HALF; j++) if (c[j][1] <= zs) { const u = (c[j - 1][1] - zs) / (c[j - 1][1] - c[j][1]); side.push([r[0], mix(c[j - 1][0], c[j][0], u)]); break; } }
		wire('boot', [...side.map(([y, x]) => put3(y, [x, zs])), ...side.reverse().map(([y, x]) => put3(y, [-x, zs]))], .0013, 5, .75); }
	// the sole: thin, the same outline as the leather, with a fine tread and a low heel
	const plan = (k, y, arch = 0) => cut(T[0], k * 1.035).map(([x, f]) => [x, y + arch * pow(clamp(1 - abs(f - .028) / .034, 0, 1), .6), -f]);
	const so = bag(), wl = bag(); loft(so, [plan(.95, -.1195, .008), plan(1.0, -.1175, .008), plan(1.01, -.1050), plan(.98, -.1035)], { ringRed: [.1, .3, .3, .1] }); loft(wl, [plan(1.035, -.1045), plan(1.04, -.1025), plan(1.0, -.1005)], { ringRed: [.3, .6, .4] });
	for (const z of [.040, .022, .004, -.076, -.093, -.110, -.127, -.144, -.160]) { const w = max(...plan(1, 0).filter(p => abs(p[2] - z) < .012).map(p => p[0])) * .92, q = y => [[-w, z - .0055], [w, z - .0055], [w, z + .0055], [-w, z + .0055]].map(([x, c]) => [x, y, c]); loft(so, [q(-.1225), q(-.1180)], { ringRed: [.5, .2] }); }
	add('rubber', so, 30, B); add('boot', wl, 30, B);
	// the shaft stands open in front, wider to the top, its corners falling outward, the leather sagging
	const gap = v => .26 + .62 * pow(v, 1.2), tall = (a, v) => mix(.008, .205 + .020 * cos(a - PI) + (g > 0 ? .0 : -.018) * sin(a), v), R = (a, v, c) => mix(.0405, .0560, pow(v, .8)) + .0030 * sin(v * 17 + 1.6 * sin(a * 2 + g)) * (1 - v * .4) + .024 * pow(c, 5) * v * v, b = bag();
	const wall = (u, v) => { const c = abs(u - .5) * 2, a = mix(gap(v), TAU - gap(v), u); return [sin(a) * R(a, v, c), -(H - tall(a, v) + .030 * pow(c, 5) * v * v), -cos(a) * R(a, v, c)]; };
	shell(b, wall, 40, 18, .0042, { bevel: .0035, red: .70 }); add('boot', b, 60, F);
	// the tongue, pulled out and hanging forward
	const t = bag(); shell(t, (u, v) => { const x = (u - .5) * 2, w = .020 + .013 * v, z = .037 + .008 * v + .040 * pow(v, 3.2), y = mix(.0, .250, v) - .030 * pow(v, 6); return [x * w + g * .010 * v * v, -(H - y), -(z - .010 * x * x)]; }, 8, 16, .0045, { bevel: .003, red: .60, out: () => [0, 0, -1] }); add('boot', t, 60, F);
	// eyelets, and laces through the lower ones only
	const eyeAt = (k, q) => { const v = .10 + k * .155, p = wall(q > 0 ? .032 : .968, v), o = norm([p[0], 0, p[2]]); return { p: F.at(V.add(p, mul(o, .0012))), o: F.way(o) }; };
	for (let k = 0; k < 6; k++) for (const q of [1, -1]) { const { p, o } = eyeAt(k, q), x = norm(V.cross(o, up)), y = V.cross(o, x), ring = (r, h) => Array.from({ length: 10 }, (_, j) => { const a = j / 10 * TAU; return add3(p, mul(x, cos(a) * r), mul(y, sin(a) * r), mul(o, h)); }), al = bag(), hole = bag(); loft(al, [ring(.0052, -.001), ring(.0052, .0012), ring(.0038, .0022)], { ringRed: [.3, .8, .8] }); loft(hole, [ring(.0026, .0020), ring(.0026, .0026)]); add('alloy', al, 25); add('dark', hole, 25); }
	const fw = norm(toe), lace = (pts, n = 18) => { const q = along(pts, n); wire('lace', q, .0030, 6, .2); return q; };
	for (let k = 0; k < 3; k++) for (const q of [1, -1]) { const a = eyeAt(k, q).p, z = eyeAt(k + 1, -q).p, loose = .010 + .014 * k; lace([a, add3(V.lerp(a, z, .30), mul(fw, loose), mul(up, -.4 * loose)), add3(V.lerp(a, z, .68), mul(fw, loose * 1.1 + .003 * q), mul(up, -.9 * loose)), z], 12); }
	for (const q of [1, -1]) {   // the two ends: out of the fourth hole, over the side, and down to the ground, or away on the wind
		const { p, o } = eyeAt(3, q), l = q > 0 ? .40 : .33, fly = POSE === 'run' ? 1 : .22, dn = [0, -1, 0], floor = POSE === 'run' ? -1 : an[1] - .1205, w = norm(add3(W, [0, .12 * q, 0], mul(X, .35 * q)));
		const pts = [p, add3(p, mul(o, .030), mul(fw, .018), mul(up, .006))]; let c = pts[1]; for (let i = 0; i < 7; i++) { const k = i / 6, d = norm(add3(mul(dn, (1 - fly) * 1.2 + .15), mul(w, fly * (.5 + k)), mul(X, q * .20 * (1 - k)), mul(up, .35 * fly * sin(i * 1.9 + q)), mul(X, .30 * sin(i * 1.7 + q)))); c = add3(c, mul(d, l / 7)); if (c[1] < floor + .004) c = add3([c[0], floor + .004, c[2]], mul(norm([X[0] * q + .4 * sin(i * 2.1), 0, X[2] * q + .4 * cos(i * 2.1)]), .022)); pts.push(c); }
		const r = lace(pts, 44), e = r[44], d = norm(sub(r[44], r[42])); wire('dark', [e, add3(e, mul(d, .008)), add3(e, mul(d, .017))], .0032, 6, .4);
	}
	wire('ember', plan(1.015, -.1110).slice(33, 56).map(B.at), .0016, 6, 0);
}
// ================================================================ legs: bone-thin machines
function thigh(hip, kn, side) {
		const th = norm(sub(kn, hip)), tf = norm(V.cross(side, th)), tF = frame(V.lerp(hip, kn, .34), V.lerp(hip, kn, .98), V.dot(tf, [0, 1, -1]) < 0 ? mul(tf, -1) : tf), tL = V.len(sub(kn, hip)) * .64;
		blade(tF, tL, .036, 0, 1, 12, k => .25 + .95 * pow(sin(PI * min(.12 + k * .80, 1)), .7), { off: k => .020 * (1 - k), wide: 1.0 });
		for (const t of [.16, .42]) { const b = bag(), r = .060 - t * .030; shell(b, (u, v) => { const a = u * TAU; return [sin(a) * r, -(t * tL) - v * .016 - .012 * sin(a), -cos(a) * r]; }, 18, 1, .004, { round: true, bevel: .0016, red: .3 }); add('leather', b, 40, tF); }
}
function shin(kn, an, front, side) {
		const F = frame(kn, an, front), L = V.len(sub(an, kn));
		blade(F, L, .041, -.10, .86, 18, k => .05 + 1.05 * pow(sin(PI * pow(clamp(k * .88 + .02, 0, 1), .62)), .9) * (1 - .35 * k), { led: [4, 10], off: k => .006 + .012 * sin(PI * k) });
		rod(F, L, [[0, .06, .016], [0, .5, .013], [0, .94, .008]], .0085); for (let i = 0; i < 4; i++) rod(F, L, [[0, .14 + i * .045, .022], [0, .168 + i * .045, .022]], .0078, 'ember'); rod(F, L, [[.012, .04, .020], [.013, .50, .026], [.007, .94, .012]], .0052); rod(F, L, [[-.012, .04, .020], [-.013, .50, .026], [-.007, .94, .012]], .0052);
		rod(F, L, [[0, .10, .040], [0, .34, .046]], .0105, 'steel'); rod(F, L, [[0, .30, .045], [0, .88, .020]], .0048, 'alloy');   // the piston that throws it
		for (const t of [.10, .345, .60, .86]) collar(F, -t * L, 0, t < .5 ? .030 : .022, t < .4 ? .0155 : .0135, .007);
		hinge(kn, side, .027, .026);
}
function legs() {
	for (const q of ['R', 'L']) {
		const g = q === 'R' ? 1 : -1, hip = J['hip' + q], kn = J['kn' + q], an = J['an' + q], toe = norm(P['toe' + q]), th = norm(sub(kn, hip)), sh = norm(sub(an, kn)), side = norm(V.cross(toe, [0, 1, .001])), fr = norm(sub(th, mul(sh, V.dot(th, sh)))), front = V.len(V.cross(th, sh)) > .15 ? fr : toe;
		thigh(hip, kn, side); shin(kn, an, front, side); boot(an, norm(sub(kn, an)), toe, g);
	}
}
// ================================================================ arms, long fingers
const HANDS = {};
function hand(F, flip) {   // (from the wrist; fingers -Y, palm -Z, thumb +X), closed round a grip
	const h = bag(), p = bag(), oct = [[-1, -.5], [0, -1.15], [1, -.5], [.9, .6], [-.9, .6]], sec = (y, w, f, b) => [[-w, -f], [w, -f], [w * 1.05, 0], [w * .55, b], [-w * .55, b], [-w * 1.05, 0]].map(q => [q[0], y, q[1]]);
	loft(h, [sec(.012, .013, .011, .011), sec(-.030, .023, .010, .012), sec(-.084, .030, .010, .012)]); loft(p, [sec(-.004, .013, -.006, .016), sec(-.046, .024, -.006, .021), sec(-.088, .030, -.006, .019), sec(-.096, .022, -.006, .015)], { ringRed: [.9, .15, .4, 1] });
	for (let i = 0; i < 4; i++) { const x = (i - 1.5) * -.0158, len = [.046, .052, .050, .041][i], bd = [.78, 1.25, 1.05]; let a = 0, y = -.086, z = .002, w = .0066; for (let j = 0; j < 3; j++) { a += bd[j]; const d = [0, -cos(a), -sin(a)], n = [0, sin(a), -cos(a)], l = len * [1, .76, .95][j], q = [x, y, z], e = V.add(q, mul(d, l)), bx = (c, s) => oct.map(o => add3(c, [o[0] * w * s, 0, 0], mul(n, -o[1] * w * s))); loft(j === 1 ? h : p, [bx(q, 1.0), bx(V.lerp(q, e, .14), 1.18), bx(V.lerp(q, e, .84), .84), bx(e, j === 2 ? .06 : .70)], { ringRed: [.5, 1, .4, 1] }); y = e[1]; z = e[2]; w *= .92; } }
	const tb = [[.020, -.026, -.005], [.036, -.058, -.020], [.026, -.086, -.042], [.002, -.092, -.056]]; for (let j = 0; j < 3; j++) { const d = norm(sub(tb[j + 1], tb[j])), s = norm(V.cross(d, [0, 0, 1])), n = V.cross(d, s), w = .0082 - j * .0010, bx = (c, k) => oct.map(o => add3(c, mul(s, o[0] * w * k), mul(n, o[1] * w * k))); loft(p, [bx(tb[j], .9), bx(V.lerp(tb[j], tb[j + 1], .1), 1.1), bx(V.lerp(tb[j], tb[j + 1], .9), .9), bx(tb[j + 1], j === 2 ? .08 : .7)], { ringRed: [.4, 1, .5, 1] }); }
	add('steel', p, 24, F, flip); add('dark', h, 24, F, flip);
}
function upperArm(sh, el, back) {
		const U = frame(V.lerp(sh, el, .20), el, back), uL = V.len(sub(el, sh)) * .80;
		blade(U, uL, .027, .02, .96, 12, k => .35 + .75 * pow(sin(PI * min(.15 + .75 * k, 1)), .8), { off: () => .004 }); rod(U, uL, [[0, .05, .014], [0, .95, .010]], .009); rod(U, uL, [[0, .30, .026], [0, .92, .014]], .0045, 'alloy'); for (const t of [.25, .62]) collar(U, -t * uL, 0, .008, .021, .007);
}
function foreArm(el, wr, back, ax, R) {   // (the right one has more lights)
		const F = frame(el, wr, back), L = V.len(sub(wr, el));
		blade(F, L, .034, -.04, .93, 16, k => .12 + 1.0 * pow(sin(PI * pow(clamp(k * .86 + .04, 0, 1), .60)), .85) * (1 - .30 * k), { led: [3, 12], off: k => .006 + .006 * sin(PI * k) });
		rod(F, L, [[0, .05, .010], [.002, .5, .010], [0, .95, .004]], R ? .0105 : .0095); for (let i = 0; i < (R ? 11 : 5); i++) { const t0 = (R ? .13 : .42) + i * .048; rod(F, L, [[0, t0, .013], [0, t0 + .026, .013]], .0096, 'ember'); } for (const s of [1, -1]) rod(F, L, [[s * .012, .03, .014], [s * .0145, .5, .018], [s * .009, .96, .006]], .0046); rod(F, L, [[0, .12, .030], [0, .40, .032]], .0078, 'steel'); rod(F, L, [[0, .38, .031], [0, .92, .012]], .0034, 'alloy');
		for (const t of [.10, .40, .66, .95]) collar(F, -t * L, 0, t < .8 ? .010 : .002, t < .5 ? .0225 : t < .8 ? .0205 : .0175, .006);
		hinge(el, ax, .021, .021); shard(F, [0, -.010, -.020], [0, 1, -.30], .150, .019, [0, 0, -1], { teeth: 0, bend: [0, .1, .35] }); for (const s of [1, -1]) shard(F, [s * .018, -.085, -.012], [s * .20, 1, -.20], .085, .012, [0, 0, -1], { teeth: 0 });
}
function arms() {
	for (const q of ['R', 'L']) {
		const R = q === 'R', g = R ? 1 : -1, sh = J['sh' + q], el = J['el' + q], wr = J['wr' + q], ua = norm(sub(el, sh)), fa = norm(sub(wr, el)), ax = V.len(V.cross(ua, fa)) > .1 ? norm(V.cross(ua, fa)) : norm([0, 1, 0]), out = norm(sub(mul(ua, 1), mul(fa, V.dot(ua, fa)))), back = V.len(V.cross(ua, fa)) > .1 ? out : norm([g, 0, .4]);
		upperArm(sh, el, back); foreArm(el, wr, back, ax, R);
		const F = frame(el, wr, back), t0 = P['thumb' + q], bx = norm(t0), d = norm(sub(norm(P['dir' + q]), mul(bx, V.dot(norm(P['dir' + q]), bx)))), y = mul(R ? norm(P['dir' + q]) : d, -1), tx = R ? norm(sub(bx, mul(y, V.dot(bx, y)))) : bx, x = R ? tx : mul(tx, -1), z = V.cross(x, y), way = p => add3(mul(x, p[0]), mul(y, p[1]), mul(z, p[2]));
		hand({ at: p => V.add(wr, way(p)), way }, !R); HANDS[q] = { o: wr, x: tx, y, z };
		if (R) { chain(sag(V.add(el, mul(back, .02)), V.add(wr, mul(back, .012)), .05), .72); chain(sag(F.at([.02, -.08, 0]), F.at([.014, -.26, 0]), .06), .72); }
	}
}
// ================================================================ the coat
const CT = [[1.03, .125, .104], [1.11, .104, .091], [1.17, .096, .084], [1.28, .114, .098], [1.40, .140, .114], [1.49, .156, .116], [1.545, .158, .102], [1.585, .112, .084], [1.625, .062, .064], [1.645, .054, .058]];
const coatAt = (a, y, o = 0) => { const [x, z] = table(CT, y); return [sin(a) * (x + o), y, -cos(a) * (z + o)]; };
const crease = x => 1 - 2 * pow(abs(sin(x)), .75), drift = (x, y) => sin(x * 1.7 + 1.1 * sin(y * 1.3)) * .6 + sin(x * 3.9 + y * 1.9) * .4;
const edge = y => table([[1.03, .62], [1.12, .80], [1.28, .86], [1.42, .72], [1.54, .60], [1.645, .72]], y)[0];
function sleeve(U, q) {   // a torn one, down to over his elbow
	const b = bag(), round = p => [p[0], 0, p[2]], k0 = q === 'R' ? 1.3 : 4.2; sheet(b, (u, v) => { const a = u * TAU, r = .040 + .003 * crease(v * 14 + sin(a + k0) * 2) + .012 * v, lee = max(cos(a), 0) * v * v * .10; return [sin(a) * r, .020 - v * (.200 + .06 * max(cos(a), 0)), -cos(a) * r - lee]; }, 32, 20, (u, v) => { const w = abs(((u * 6) % 1) - .5) * 2; return [clamp((v - .45 + (w - .5) * .4) / .5, 0, 1), 0]; }, round); M.cloth.push(mesh(placed(b, U), 180));
}
function coat(only) {   // only: one piece of it, for view.js (top, tails, flapR, flapL) and whole.js (upper: all of it over his waist)
	const c = bag(), t = bag(), round = p => [p[0], 0, p[2]], want = n => !only || only === n || (only === 'upper' && n === 'top'), upper = !only || only === 'upper';   // c: in the world; t: on the torso, bent after
	if (want('top')) {
	sheet(t, (u, v) => { const y = mix(1.640, 1.085, v), e = edge(y), a = mix(e, TAU - e, u); return coatAt(a, y, .004 * crease(y * 26 + 3 * sin(a * 1.5)) * clamp((1.30 - y) * 6, .15, 1) + .003 * drift(a * 3, y * 12)); }, 80, 54, () => [0, 0], round);
	for (const q of [1, -1]) { sheet(t, (u, v) => { const y = mix(1.632, 1.095, v), w = (.44 * pow(sin(PI * clamp(v * .80 + .14, 0, 1)), .8)) * (v < .38 ? 1 : .62), p = coatAt(q * (edge(y) + u * w), y, .006 + .018 * sin(PI * u * .85)); return [p[0], p[1] + .050 * u * (1 - v), p[2]]; }, 8, 40, (u, v) => [.28 * clamp((u - .9) * 10, 0, 1), 0], round); sheet(t, (u, v) => { const y = mix(1.600, 1.095, v); return coatAt(q * (edge(y) - .10 + u * .13), y, .001); }, 3, 30, () => [0, 1], round); }   // lapels: dark, a line of red beside them
	}
	if (upper) {
	// the collar: two stiff wide flaps from the nape out to a point, red inside
	for (const q of [1, -1]) sheet(t, (u, v) => {
		const a = PI - u * 2.25, b0 = [sin(a) * .056, 1.628 - .018 * u, -cos(a) * .058], top = [mix(.0, .205, pow(u, .85)), mix(1.735, 1.812, u) - .020 * sin(PI * u), mix(.098, -.020, u * u)], k = pow(v, 1.15), p = V.lerp(b0, top, k), curl = .018 * sin(PI * v) * (1 - .5 * u); return [q * (p[0] - curl * .6 * u), p[1], p[2] - curl * (1 - u)];
	}, 26, 12, (u, v) => [.30 * clamp((v - .90) * 10, 0, 1), 0], p => [p[0] * .4, -.2, .16 - .0 * p[2]]);
	for (const q of [1, -1]) wire('ember', Array.from({ length: 22 }, (_, i) => { const u = .16 + i / 21 * .80; return bend([q * mix(.0, .205, pow(u, .85)), mix(1.735, 1.812, u) - .020 * sin(PI * u) - .004, mix(.098, -.020, u * u)]); }), .0019, 5, 0);
	// shoulders: torn cape of three layers, ending in points
	for (const [k, len, o, pts, a0] of [[0, .200, .004, 9, .80], [1, .135, .013, 11, .92], [2, .080, .021, 13, 1.05]]) sheet(t, (u, v) => {
		const a = mix(a0, TAU - a0, u), s = abs(sin(a)), bk = max(-cos(a), 0), r = mix(.060, .172 + .016 * k * 0 + .010 * s, pow(min(v * 1.9, 1), .8)), z = mix(.064, .108 + .020 * bk, pow(min(v * 1.9, 1), .8)), dr = max(v - .42, 0) / .58, y = 1.638 + o - .050 * pow(min(v * 1.9, 1), 1.6) * (.6 + .6 * s) - (len + .10 * bk) * dr, f = o + .010 * dr * crease(a * 8 + k * 2) + .040 * dr; return [sin(a) * (r + f), y, -cos(a) * (z + f)];
	}, 110, 24, (u, v) => { const w = abs(((u * pts + .37 * sin(u * 17 + k)) % 1 + 1) % 1 - .5) * 2; return [clamp((v - .50 + (w - .55) * .55) / .42, 0, 1) * .95, 0]; }, p => [p[0], .12, p[2]]);
	}
	if (want('top')) M.cloth.push(mesh(bent(t), 180));
	if (!only) for (const q of ['R', 'L']) sleeve(frame(J['sh' + q], J['el' + q], norm(add3(W, [0, 0, .01]))), q);
	// the great tails: they leave his waist and go with the wind
	const G = P.gravity, wide = P.spread, way = (a, w, d, o) => { const f = bendWay([sin(a), 0, -cos(a)], 1.04), h = norm([f[0], 0, f[2]]); return norm(add3(mul(h, o * wide), [0, -d * G, 0], mul(W, w * gale))); };
	const flow = (a, l) => { const b0 = bend(coatAt(a, 1.105, .008)), b1 = bend(coatAt(a, 1.040, .020)), p1 = add3(b1, mul(way(a, .30, 1.0, 1.2), l * .26)), p2 = add3(p1, mul(way(a, .75, .85, .7), l * .32)), p3 = add3(p2, mul(way(a, 1.25, .40, .25), l * .42)); return [b0, b1, p1, p2, p3].map(p => [p[0], max(p[1], .05), p[2]]); };
	const tails = (a0, a1, l, N, seed, o = {}) => {
		const n = o.ribs || 11, ribs = []; for (const r of P.over) if (o.over) ribs.push([bend(coatAt(r[0], 1.105, .008)), bend(coatAt(r[0], 1.045, .022)), ...r.slice(1)]);
		for (let i = 0; i <= n; i++) { const a = mix(o.over && P.over.length ? 1.7 : a0, a1, i / n); ribs.push(flow(a, l * (1 + .16 * sin(i * 2.4 + seed)))); }
		const raw = (u, v) => curve(ribs.map(r => curve(r, v)), u), len = Array.from({ length: N }, (_, i) => .74 + .26 * abs(sin(i * 2.7 + seed)));
		sheet(c, (u, v) => { const e = .004, p = raw(u, v), nn = V.cross(sub(raw(min(u + e, 1), v), raw(max(u - e, 0), v)), sub(raw(u, min(v + e, 1)), raw(u, max(v - e, 0)))), q = V.len(nn) > 1e-9 ? norm(nn) : [0, 0, 1], am = (.005 + .030 * pow(v, .7)) * min(v * 4, 1) * (o.amp || 1), w = u * (o.folds || 17) + seed + .9 * sin(v * 2.2 + u * 5); return add3(p, mul(q, am * (crease(w) * .55 + drift(u * 11 + seed, v * 3) * .9) + (o.off || 0) * min(v * 5, 1))); }, Math.round((o.nu || 220) * (only ? .45 : 1)), only ? 34 : 80, (u, v) => {
			const k = u * N + .25 * sin(v * 5 + u * 20), i = clamp(Math.floor(k), 0, N - 1), x = abs(k - i - .5) * 2, v0 = (o.tear || .50) + .10 * sin(i * 4.1 + seed), s = clamp((v - v0) / (len[i] - v0), 0, 1), room = pow(1 - s, .62); return [v < v0 ? 0 : clamp(.5 + (x - room) * 1.5, 0, 1) * clamp((v - v0) * 9, 0, 1), o.turned && o.turned(u) ? 1 : 0];
		}, p => [p[0] - S0[0], 0, p[2] - S0[2]]);
	};
	if (want('tails')) {
	tails(.62, TAU - .62, POSE === 'run' ? 1.15 : POSE === 'hunt' ? 1.42 : 1.12, 8, 1.3, { over: true, tear: .56 });
	tails(1.5, TAU - 1.1, POSE === 'run' ? .86 : .84, 7, 4.6, { off: .018, nu: 150, folds: 13, amp: .8, ribs: 8 });   // a shorter layer over it
	}
	if (only === 'flapL') tails(-1.50, -.78, .56, 3, 2.2, { nu: 90, folds: 4, amp: .5, ribs: 4, turned: u => u > .62 }); if (only === 'flapR') tails(.78, 1.50, .52, 3, 5.2, { nu: 90, folds: 4, amp: .5, ribs: 4, turned: u => u < .38 });   // (your own view: beside your thighs, the front edge folded back, red)
	if (!only) tails(-1.15, -.10, POSE === 'run' ? .62 : .58, 3, 2.2, { nu: 50, folds: 5, amp: .6, ribs: 4 }); if (!only && POSE !== 'hunt') tails(.10, 1.15, .52, 3, 5.2, { nu: 50, folds: 5, amp: .6, ribs: 4 });
	if (!only) {
	// long strips off his back and shoulders
	for (const [p, l, w, lift, k] of [[[-.085, 1.600, .070], 1.10, .062, .16, 0], [[-.120, 1.560, .085], .92, .052, -.04, 1.7], [[-.040, 1.610, .085], 1.30, .044, .30, 3.1], [[-.130, 1.500, .100], .74, .040, -.20, 4.4], [[.070, 1.590, .085], .82, .038, .10, 5.5]]) {
		const a = bend(p), d = norm(add3(W, [0, lift, 0], mul(bendWay([p[0] * 3, 0, .5], 1.58), .25))), s0 = norm(V.cross(d, [0, 1, 0])), up = V.cross(s0, d);
		sheet(c, (u, v) => { const q = add3(a, mul(d, l * gale * v), mul(up, .050 * sin(v * 6.5 + k) * v * 1.3 - .10 * v * v), mul(s0, .045 * sin(v * 5 + k * 2) * v)), tw = .35 + .9 * sin(v * 3.6 + k), x = (u - .5) * 2 * w * (1 - .45 * v); return add3(q, mul(up, x * cos(tw)), mul(s0, x * sin(tw) + .006 * crease(u * 6 + k))); }, 10, 60, (u, v) => { const x = abs(u - .5) * 2, s = clamp((v - .25) / .75, 0, 1); return [clamp(.5 + (x - pow(1 - s, .55) * (1 + .25 * sin(v * 23 + k))) * 1.3, 0, 1) * min(v * 8, 1), 0]; }, () => add3(mul(s0, .9), mul(up, .2)));
	}
	}
	if (only !== 'top') M.cloth.push(mesh(c, 180));
	if (!upper) return;
	// one shoulder only: three steel blades laid back
	for (const [p, d, l, w] of [[[.118, 1.575, -.060], [.42, .10, 1], .200, .034], [[.146, 1.556, -.050], [.42, -.10, 1], .180, .030], [[.160, 1.528, -.040], [.34, -.28, 1], .150, .025]]) shard({ at: q => bend(q), way: n => bendWay(n, 1.55) }, p, d, l, w, [-.75, 1, 0], { teeth: 2, bend: [0, .10, 0] });
	for (const q of [1, -1]) chain(sag(bend(coatAt(q * .62, 1.56, .012)), bend(coatAt(q * 1.45, 1.53, .036)), .035), .8);
}
function perch() {   // (only for the picture's pose) a broken spire to stand on
	const top = J.anR[1] - .1225; return solid(p => { const q = [p[0] - .27, p[1], p[2] + .47], h = (top - p[1]), w = .105 + h * .26, r = max(abs(q[0]) * .92 + abs(q[2]) * .30, abs(q[2]) * .80 + abs(q[0]) * .25) - w, ledge = max(abs(h - .10) - .022, r - .030), ledge2 = max(abs(h - .34) - .030, r - .035); return max(min(max(r, -h), ledge, ledge2) + .020 * (noise(p[0] * 16, p[1] * 16, p[2] * 16) - .5) + .012 * (noise(p[0] * 45, p[1] * 45, p[2] * 45) - .5), p[1] - top, -p[1] - .02); }, [-.10, -.03, -.90], [.62, .62, -.06], .012);
}
if (require.main !== module) { module.exports = { P, J, M, K, add, addT, wire, along, curve, blade, rod, collar, hinge, shard, chain, sag, gear, join, thigh, shin, boot, upperArm, foreArm, torso, head, coat, sleeve, flesh }; return; }
torso(); const eyes = head(); legs(); arms(); coat();
const out = { suit: flesh() }; for (const k of Object.keys(M)) out[k] = join(M[k]); out.eyes = eyes; if (POSE === 'hunt') out.perch = perch();
for (const [k, m] of Object.entries(out)) m.C = m.C.map(c => [k === 'eyes' ? 0 : c[0] || 0, 1, k === 'cloth' ? (c[2] || 0) : 0, 0]);
shade(Object.values(out)); let tris = 0, bad = 0; const js = { mesh: {}, hands: HANDS };
for (const [k, m] of Object.entries(out)) { for (const c of m.C) c[1] = k === 'cloth' ? .45 + .55 * c[1] : max(c[1], .14); m.P.forEach((p, i) => { if (![...p, ...m.N[i]].every(Number.isFinite)) { bad++; m.P[i] = [0, 1, 0]; m.N[i] = [0, 1, 0]; } }); tris += m.idx.length / 3; js.mesh[k] = { p: m.P.flat().map(x => +x.toFixed(5)), n: m.N.flat().map(x => +x.toFixed(4)), uv: m.UV.flat().map(x => +x.toFixed(4)), c: m.C.flat().map(x => +x.toFixed(3)), i: m.idx }; }
console.log(POSE, 'triangles', tris, 'bad points', bad); require('fs').writeFileSync((process.argv[3] || '.') + '/' + POSE + '.json', JSON.stringify(js));
