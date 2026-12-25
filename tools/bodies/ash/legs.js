// Ash's legs: heavy pale thighs, strong as a sprinter's, under a black shield on the outside; from the knee down one long, slim, calm black shape with a single sharp
// blade beside the knee, down to a long pointed boot on a heel. Few plates, big ones: from behind, 5 m away, she must read as pale thigh, black shin.
const K = require('./kit.js'), { THIGH, SHIN } = require('./form.js');
const { S, muscles, melt, onto, V, curve, fields, seams, flat, shard, part, carried, bag, put, loft, mix, step, clamp, sin, cos, abs, pow, PI, TAU, max, min, sign, norm, sub, dot, table, PLATE, EMBER, SKIN } = K;

// ---- her thigh, heavier than the living shape has it: a strong teardrop, widest right under her hip, on the outside and behind
const { muscle: M } = S, k = v => ({ k: v, tendon: 0 }), HEAVY = (() => {
	const f = melt(.03, THIGH.f, muscles([M([.058, .010, .004], [.068, -.110, .004], [.020, -.350, .000], .056, .066, .022, 0, k(.05)), M([.022, .000, .050], [.026, -.110, .058], [.010, -.350, .018], .056, .067, .022, 0, k(.05))]));
	return { f, mid: THIGH.mid, at: onto(f, THIGH.mid, .24) };
})();
// ...and her shin, a little leaner at the calf
const LEAN = (() => { const f = p => SHIN.f(p) + .010 * step(-.40, -.24, p[1]) * step(.02, -.06, p[1]); return { f, mid: SHIN.mid, at: onto(f, SHIN.mid, .16) }; })();
// ---- her skin as a net of rings (most of it is under armour: far fewer faces than form() gives). ys: where the rings are, from the top; n: how many points round
function net(limb, ys, n, o = {}) {
	const P = [], N = [], idx = [], e = 1e-3, f = limb.f, way = p => norm([0, 1, 2].map(k => { const a = p.slice(), b = p.slice(); a[k] += e; b[k] -= e; return f(a) - f(b); }));
	const add = (p, d) => { P.push(p); N.push(d ?? way(p)); return P.length - 1; }, face = (a, b, c) => { const w = V.cross(sub(P[b], P[a]), sub(P[c], P[a])); dot(w, N[a]) > 0 ? idx.push(a, c, b) : idx.push(a, b, c); };
	const R = ys.map((y, i) => Array.from({ length: n }, (_, k) => add(limb.at((k + (i % 2) / 2) / n * TAU, y)))), end = (r, d) => { const m = P[r[0]].map((_, k) => r.reduce((s, i) => s + P[i][k], 0) / n), c = add(m, d); r.forEach((_, k) => face(c, r[k], r[(k + 1) % n])); };
	for (let i = 0; i + 1 < R.length; i++) for (let k = 0; k < n; k++) { const a = R[i][k], b = R[i][(k + 1) % n], q = i % 2 ? 1 : 0, c = R[i + 1][(k + q) % n], d = R[i + 1][(k + q + n - 1) % n]; face(a, c, d); face(a, b, c); }
	end(R[0], [0, 1, 0]); end(R[R.length - 1], [0, -1, 0]);
	return { m: { P, N, UV: P.map(p => [p[0], p[1]]), C: P.map(() => [0, 1, 0, 0]), idx }, mat: SKIN, f, shut: .25, folds: .15, forms: .15, ...o };
}
const rows = (...q) => q.flatMap(([a, b, n], k) => Array.from({ length: n + (k === q.length - 1 ? 1 : 0) }, (_, i) => mix(a, b, i / n)));   // from a to b in n steps, then the next
// An outline of soft lines that meet in sharp corners.
const path = (...runs) => ({ pts: runs.flatMap(r => r.length > 2 ? curve(r).slice(0, -1) : [r[0]]), soft: false });
// The flat paint of her armour, a tone for each side of a fold: what looks `way` is light, what looks away from it dark, so every fold shows, from behind too.
// Most of it stays in the dark tones; top: the lightest a plate may get (over .56 is the light one).
const OUT = [.85, .55, 0], paint = (o = {}) => { const way = norm(o.way ?? OUT), much = o.much ?? .26, base = o.base ?? .40; return (p, n) => clamp(base + much * dot(n, way), .30, o.top ?? .55); };
// A plate of it.
const plate = (at, outline, ridge, o = {}) => shard(at, outline, ridge, { fine: .034, part: { shut: .20, folds: 0, forms: 0, tone: paint(o) }, ...o });
// The dark lining of a plate that stands off her, a little smaller than it: what glows inside is only a thin rim, also when a knee bends and you look right in.
function lined(at, outline, ridge, o) {
	const n = outline.length, m = k => outline.reduce((s, q) => s + (q[k] ?? .010), 0) / n, c = [ridge.reduce((s, q) => s + q[0], 0) / ridge.length, m(1), m(2) - .002], b = bag(), P = q => at(q[0], q[1], q[2]), g = outline.map(q => [mix(q[0], c[0], .20), mix(q[1], c[1], .14), max((q[2] ?? .010) - .003, .003)]), hub = at(c[0], c[1], -.03);
	g.forEach((q, i) => { const t = [P(c), P(q), P(g[(i + 1) % n])]; put(b, t, [[0], [0], [0]], sub(hub, t[0])); });
	return [plate(at, outline, ridge, o), part(b, PLATE, { deg: 60, shut: 0, folds: 0, forms: 0, tone: () => .30 })];
}
// A thin light that lies on her along these places [[a, y], ...], w half wide in its middle
function ember(at, pts, w, off = .0035) {
	const b = bag(), c = curve(pts, false, 4), q = c.map(([a, y], i) => { const k = w * pow(sin(PI * clamp(i / (c.length - 1), .0, 1)), .7), p = at(a, y, off), z = at(a, y, off + .01), u = sub(at(...c[min(i + 1, c.length - 1)], off), at(...c[max(i - 1, 0)], off)), x = norm(V.cross(norm(u), norm(sub(z, p)))); return [p, z].concat([1, -1].map(s => p.map((v, j) => v + x[j] * k * s))); });
	for (let i = 0; i + 1 < q.length; i++) put(b, [q[i][2], q[i + 1][2], q[i + 1][3], q[i][3]], [[0], [0], [0], [0]], sub(q[i][1], q[i][0]));
	return part(b, EMBER, { deg: 60 });
}

function thigh() {
	const map = flat(HEAVY.mid, y => .085), T = HEAVY.at, list = [];
	const pale = fields(map, [
		path([[-1.25, -.005], [-.50, .030], [.40, .036], [1.10, .000]], [[1.10, .000], [1.12, -.090], [.86, -.190], [.44, -.300]], [[.44, -.300], [-.20, -.346]], [[-.20, -.346], [-.66, -.290], [-1.08, -.200], [-1.42, -.100], [-1.25, -.005]]),
		path([[1.74, .040], [1.74, -.080], [1.80, -.180]], [[1.80, -.180], [1.98, -.250], [2.42, -.320], [3.00, -.386]], [[3.00, -.386], [3.74, -.300], [4.24, -.205], [4.46, -.080]], [[4.46, -.080], [3.98, .000]], [[3.98, .000], [3.32, -.018], [2.84, -.064]], [[2.84, -.064], [2.46, .000], [1.74, .040]]),
	]);
	list.push(net(HEAVY, rows([.074, .046, 3], [.046, -.39, 27], [-.39, -.492, 4]), 40, {
		pale, tone: (p, n, t) => pale(p) < 0 ? Math.min(t, .5) : t,   // (nothing light on the black between the pale and her hips)
		ink: seams(map, [{ pts: [[.30, .020], [.16, -.080], [-.20, -.190], [-.74, -.262]], w: .0010 }, { pts: [[2.84, -.064], [2.86, -.170], [2.92, -.270], [3.00, -.360]], w: .0011 }]),
	}));
	// the outside: two big plates, the upper one over the lower one, a light between them
	const out = c => [c[0] - .01, 0, c[2]], side = { way: [.35, .55, -.75], out };
	list.push(plate(T, [[1.52, -.425, .016], [1.80, -.345, .012], [1.86, -.250, .009], [1.80, -.180, .007], [1.10, -.180, .006], [.78, -.250, .007], [.74, -.350, .010], [1.00, -.425, .014]], [[1.30, -.200, .012], [1.32, -.290, .022], [1.40, -.390, .022]], { ...side, th: .016, base: .36, glint: 0 }));
	list.push(lined(T, [[1.46, -.262, .026], [1.80, -.180, .014], [1.86, -.090, .009], [1.76, -.010, .008], [1.36, .012, .008], [1.02, -.020, .008], [.84, -.090, .006], [.92, -.176, .010]], [[1.44, -.235, .034], [1.38, -.150, .034], [1.36, -.060, .020], [1.38, -.010, .012]], { ...side, th: .011, base: .40 }));
	list.push(ember(T, [[.94, -.196], [1.10, -.222], [1.34, -.256]], .0045, .019));
	// above the knee: a tall shield in front
	list.push(plate(T, [[.14, -.222], [.52, -.300, .010], [.84, -.350, .010], [.84, -.410, .010], [.45, -.440, .012], [0, -.432, .012], [-.45, -.440, .012], [-.84, -.405, .010], [-.76, -.335, .010], [-.34, -.300, .010]], [[.13, -.250, .012], [.06, -.335, .026], [0, -.420, .018]], { out, lift: .007, th: .014, top: .62, much: .34 }));
	return carried(list, 'thigh_');
}
function shin() {
	const T = LEAN.at, list = [net(LEAN, rows([-.030, -.21, 7], [-.21, -.49, 7]), 18)], out = c => [c[0], 0, c[2]], up = (a, y, off) => { const p = T(a, clamp(y, -.60, .010), off); return [p[0], y, p[2]]; };   // (up: also above the knee)
	// in front one long calm plate down to her foot, folded along the bone
	list.push(plate(T, [[0, -.050], [.62, -.070], [1.12, -.130], [1.16, -.300], [1.00, -.425], [.48, -.474], [0, -.497], [-.48, -.474], [-1.10, -.425], [-1.38, -.300], [-1.44, -.150], [-1.10, -.060], [-.50, -.060]], [[.04, -.085, .018], [.05, -.180, .026], [.03, -.320, .020], [0, -.470, .012]], { lift: .007, out }));
	// her calf: two plates that touch, the outer one folded, a slit of light between them at the top
	list.push(plate(T, [[2.24, -.010, .012], [2.80, -.075, .010], [3.22, -.150, .009], [3.42, -.240, .008], [3.30, -.360, .007], [PI, -.470, .006], [2.20, -.440, .006], [1.56, -.370, .006], [1.42, -.240, .007], [1.50, -.110, .008]], [[2.26, -.045, .014], [2.42, -.140, .022], [2.66, -.260, .016], [2.90, -.400, .008]], { out, fine: .052, way: [.55, .30, .80], base: .32, much: .22, glint: .8 }));
	list.push(plate(T, [[4.10, -.030, .008], [3.72, -.085, .008], [3.42, -.160, .008], [3.46, -.240, .007], [3.32, -.360, .006], [PI, -.470, .005], [4.00, -.440, .005], [4.86, -.370, .005], [5.02, -.240, .005], [4.80, -.100, .006]], [[4.10, -.065, .009], [4.08, -.170, .009], [3.96, -.300, .007]], { out, fine: .060, way: [-.6, .4, .3], base: .34, much: .10, glint: .4 }));
	list.push(ember(T, [[3.26, -.082], [3.32, -.130], [3.40, -.200]], .0055));
	// along the outside the longest one: from her ankle up into the blade beside her knee, the only thing that rises over it
	list.push(lined(up, [[1.24, .100, .042], [1.62, .004, .019], [1.76, -.095, .010], [1.66, -.235, .008], [1.42, -.365, .008], [1.18, -.455, .007], [.92, -.330, .008], [.64, -.180, .010], [.60, -.060, .014], [.88, .018, .022]], [[1.24, .062, .045], [1.22, -.030, .032], [1.20, -.170, .016], [1.18, -.340, .010]], { out, fine: .060, th: .009, way: [.35, .55, -.75], base: .40 }));
	// low behind it: a blade that sweeps up and back out of the ankle
	list.push(lined(T, [[PI, -.285, .045], [PI + .40, -.375, .018], [PI + .64, -.425, .008], [PI + .42, -.462, .006], [PI, -.488, .006], [PI - .42, -.462, .006], [PI - .64, -.425, .008], [PI - .40, -.375, .018]], [[PI, -.315, .043], [PI, -.380, .030], [PI, -.450, .012]], { th: .008, glint: .5 }));
	// her knee: a low cap
	list.push(plate(up, [[0, .058, .016], [.46, .030, .012], [.98, -.020, .010], [.66, -.080, .012], [0, -.128, .014], [-.66, -.080, .012], [-1.04, -.020, .010], [-.46, .030, .012]], [[0, .036, .022], [0, -.015, .036], [0, -.070, .030], [0, -.110, .018]], { hub: [0, -.03, .02], th: .012, top: .62, much: .34 }));
	return carried(list, 'shin_');
}
// ---- her boot. f = how far ahead of her ankle; her sole is 0.1225 under it. FOOT: [f, half as wide, its top, its bottom]
const FOOT = [[-.050, .016, -.024, -.052], [-.034, .028, .018, -.060], [-.008, .032, .034, -.066], [.030, .033, .014, -.078], [.065, .037, -.024, -.094], [.100, .040, -.052, -.110], [.130, .038, -.070, -.1165], [.160, .031, -.084, -.1180], [.190, .021, -.096, -.1180], [.215, .011, -.104, -.1175], [.238, .004, -.1090, -.1165], [.250, .001, -.1105, -.1135]];
const foot = (f, a, off = 0) => { const [w, t, b] = table(FOOT, f), m = mix(t, b, .60), s = sin(a), c = cos(a); return [sign(s) * pow(abs(s), .85) * (w + off), m + (c > 0 ? pow(c, 1.1) * (t - m + off) : -pow(-c, .55) * (m - b + off)), -f]; };
function boot() {
	const list = [], foots = ['foot_', 'foot_', () => 0], out = c => { const [, t, b] = table(FOOT, -c[2]); return [c[0], c[1] - mix(t, b, .85), 0]; };
	const ring = (n, at) => Array.from({ length: n }, (_, k) => at(k / n * TAU)), up = { way: [.45, .85, -.1], base: .30, much: .32 };
	{ const b = bag(); loft(b, [-.03, .0, .03, .06, .085].map(y => ring(14, a => [sin(a) * .031, y, -cos(a) * .033 + .002]))); list.push(part(b, PLATE, { deg: 50, moves: ['foot_', 'shaft_', p => step(-.03, .045, p[1])], tone: paint() })); }
	{ const b = bag(); loft(b, FOOT.map(([f]) => ring(14, a => foot(f, a)))); list.push(part(b, PLATE, { deg: 50, moves: foots, tone: () => .3 })); }
	// plates over each other down to the toe, each with its point ahead and standing a little over the next; the last is long and sharp
	const on = (a, f, off) => foot(f, a, off), scale = (a0, f0, f1, tip, w, fold, o) => plate(on, [[0, tip, .012], [-.80, f1, .011], [-w - .08, mix(a0, f1, .60), .008], [-w, a0, .004], [-.75, f0 + .008, .003], [0, f0, .003], [.75, f0 + .008, .003], [w, a0, .004], [w + .08, mix(a0, f1, .60), .008], [.80, f1, .011]], [[0, tip - .008, fold], [0, mix(f0, tip, .55), fold + .001], [0, f0 + .010, fold - .006]], { out, moves: foots, th: .010, glint: .45, ...up, ...o });
	list.push(plate(on, [[0, .247, .002], [-1.00, .205, .004], [-1.62, .150, .005], [-1.60, .112, .004], [-.75, .118, .003], [0, .112, .003], [.75, .118, .003], [1.60, .112, .004], [1.62, .150, .005], [1.00, .205, .004]], [[0, .236, .004], [0, .185, .012], [0, .125, .008]], { out, moves: foots, th: .006, ...up }));
	list.push(scale(.076, .080, .116, .152, 1.62, .017));
	list.push(scale(.036, .036, .068, .104, 1.62, .020));
	list.push(plate(on, [[0, .076, .014], [-.85, .044, .012], [-1.56, .030, .009], [-1.45, -.004, .007], [-.75, .012, .014], [0, .030, .052], [.75, .012, .014], [1.45, -.004, .007], [1.56, .030, .009], [.85, .044, .012]], [[0, .066, .020], [0, .050, .028], [0, .034, .050]], { out, moves: foots, th: .010, ...up }));
	// the heel: a big folded plate behind it, wide at its shoulders, that ends in the blade she stands on
	const lean = y => mix(.050, .004, pow(clamp((y + .1225) / .140, 0, 1), .75)), heel = (a, y, off) => { const r = mix(.008, .033, pow(clamp((y + .1225) / .100, 0, 1), .8)) + off; return [sin(a) * r, y, lean(y) + cos(a) * (r + .006)]; }, back = c => [c[0], 0, c[2] - lean(c[1])];
	list.push(plate(heel, [[0, .022, .010], [.80, -.010, .005], [1.55, -.022, .004], [1.50, -.056, .004], [1.15, -.088, .003], [0, -.1205, .004], [-1.15, -.088, .003], [-1.50, -.056, .004], [-1.55, -.022, .004], [-.80, -.010, .005]], [[0, .004, .014], [0, -.040, .018], [0, -.100, .009]], { out: back, moves: foots, th: .010, glint: .6, much: .45, base: .40 }));
	{ const b = bag(), W = [[-.066, .005, -.104, .003, -.1225], [-.058, .009, -.060, .004, -.1225], [-.038, .016, -.056, .005, -.1225], [-.016, .024, -.060, .008, -.0980], [.020, .026, -.070, .012, -.0930], [.050, .027, -.084, .016, -.0990], [.076, .030, -.096, .024, -.1130]].map(([f, w, t, lo, y]) => [[-w, t, -f], [w, t, -f], [w * .9, mix(t, y, .55), -f], [lo, y, -f], [-lo, y, -f], [-w * .9, mix(t, y, .55), -f]]); loft(b, W); list.push(part(b, PLATE, { deg: 20, moves: foots, tone: () => .33 })); }
	{ const o = [[.030, .004], [.060, .022], [.085, .036], [.110, .0400], [.140, .037], [.180, .025], [.240, .002]], b = bag(), rise = f => .024 * step(.090, .030, f), at = (y, k) => [...o.map(([f, w]) => [w * k, y + rise(f), -f]), ...o.slice().reverse().map(([f, w]) => [-w * k, y + rise(f), -f])]; loft(b, [at(-.1225, .95), at(-.1200, 1.03), at(-.1130, 1.0)]); list.push(part(b, PLATE, { deg: 20, moves: foots, tone: () => .33, lines: [at(-.1225, .95).slice(0, o.length), at(-.1225, .95).slice(o.length)].map(pts => ({ pts, w: .0012 })) })); }
	return list;
}
exports.build = () => ({ thigh_r: thigh(), shin_r: shin(), boot_r: boot() });
