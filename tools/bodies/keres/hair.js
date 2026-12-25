//   node tools/bodies/keres/hair.js <folder>   writes <folder>/hair.json (hair.sh does it and saves the game's files: assets/models/keres/hair*.res)
// Keres's hair, a wild white mane drawn as a comic: strands that move (FlowingStrands), and big pointed locks along them, each an inked shape (hair.gdshader). All seen
// from her neck's joint (metres, -Z ahead, +X her right). How it lies here is how it hangs at rest: parted high on her right and thrown over to her left. Close to her
// skull, gathered at her nape, then down over the LEFT of her back in three tails with air between them (her neck, her right shoulder and the right half of her back stay
// free): a long one, a shorter one over her left shoulder that kicks out, a thin one down her spine.
const { sin, cos, PI, max, min, abs, pow, floor, round, atan2 } = Math, V = require('../sculpt.js').V, clamp = (x, a, b) => min(max(x, a), b), mix = (a, b, t) => a + (b - a) * t, smooth = t => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
let seed = 11; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const PER = 10, SKULL = [0, .128, .004], R = [.080, .104, .098], D = PI / 180, TAU = PI * 2;

// ================================================================ the strands
const spline = (list, k, t) => { const g = i => list[clamp(i, 0, list.length - 1)], [a, b, c, d] = [g(k - 1), g(k), g(k + 1), g(k + 2)]; return b.map((_, j) => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t)); };
const table = (rows, x) => { let k = 0; while (k < rows.length - 2 && x > rows[k + 1][0]) k++; const [a, ...p] = rows[k], [b, ...q] = rows[k + 1], t = clamp((x - a) / (b - a), 0, 1); return p.map((v, j) => mix(v, q[j], t)); };
// the way out of her skull there: round from the back (0) to her right (90) and her face (180), up from her ears (0) to the top (90)
const way = (turn, up) => { const a = turn * D, e = up * D; return [sin(a) * cos(e), sin(e), cos(a) * cos(e)]; };
const strands = [];
// A strand: over her skull through `on` ([round, up, metres off it], ...), then down through `free` places; held where it lies on her, less and less from there on.
function strand(on, free, o = {}) {
	const pts = [], knots = on.map(([a, e, out]) => [...way(a, e), out]);
	for (let k = 0; k + 1 < knots.length; k++) for (let j = 0; j < 10; j++) { const [x, y, z, out] = spline(knots, k, j / 10), n = V.norm([x, y, z]); pts.push(V.add(SKULL, n.map((c, d) => c * (R[d] + out)))); }
	{ const [x, y, z, out] = knots[knots.length - 1]; pts.push(V.add(SKULL, [x, y, z].map((c, d) => c * (R[d] + out)))); }
	const held = pts.length, line = [pts[held - 4], pts[held - 1], ...free];
	for (let k = 1; k + 1 < line.length; k++) for (let j = 1; j <= 12; j++) pts.push(spline(line, k, j / 12));
	const far = [0]; for (let i = 1; i < pts.length; i++) far.push(far[i - 1] + V.len(V.sub(pts[i], pts[i - 1])));
	const all = far[far.length - 1], skull = far[held - 1], p = [], h = [];
	for (let i = 0; i < PER; i++) {
		const s = all * i / (PER - 1); let k = 1; while (k < far.length - 1 && far[k] < s) k++;
		p.push(V.lerp(pts[k - 1], pts[k], clamp((s - far[k - 1]) / max(far[k] - far[k - 1], 1e-6), 0, 1)));
		h.push(s <= skull * (o.lets_go ?? .85) + 1e-6 ? 1 : max((o.keeps ?? .36) * pow(1 - clamp((s - skull * .85) / (all - skull * .85), 0, 1), o.falls ?? 1.6), o.least ?? 0));
	}
	strands.push({ p, h, out: V.norm([0, 1, 2].map(d => (p[0][d] - SKULL[d]) / R[d])), long: all }); return strands.length - 1;
}
// her parting: a line on her right, from her forehead (0) up to the front of her crown (.45); there it ends, and what is thrown over it lies on its end: one round head from behind
const parting = t => [mix(152, 36, smooth(t)), 54 + 27 * sin(PI * mix(.05, .78, t)), .011];
// The tails: how far left, how far behind her, and how wide it is to each side, by how far down from her nape (m). All of it is drawn in at her nape, over to her left: on her right you see her neck
const TAILS = {
	spine: [[0, -.008, .076, .012], [.06, -.008, .100, .012], [.16, -.004, .142, .015], [.25, -.010, .160, .016], [.36, -.022, .168, .013], [.50, -.034, .166, .005]],
	long: [[0, -.032, .092, .020], [.06, -.040, .110, .022], [.16, -.064, .146, .027], [.25, -.092, .164, .032], [.40, -.132, .170, .032], [.60, -.166, .164, .022], [.78, -.178, .150, .008]],
	shoulder: [[0, -.062, .060, .016], [.06, -.080, .090, .018], [.13, -.118, .132, .022], [.24, -.162, .158, .028], [.34, -.198, .156, .026], [.46, -.222, .150, .012]],
};
const down = (tail, side, long, o = {}) => { const last = long - .045, n = o.n ?? 5; return Array.from({ length: n }, (_, i) => { const d = mix(.055, last, pow(i / (n - 1), 1.15)), [x, z, w] = table(TAILS[tail], d); return [x + side * w, .045 - d, z + (o.in ? -.026 * (1 - d / last) : 0) + (o.off ?? 0)]; }); };
const N = .007, M = {};   // (N: how far off her skull they lie: never a hoop)
// round her head from her right to her left, each beside the next
const list = [
	// right of the parting: combed back flat over her ear and in round her nape
	['r1', [parting(.06), [114, 42, N], [90, 6, N], [68, -20, .006], [38, -40, .005], [4, -51, .004]], down('spine', 1, .58)],
	['r2', [parting(.24), [92, 48, N], [62, 12, N], [44, -20, .007], [20, -43, .005], [-3, -51, .004]], down('spine', .2, .66)],
	['r3', [parting(.36), [46, 56, .008], [32, 12, .008], [20, -20, .007], [6, -44, .005], [-9, -51, .004]], down('spine', -1, .58)],
	// over the back of her head; the first three come from before her parting and over its end
	['a1', [[108, 60, .006], [72, 80, .015], [16, 54, .011], [6, 10, .010], [-3, -20, .009], [-13, -46, .006]], down('long', .95, .68)],
	['a2', [[116, 66, .006], [104, 84, .017], [-4, 62, .012], [-8, 12, .011], [-12, -20, .009], [-20, -45, .006]], down('long', .5, .80)],
	['a3', [[124, 71, .007], [150, 86, .017], [-20, 68, .012], [-24, 14, .010], [-24, -19, .009], [-27, -44, .006]], down('long', 0, .82)],
	['a4', [parting(.45), [-38, 70, .009], [-42, 14, .010], [-36, -17, .009], [-33, -42, .007]], down('long', -.5, .76)],
	['a5', [parting(.43), [-54, 69, N], [-58, 16, .010], [-49, -15, .009], [-41, -40, .007]], down('long', -1, .66)],
	// over her left ear
	['b1', [parting(.40), [-72, 67, N], [-76, 18, .010], [-64, -11, .010], [-50, -37, .008]], down('shoulder', .7, .60)],
	['b2', [parting(.36), [-90, 66, N], [-94, 20, .010], [-80, -8, .010], [-64, -33, .008]], down('shoulder', 0, .52)],
	['b3', [parting(.31), [-108, 66, N], [-112, 21, .010], [-98, -5, .010], [-82, -28, .008]], down('shoulder', -1, .46)],
	// beside her face, down before her left shoulder, inside its cap
	['l1', [parting(.25), [-128, 64, .010], [-130, 26, .014]], [[-.098, .072, -.046], [-.104, .000, -.074], [-.106, -.110, -.112], [-.098, -.220, -.128]], { keeps: .40 }],
	['l2', [parting(.18), [-148, 60, .010], [-142, 32, .015]], [[-.090, .096, -.078], [-.094, .030, -.096], [-.086, -.050, -.118], [-.076, -.120, -.124]], { keeps: .46 }],
	['l3', [parting(.09), [174, 58, .010], [-160, 46, .014], [-142, 24, .017]], [[-.080, .110, -.090], [-.086, .060, -.104], [-.076, .000, -.112]], { keeps: .56 }],
];
list.forEach(([n, on, free, o]) => M[n] = strand(on, free, o));
// the inside of the tails: closer to her
M.u1 = strand([[8, 30, .002], [4, -8, .003], [-10, -42, .003]], down('long', .5, .70, { in: true }), { keeps: .32 });
M.u2 = strand([[-34, 30, .002], [-34, -8, .003], [-24, -40, .003]], down('long', -.5, .78, { in: true }), { keeps: .32 });
M.u3 = strand([[-80, 30, .002], [-80, -4, .003], [-60, -32, .003]], down('shoulder', .3, .60, { in: true }), { keeps: .32 });
// across her forehead: to between her eyes, outside her right one, and over to the end of her left brow
M.f1 = strand([parting(.03), [170, 48, .012], [-179, 34, .014]], [[.000, .150, -.112], [.001, .116, -.122], [.006, .084, -.124]], { keeps: .72, lets_go: .75 });
M.f2 = strand([[148, 52, .004], [140, 40, .012], [134, 26, .014]], [[.072, .150, -.076], [.080, .100, -.084], [.074, .040, -.098]], { keeps: .66, lets_go: .75 });
M.f3 = strand([parting(.08), [176, 53, .011], [-166, 42, .013], [-152, 30, .015]], [[-.054, .148, -.092], [-.065, .127, -.082]], { keeps: .76, lets_go: .8 });
// her outline on her left: three that leave all the others, out and a little up, at her ear, her shoulder and her elbow. They keep their shape
M.o1 = strand([parting(.30), [-92, 64, .012], [-98, 24, .016], [-94, 4, .018]], [[-.126, .078, .030], [-.170, .050, .046], [-.242, .076, .058]], { keeps: .55, falls: .7, least: .26 });
M.o2 = strand([parting(.38), [-70, 66, .012], [-74, 20, .015], [-66, -8, .016], [-60, -28, .014]], [[-.094, .014, .090], [-.136, -.056, .134], [-.198, -.098, .152], [-.276, -.084, .148]], { keeps: .50, falls: .7, least: .24 });
M.o3 = strand([parting(.42), [-56, 68, .011], [-60, 18, .014], [-54, -12, .014], [-46, -36, .012]], [[-.084, -.010, .116], [-.130, -.120, .164], [-.176, -.240, .180], [-.240, -.316, .170], [-.324, -.322, .152]], { keeps: .46, falls: .8, least: .22 });
const G = { back: ['r1', 'r2', 'r3', 'a1', 'a2', 'a3', 'a4', 'a5', 'b1', 'b2', 'b3', 'l1', 'l2', 'l3'].map(n => M[n]), under: [M.u1, M.u2, M.u3], f1: [M.f1], f2: [M.f2], f3: [M.f3], o1: [M.o1], o2: [M.o2], o3: [M.o3] };
const R1 = 0, R2 = 1, R3 = 2, A1 = 3, A2 = 4, A3 = 5, A4 = 6, A5 = 7, B1 = 8, B2 = 9, B3 = 10, L1 = 11, L2 = 12, L3 = 13;

// ================================================================ the locks: pointed ribbons along the strands
// The game puts each point beside its strands (strands.gdshaderinc) and makes it as wide as this there: `wide` undoes it, so a lock has the shape it has here.
const its = u => mix(.55, 1, smooth(u / .22)) * pow(max(1 - pow(u, 2.6), 0), .8);
const m = { p: [], uv: [], a: [], b: [], c: [], i: [] }, DEEP = 0, SHADE = .33, PALE = .66, BRIGHT = 1; let count = 0;
// One lock on strands `S`, `t` along them (3.4 = between the 4th and the 5th; a number, or v => ..: v = how far along the lock). o: wide (m), from / to = the part of the strand
// it goes along, off = metres off it, aside = metres to its side (for the hair over her back: toward her left; both a number or v => ..), tone, belly = where it's widest,
// root = how wide it starts, point = over how much of it that comes out of a point, sunk = how deep its root goes into the hair (m), lit = less of the shadow at its root (0 to .3),
// lies = which lie over which (0 = under all, 8 = over all), ink = how strong its edges are, n = rows (two thirds of them), line: 0 = no black line round it, hook = its end goes round to that side (+ left), so round (m), round = how far (.5 = straight out)
const fn = (f, v) => typeof f === 'function' ? f(v) : f ?? 0;
function lock(S, t, o) {
	const n = round(1.5 * (o.n ?? 24)), who = (o.lies ?? 1) + rnd(), b = o.belly ?? .36, r0 = o.root ?? .5, long = S.reduce((s, k) => s + strands[k].long, 0) / S.length, point = o.point ?? .05; count++;
	const hook = o.hook ?? 0, from = o.from ?? 0, to = min(o.to ?? 1, .985), turn = o.round ?? .72, r = abs(hook) / long, arc = r * PI * turn, c = arc / max(arc + to - r - from, .01), rows = [];
	const at = v => {   // [how far along its strands, how far aside]
		if (!hook || v < 1 - c) return [hook ? mix(from, to - r, v / (1 - c)) : mix(from, to, v), fn(o.aside, v)];
		const a = (v - 1 + c) / c * PI * turn; return [to - r + r * sin(a), fn(o.aside, v) + hook * (1 - cos(a))];   // (the last part of it goes round a circle)
	};
	for (let i = 0; i <= n; i++) {
		const v = hook ? mix(i / n, pow(i / n, 1.35), 1 - smooth(i / n)) : pow(i / n, 1.25), [u, side] = at(v), k = clamp((v - b) / (1 - b), 0, 1), w = max(o.wide * (v < b ? mix(r0, 1, sin(clamp(v / b, 0, 1) * PI / 2)) : pow(1 - k, 1.12) * (1 + 1.05 * k)) * smooth(v / point), .0003), e = .004, [u0, s0] = at(max(v - e, 0)), [u1, s1] = at(min(v + e, 1));
		const q0 = clamp(fn(t, v), 0, S.length - 1), q = min(floor(q0), max(S.length - 2, 0)), off = fn(o.off, v); rows.push({ v, u, w, a: S[q], b: S[min(q + 1, S.length - 1)], t: q0 - q, off: off - (o.sunk ?? .010) * (1 - smooth(v / .08)), side, turned: clamp(atan2(s1 - s0, (u1 - u0) * long), -2.9, 2.9) });
	}
	const ribbon = (xs, wide, last) => { const base = m.p.length / 3, c = xs.length; for (const r of rows) for (const x of xs) { m.p.push(0, 0, 0); m.uv.push(x * .5 + .5, r.u); m.a.push(r.a + r.turned / 8, r.b, r.t, who); m.b.push(r.off, r.side, wide ? r.w / max(its(r.u), .01) : 0, 1); m.c.push(o.tone ?? PALE, mix(wide ? o.lit ?? 0 : 0, 1, r.v), 0, last(r)); }
		for (let i = 0; i < n; i++) for (let j = 0; j < c - 1; j++) { const q = base + i * c + j; m.i.push(q, q + c, q + 1, q + 1, q + c, q + c + 1); } };
	ribbon(o.flat ? [-1, 1] : [-1, 0, 1], true, () => o.ink ?? 1);
	if (o.line !== 0) ribbon([-1, 1], false, r => -max(r.w, .0002));   // (the black line round it: drawn behind it, a little bigger. wide = 0: a dash's ghost has no use for it)
}
const wave = (size, turns, at, p = 1.4) => v => size * pow(v, p) * sin(turns * PI * v + at), to = (a, b, from = .2) => v => mix(a, b, smooth((v - from) / (1 - from)));
// How far off its strands: close on her skull and her nape, and further where it hangs free, each layer clear of the one under it.
const lay = (a, b) => v => mix(a, b, smooth((v - .28) / .30)), UNDER = lay(-.007, -.005), LOW = lay(.002, .008), MID = lay(.007, .016), TOP = lay(.012, .025), OUT = lay(.015, .033);
// Every tail swings as a whole, in one long bow: first a little away from the others, so there is air between them, then over to her left; each lock in it adds its own.
const swing = (first, left, from = .38, bow = 0) => v => first * sin(PI * clamp((v - .12) * 1.5, 0, 1)) + left * pow(clamp((v - from) / (1 - from), 0, 1), 1.5) + bow * v * sin(TAU * clamp((v - .30) / .70, 0, 1));
const tail = way => (t, o) => lock(G.back, t, { ...o, aside: v => way(v) + fn(o.aside, v) }), long = tail(swing(.004, .090, .38, .030)), over = tail(swing(.012, .020, .30, .022)), spine = tail(swing(.000, .040, .38, -.024)), back = tail(() => 0);
const on = { lies: 6, sunk: 0, point: .30, root: .6, lit: .16 }, base = { root: .8, point: .025, sunk: .004 };   // (one that lies on the others: it starts somewhere on them, in a long point. One of those they lie on: from her parting on)

// ---- dark between and under the tails, thin and deep: only as far as they are together
back(2.6, { wide: .034, from: .18, to: .44, off: -.014, tone: DEEP, ink: 0, point: .4, n: 10, line: 0 });
back(7.5, { wide: .046, from: .12, to: .44, off: -.012, tone: DEEP, ink: 0, point: .4, n: 10, line: 0 });
back(10.5, { wide: .050, from: .06, to: .44, off: -.008, tone: SHADE, ink: 0, point: .3, n: 10, line: 0 });
lock(G.under, to(0, .6), { wide: .046, to: .46, off: -.006, tone: DEEP, ink: 0, root: .7, n: 12 });
lock(G.under, 1, { wide: .046, to: .52, off: -.006, tone: DEEP, ink: 0, root: .7, n: 12 });
lock(G.under, 2, { wide: .046, to: .66, off: -.004, tone: SHADE, ink: .6, root: .7, n: 16, aside: swing(0, .03) });
// ---- the long tail: a shaded lock under it, one broad one down to its point, two beside it that end higher, a bright one on top, small ones that leave it
long(A2 + .6, { ...base, lies: 0, wide: .060, to: .26, off: UNDER, tone: SHADE, belly: .6, n: 8, line: 0 });
long(A3 + .2, { ...base, wide: .056, to: .76, lies: 0, off: UNDER, tone: SHADE, belly: .34, n: 28 });
long(to(A1, A1 + .6), { ...base, belly: .30, wide: .054, to: .72, lies: 2, off: LOW, tone: PALE, n: 32, lit: .09, aside: wave(-.030, 1.0, 0) });
long(to(A5 - .1, A4), { ...base, belly: .30, wide: .054, to: .84, off: LOW, tone: PALE, n: 34, lit: .04, aside: v => .040 * v * v });
long(to(A2 + .5, A3 + .1), { ...base, belly: .36, wide: .078, to: .97, lies: 4, off: MID, tone: PALE, n: 38, lit: .10, aside: wave(.030, 1.7, .2) });
long(to(A4 - .2, A3 + .5), { ...on, from: .10, wide: .038, to: .87, off: TOP, tone: BRIGHT, n: 30, aside: wave(-.060, 1.6, .3) });
long(to(A4 + .4, A5), { ...on, from: .13, wide: .034, to: .68, lies: 5, off: TOP, tone: SHADE, n: 26, aside: wave(-.050, 1.2, 0) });
long(to(A1 + .3, A1 + .1), { ...on, from: .14, wide: .030, to: .56, off: TOP, tone: PALE, n: 24, aside: v => -.070 * v * v });
// ---- the one over her left shoulder: shorter
over(B1 + .5, { ...base, wide: .054, to: .74, lies: 0, off: UNDER, tone: SHADE, n: 26, belly: .34 });
over(to(B1 - .1, B1 + .2), { ...base, lies: 2, belly: .30, wide: .052, to: .90, off: LOW, tone: PALE, n: 32, lit: .03, aside: wave(-.040, 1.1, .2) });
over(to(B2, B2 - .1), { ...base, lies: 3, lit: .07, wide: .060, to: .84, off: LOW, tone: PALE, n: 32, hook: .036, round: .74 });
over(to(B3 - .1, B3 - .4), { ...base, lies: 1, wide: .054, to: .74, off: LOW, tone: PALE, n: 30, lit: .05, aside: wave(.030, 1.4, 0) });
over(to(B2 - .6, B2 - .2), { ...on, from: .11, wide: .034, to: .66, off: TOP, tone: BRIGHT, n: 26, aside: wave(.030, 1.4, .5) });
// ---- her outline on her left
lock(G.o1, 0, { lies: 5, wide: .042, from: .10, off: .004, tone: PALE, root: .6, point: .16, lit: .10, n: 24, belly: .46 });
lock(G.o2, 0, { lies: 7, wide: .048, from: .10, off: .004, tone: PALE, root: .6, point: .16, lit: .10, n: 28, belly: .50 });
lock(G.o3, 0, { lies: 5, wide: .044, from: .12, off: .004, tone: PALE, root: .6, point: .16, lit: .10, n: 30, belly: .54 });
// ---- the thin one down her spine, out of what is combed back on her right and in round her nape
spine(R2 + .5, { ...base, wide: .046, to: .66, lies: 0, off: UNDER, tone: SHADE, n: 28, belly: .28 });
spine(to(R1 + .1, R1 + .5), { ...base, lies: 1, lit: .05, wide: .050, to: .80, off: LOW, tone: SHADE, n: 34, belly: .22, aside: wave(.02, 1.2, 0) });
spine(to(R2, R2 + .2), { ...base, lies: 3, lit: .07, wide: .050, to: .93, off: MID, tone: PALE, n: 36, belly: .24, aside: wave(-.024, 1.7, 0) });
spine(to(R3 + .1, R3 - .3), { ...base, lies: 1, lit: .07, wide: .050, to: .74, off: LOW, tone: PALE, n: 34, belly: .24, aside: v => -.02 * v * v });
// ---- beside her face, on her left
back(L1 - .4, { ...base, lies: 0, wide: .052, to: .74, off: UNDER, tone: SHADE, n: 22 });
back(to(L1, L1 - .1), { ...base, lies: 3, lit: .05, wide: .054, to: .97, off: LOW, tone: PALE, n: 30, aside: wave(.014, 1.3, 0) });
back(to(L1 + .5, L1 + .3), { ...on, from: .10, wide: .032, to: .86, off: MID, tone: BRIGHT, n: 26, aside: wave(-.020, 1.4, .2) });
back(to(L2, L2 - .1), { ...base, lies: 4, wide: .042, to: .96, off: LOW, tone: PALE, n: 26, aside: wave(-.014, 1.2, 0) });
back(to(L2 + .5, L2 + .3), { lies: 0, wide: .044, to: .86, off: UNDER, tone: SHADE, n: 24 });
back(to(L3 - .1, L3 - .3), { ...base, lies: 5, lit: .05, wide: .040, to: .97, off: LOW, tone: PALE, n: 28, aside: wave(.016, 1.3, 0) });
// ---- across her forehead: three, each to its own end; both her eyes stay free
lock(G.f1, 0, { lies: 7, wide: .034, off: .004, tone: BRIGHT, root: .7, n: 22, belly: .34, lit: .10, aside: wave(-.008, 1, 0) });
lock(G.f2, 0, { lies: 5, wide: .038, off: .002, tone: PALE, root: .7, n: 22, belly: .34 });
lock(G.f3, 0, { lies: 6, wide: .036, off: .002, tone: PALE, root: .7, n: 22, belly: .40, lit: .08 });
// ---- a few thin loose ones
back(R1 + .2, { ...on, lies: 4, wide: .018, from: .16, to: .56, off: v => .010 + .012 * v * v, tone: PALE, n: 22, aside: v => -.026 * v * v });
long(to(A4, A2), { ...on, lies: 8, wide: .018, from: .16, to: .80, off: OUT, tone: BRIGHT, n: 26, aside: wave(-.05, 1.8, .6) });

const f = (a, n) => a.map(x => +x.toFixed(n));
console.log('strands', strands.length, 'points', strands.length * PER, 'free', strands.reduce((s, q) => s + q.h.filter(h => h < 1).length, 0), 'locks', count, 'triangles', m.i.length / 3, 'longest', max(...strands.map(s => s.long)).toFixed(2), 'the middle of the ends', (strands.reduce((s, q) => s + q.p[PER - 1][1], 0) / strands.length).toFixed(3));
require('fs').writeFileSync((process.argv[2] || '.') + '/hair.json', JSON.stringify({ per: PER, points: f(strands.flatMap(s => s.p.flat()), 5), holds: f(strands.flatMap(s => s.h), 3), out: f(strands.flatMap(s => s.out), 4), mesh: { p: m.p, uv: f(m.uv, 4), a: f(m.a, 4), b: f(m.b, 4), c: f(m.c, 4), i: m.i } }));
