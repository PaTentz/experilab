// Ash's arms: over each shoulder one compact cap of armour that runs out into one blade, out and back; a pale upper arm, a black elbow with a point, a forearm that is pale on its outer side
// and grows into a fin behind, widest at her elbow; a cuff.
// The way round (a) an arm that hangs: outward -.55, her front -2.1, her back 1.05, toward her body 2.6. Her forearm turns with her hand: a = 0 is the back of her hand (outward when it hangs), + toward her little finger (backward).
const K = require('./kit.js');
const { S, bag, put, form, melt, muscles, sections, onto, fields, seams, flat, part, carried, step, sin, cos, pow, hypot, TAU, max, min, add3, mul, sub, norm, len, cross, dot, lerp, PLATE } = K, { ceil } = Math;
const round = (a, y, r) => [sin(a) * r, y, -cos(a) * r];   // (a place by its way round, its height and how far from the middle of the arm)
const M = S.muscle, soft = k => ({ k, tendon: 0 });

// Triangles that all wind the same way round a closed form, as faces that look out of it.
function closed(tris) {
	const way = tris.reduce((s, [a, b, c]) => s + dot(a, cross(b, c)), 0) < 0 ? -1 : 1, b = bag();
	for (const t of tris) { const n = cross(sub(t[1], t[0]), sub(t[2], t[0])); if (len(n) > 1e-10) put(b, t, [[0], [0], [0]], mul(n, way)); }
	return b;
}
// Rings of points one after another as one closed form.
function solid(rings) {
	const f = [], n = rings[0].length, mid = r => mul(r.reduce((a, b) => add3(a, b)), 1 / n);
	for (let i = 0; i + 1 < rings.length; i++) for (let k = 0; k < n; k++) { const j = (k + 1) % n, [A, B] = [rings[i], rings[i + 1]]; f.push([A[k], A[j], B[j]], [A[k], B[j], B[k]]); }
	[rings[0], rings[rings.length - 1]].forEach((r, e) => { const c = mid(r); for (let k = 0; k < n; k++) { const j = (k + 1) % n; f.push(e ? [c, r[k], r[j]] : [c, r[j], r[k]]); } });
	return closed(f);
}
// The faces between two lines of corners that start side by side and end in the same place, or side by side too (turn: wound the other way round).
function strip(c, R, turn) {
	const along = l => { const d = [0]; for (let i = 1; i < l.length; i++) d.push(d[i - 1] + len(sub(l[i], l[i - 1]))); return d.map(x => x / d[d.length - 1]); };
	const a = along(c), r = along(R), tris = [], t = (...x) => tris.push(turn ? x.reverse() : x), I = c.length - 1, J = R.length - (R[R.length - 1] === c[I] ? 2 : 1); let i = 0, j = 0;
	if (R[0] === c[0]) { t(R[1], c[0], c[1]); i = j = 1; }   // (no face lies between corners of one line only: the under side would have the same one)
	while (i < I || j < J) if (j >= J || (i < I && a[i + 1] <= r[j + 1])) { t(R[j], c[i], c[i + 1]); i++; } else { t(R[j], c[i], R[j + 1]); j++; }
	return tris;
}
// Those faces cut smaller (sides of about `fine`): flat, or bent by `bend` (then `flat` says where a corner is before it's bent).
const cut = (tris, fine, bend, flat) => tris.flatMap(([a, b, c]) => {
	const n = max(ceil(max(len(sub(b, a)), len(sub(c, a)), len(sub(c, b))) / fine), 1), [u, v, w] = bend ? [a, b, c].map(flat) : [a, b, c], r = [];
	const g = (i, j) => { const q = add3(u, mul(sub(v, u), i / n), mul(sub(w, u), j / n)); return bend ? bend(...q) : q; };
	for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) { r.push([g(i, j), g(i + 1, j), g(i, j + 1)]); if (j < n - i - 1) r.push([g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)]); }
	return r;
});
const INK = { shut: .3, folds: .3, forms: .25 };   // (how little ink gathers on a plate)
// A leaf of armour: a folded plate that runs out into a blade, closed underneath, all flat facets. Corners are [way round, height, how far from the middle]; the outline starts at its
// root, `point` = which corner is its point; ridge = its fold from root to point, under = the same fold on its underside. o.at: what a corner's three numbers mean, if not that. o.bend: it bends with what it lies on, else each facet is flat. o.glint: how strong its pale lines are, along the edges that look up or outward (o.lit: only these, by number; o.sure: these as if they looked straight up), and along its fold (0 = none; o.fold: 9 = not there).
function hood(outline, point, ridge, under, o = {}) {
	const to = o.at ?? round, back = new Map(), at = q => { const p = to(...q); back.set(p, q); return p; }, O = outline.map(at), flat = p => back.get(p), bend = o.bend && to;
	const right = O.slice(0, point + 1), left = [O[0], ...O.slice(point).reverse()], [top, low] = [ridge, under].map(r => [O[0], ...r.map(at), O[point]]);
	const tris = [...strip(right, top, false), ...strip(left, top, true), ...strip(right, low, true), ...strip(left, low, false)];
	const more = c => c.flatMap((p, i) => i + 1 < c.length ? [0, 1, 2].map(k => bend ? to(...lerp(flat(p), flat(c[i + 1]), k / 3)) : lerp(p, c[i + 1], k / 3)) : [p]);
	const g = o.glint ?? 1, mid = mul(O.reduce((a, b) => add3(a, b)), 1 / O.length), lines = [];
	if (g) O.forEach((p, i) => { if (o.lit && !o.lit.includes(i)) return; const q = O[(i + 1) % O.length], e = norm(sub(lerp(p, q, .5), mid)), up = o.sure?.includes(i) ? 1 : step(-.05, .70, e[1] * .85 + .35 * hypot(e[0], e[2])); if (up > .1) lines.push({ pts: more([p, q]), w: .0024 * g * up }); });
	if (g) lines.push({ pts: more(top.slice(o.fold ?? 2)), w: .0011 * g });
	return part(closed(cut(tris, o.fine ?? .030, bend, flat)), o.mat ?? PLATE, { deg: o.bend ? 34 : 9, lines, ...INK });
}
const OUT = -.55;
// ---- her upper arm: lean at the shoulder's edge and over the elbow, strong between
const UP = (() => {
	const rows = [[-.338, .004, .004, .004, .004], [-.333, .015, .015, .015, .015], [-.322, .022, .022, .022, .022], [-.300, .0275, .0275, .0280, .0280], [-.275, .0300, .0300, .0305, .0305], [-.250, .031, .031, .032, .032], [-.170, .035, .035, .036, .036], [-.100, .039, .039, .040, .040], [-.050, .042, .042, .043, .042], [0, .039, .039, .039, .039], [.014, .026, .026, .026, .026], [.024, .005, .005, .005, .005]];
	const f = melt(.02, sections(rows), muscles([
		M(round(-.55, -.010, .010), round(-.55, -.055, .019), round(-.55, -.125, .012), .025, .031, .012, 0, soft(.03)),   // (over her shoulder)
		M(round(-2.1, -.085, .010), round(-2.1, -.165, .018), round(-2.1, -.262, .006), .018, .030, .012, 0, soft(.03)),   // (in front)
		M(round(1.05, -.060, .010), round(1.05, -.130, .020), round(1.05, -.240, .008), .020, .028, .012, 0, soft(.03)),   // (behind)
	]));
	return { f, mid: () => [0, 0], at: onto(f, () => [0, 0], .12) };
})();
function upper() {
	const map = flat(UP.mid, () => .044), T = UP.at, list = [];
	list.push(form(UP.f, [-.075, -.345, -.075], [.075, .065, .075], .0076, {
		pale: fields(map, [{ soft: false, pts: [[-3.42, -.108], [-3.10, -.112], [-2.74, -.154], [-2.38, -.108], [-2.0, -.094], [-1.30, -.118], [-.55, -.178], [.20, -.118], [.80, -.094], [1.35, -.100], [1.62, -.110], [1.98, -.156], [2.32, -.112], [2.58, -.112], [2.36, -.150], [2.58, -.180], [2.20, -.226], [1.80, -.214], [1.30, -.205], [.80, -.246], [0, -.230], [-.72, -.250], [-1.20, -.218], [-1.86, -.258], [-2.36, -.228], [-2.90, -.250], [-3.40, -.214], [-3.16, -.172]] }]),
		tone: (p, n, t) => p[1] < -.285 ? .5 : p[1] > -.09 || p[1] < -.27 ? min(t, .55) : t,   // (no bright streaks round her joints, and one even tone where her elbow turns: no disc there)
		shut: .35, folds: .8, forms: .8, ink: seams(map, [{ pts: [[-1.55, -.112], [-1.36, -.170], [-1.52, -.232]], w: .0011 }, { pts: [[1.10, -.100], [.92, -.160], [1.10, -.206]], w: .0011 }]),
	}));
	// over her shoulder: one cap, folded from its front to a blade that goes out and back, and a little down: her elbows stand out, which turns it up again. Corners: [outward, backward, up]
	const from = (u, v, y) => [sin(OUT) * u + cos(OUT) * v, y, sin(OUT) * v - cos(OUT) * u];
	list.push(hood([[-.024, -.046, .008], [.022, -.060, -.018], [.062, -.036, -.046], [.080, .010, -.042], [.102, .046, -.036], [.136, .074, -.052], [.054, .055, -.002], [.004, .043, .010], [-.034, .026, .012], [-.044, -.008, .022]], 5,
		[[.012, -.036, .032], [.046, -.006, .040], [.086, .032, .002]], [[.010, -.010, .000], [.044, .020, -.012], [.080, .053, -.030]], { at: from, sure: [5] }));
	// a long shard that points down her arm, and where her arm meets her body, in front and behind, one more each
	list.push(hood([[-.55, -.044, .006], [-1.45, -.050, .003], [-2.10, -.070, .003], [-1.55, -.100, .004], [-1.02, -.106, .005], [-.55, -.166, .006], [-.08, -.106, .005], [.45, -.100, .004], [1.00, -.070, .003], [.35, -.050, .003]], 5, [[-.55, -.100, .014]], [[-.55, -.100, -.020]], { at: T, bend: true, fold: 1, glint: .5, lit: [] }));
	for (const [c, k] of [[-2.74, 1], [1.98, -1]]) list.push(hood([[c, -.008, .004], [c - .66 * k, -.030, .004], [c - .78 * k, -.066, .004], [c - .36 * k, -.100, .004], [c, -.142, .006], [c + .36 * k, -.096, .004], [c + .69 * k, -.060, .004], [c + .58 * k, -.026, .004]], 4, [[c, -.068, .014]], [[c, -.070, -.016]], { at: T, bend: true, fold: 1, glint: 0 }));
	// her elbow: folded along its bone, round under it so nothing shows when it bends, its point up behind her arm
	list.push(hood([[0, -.354, .018], [.80, -.341, .037], [1.32, -.317, .039], [1.72, -.282, .038], [.66, -.256, .050], [0, -.226, .064], [-.66, -.256, .050], [-1.72, -.282, .038], [-1.32, -.317, .039], [-.80, -.341, .037]], 5,
		[[0, -.332, .046], [0, -.270, .063]], [[0, -.330, .010], [0, -.264, .030]], { fold: 0, glint: .8 }));
	return carried(list, 'upper_');
}
// ---- her forearm: a strong muscle on its outer side, narrow at the wrist
const LOW = (() => { const f = melt(.02, sections([[-.312, .019, .019, .017, .018], [-.26, .022, .022, .020, .021], [-.18, .030, .030, .028, .029], [-.10, .037, .037, .035, .036], [-.05, .037, .037, .036, .037], [-.02, .032, .032, .032, .032], [0, .027, .027, .027, .027], [.014, .018, .018, .018, .018], [.024, .005, .005, .005, .005]]), muscles([M(round(-.5, -.025, .008), round(-.25, -.090, .017), round(0, -.200, .007), .018, .027, .013, 0, soft(.03))])); return { f, mid: () => [0, 0], at: onto(f, () => [0, 0], .12) }; })();
function fore() {
	const map = flat(LOW.mid, () => .036), list = [];
	list.push(form(LOW.f, [-.06, -.325, -.06], [.06, .045, .06], .0072, {
		pale: fields(map, [{ soft: false, pts: [[-1.75, -.066], [-1.05, -.040], [-.45, -.062], [.20, -.030], [.84, -.056], [1.42, -.110], [1.72, -.280], [-1.60, -.280], [-1.95, -.170]] }]),
		tone: (p, n, t) => p[1] > -.018 ? .5 : p[1] > -.028 ? min(t, .55) : t,
		shut: .35, folds: .8, forms: .8, ink: seams(map, [{ pts: [[-1.10, -.045], [-.90, -.120], [-1.12, -.180], [-.95, -.250]], w: .0011 }]),
	}));
	// a plate that lies round the back of her forearm, with one short point beside her elbow
	list.push(hood([[2.05, -.264, .004], [1.66, -.240, .004], [1.42, -.160, .005], [1.10, -.085, .006], [.72, -.020, .008], [1.40, -.018, .006], [2.30, -.018, .006], [3.05, -.050, .005], [3.35, -.125, .004], [2.80, -.220, .004]], 4,
		[[1.95, -.200, .006], [1.80, -.120, .006], [1.25, -.056, .009]], [[1.85, -.160, -.012], [1.25, -.056, -.010]], { at: LOW.at, bend: true, fold: 9, glint: .6, lit: [3] }));
	// a fin that grows out of the back of her forearm, widest beside her elbow, its root inside the elbow's plate however far she bends it. Corners: [backward, up, outward]
	list.push(hood([[.024, -.280, -.010], [.031, -.225, -.001], [.040, -.130, .005], [.050, -.040, .013], [.078, .005, .016], [.090, .070, .006], [.034, .024, -.026], [.028, -.045, -.046], [.018, -.135, -.047], [.016, -.225, -.030]], 5,
		[[.0345, -.235, -.010], [.0560, -.130, -.014], [.0762, -.040, -.012], [.0860, .012, -.006]], [[.010, -.170, -.012], [.024, -.030, -.012], [.040, .014, -.004]], { at: (b, y, o) => [b, y, -o], fold: 9, glint: .9, lit: [1, 2, 3, 4] }));
	// the cuff: one closed ring, with one point on its outer side; its rim is narrower than her hand
	{
		const n = 10, at = (y, r, dy = 0, dr = 0) => Array.from({ length: n }, (_, i) => { const a = -.15 + i / n * TAU, k = pow(max(cos(a + .15), 0), 5); return round(a, y + dy * k, r + dr * k); });
		list.push(part(solid([at(-.272, .018), at(-.266, .025, .024, .003), at(-.254, .0295, .046, .009), at(-.284, .0262, .004, .003), at(-.306, .0225), at(-.319, .0205), at(-.316, .0170)]), PLATE, { deg: 14, ...INK, lines: [{ pts: (r => [...r, r[0]])(at(-.254, .0295, .046, .009)), w: .0012 }] }));
	}
	return carried(list, 'fore_');
}
exports.hood = hood; exports.solid = solid;
exports.build = () => ({ upper_r: upper(), fore_r: fore() });
