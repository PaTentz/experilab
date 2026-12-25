// Keres's arms: over each shoulder one compact cap of armour that runs out into one blade, out and back; a pale upper arm, a black elbow with a point, a forearm under four black shards
// with light in the gaps between them, the largest standing up past her elbow; her wrist is free.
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
// Those faces cut smaller (no side longer than `fine`): flat, or bent by `bend` (then `flat` says where a corner is before it's bent). A side is halved by its own length alone, so
// the two faces it lies between halve it alike: else there are cracks, and in them the comic draws rings of dots.
const cut = (tris, fine, bend, flat) => {
	const out = [], halve = (p, q) => { const m = mul(add3(p[0], q[0]), .5); return [m, bend ? bend(...m) : m]; }, long = (p, q) => len(sub(q[1], p[1])) > fine;
	const go = (a, b, c) => {
		const s = [long(a, b), long(b, c), long(c, a)], many = s.filter(x => x).length;
		if (!many) return out.push([a[1], b[1], c[1]]);
		if (many === 1 && !s[0] || many === 2 && s[2]) return go(b, c, a);   // (turned till the sides to halve come first)
		const m = halve(a, b);
		if (many === 1) { go(a, m, c); go(m, b, c); return; }
		const n = halve(b, c);
		go(m, b, n);
		if (many === 2) { if (len(sub(n[1], a[1])) < len(sub(c[1], m[1]))) { go(a, m, n); go(a, n, c); } else { go(a, m, c); go(m, n, c); } return; }
		const o = halve(c, a);
		go(a, m, o); go(o, n, c); go(m, n, o);
	};
	for (const t of tris) go(...t.map(p => [bend ? flat(p) : p, p]));
	return out;
};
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
// ---- her forearm: a slim strong arm under black shards, few and big, no two alike. Two families: those on its back sweep up to the elbow, those on its outer side run down to the hand. Each lies close at its root,
// stands off at its point and lies half over the next one; in the gaps between them there is light. The pale shell is only a narrow broken field on its inner side.
const LOW = (() => { const f = melt(.02, sections([[-.312, .019, .019, .017, .018], [-.26, .022, .022, .020, .021], [-.18, .030, .030, .028, .029], [-.10, .037, .037, .035, .036], [-.05, .037, .037, .036, .037], [-.02, .032, .032, .032, .032], [0, .027, .027, .027, .027], [.014, .018, .018, .018, .018], [.024, .005, .005, .005, .005]])); return { f, mid: () => [0, 0], at: onto(f, () => [0, 0], .12) }; })();
// Light in a gap: a thin crooked sliver on her arm through these places [way round, height, half its width], for the shards beside it to lie over; a little brighter along its middle.
function gap(pts) {
	const one = (thin, off, tone) => {
		const b = bag(), at = i => LOW.at(pts[i][0], pts[i][1], off), row = pts.map(([, , w], i) => { const p = at(i), n = norm([p[0], 0, p[2]]), s = norm(cross(norm(sub(at(min(i + 1, pts.length - 1)), at(max(i - 1, 0)))), n)); return { n, l: add3(p, mul(s, w * thin)), r: add3(p, mul(s, -w * thin)) }; });
		for (let i = 0; i + 1 < row.length; i++) { const [A, B] = [row[i], row[i + 1]]; for (const q of [[A.l, A.r, B.r], [A.l, B.r, B.l]]) if (len(cross(sub(q[1], q[0]), sub(q[2], q[0]))) > 1e-9) put(b, q, [[0], [0], [0]], A.n); }
		return part(b, K.EMBER, { deg: 30, tone: () => tone });
	};
	return [one(1, .0012, .30), one(.42, .0018, .40)];
}
function fore() {
	const map = flat(LOW.mid, () => .036), list = [];
	const way = p => Math.atan2(p[0], -p[2]), pale = fields(map, [{ soft: false, pts: [[-2.95, -.070], [-2.30, -.052], [-1.72, -.092], [-1.72, -.150], [-1.86, -.200], [-2.30, -.250], [-2.75, -.190], [-2.98, -.132]] }]);
	list.push(form(LOW.f, [-.06, -.325, -.06], [.06, .045, .06], .0072, {
		pale,
		tone: (p, n, t) => pale(p) > -.003 ? t : p[1] > -.016 - .022 * Math.abs((way(p) * 1.1 + 9) % 1 - .5) * 2 ? .5 : .28,   // (the arm itself is plain black between the shards: they stand out from it)
		shut: .35, folds: .8, forms: .8,
	}));
	const paint = (q, tone) => ({ ...q, tone });
	// the first and largest: over the back of her forearm, torn along both sides, up past her elbow. Its root lies inside the elbow's plate however far she bends it. Corners: [way round, height, how far from the middle]
	list.push(hood([[1.25, -.200, .031], [.86, -.150, .040], [.46, -.088, .057], [.72, -.064, .049], [.22, -.022, .060], [.92, .082, .110], [1.46, .002, .072], [1.95, -.034, .058], [1.70, -.080, .050], [1.86, -.128, .042]], 5,
		[[1.26, -.140, .049], [1.18, -.060, .063], [1.02, .004, .086]], [[1.26, -.120, .026], [1.10, -.030, .034], [.95, .030, .074]], { glint: 1.1, lit: [2, 4, 5, 6], fold: 1 }));
	// the second: down her outer side, one wide slab from under the first, broken across its end: a long point behind, a short one in front
	list.push(paint(hood([[-.10, -.018, .034], [.62, -.050, .041], [.78, -.104, .041], [.32, -.240, .062], [-.36, -.128, .044], [-1.12, -.212, .058], [-1.20, -.094, .046], [-.86, -.034, .040]], 3,
		[[-.16, -.070, .0515], [.16, -.180, .053]], [[-.16, -.080, .030], [.18, -.190, .044]], { glint: 1.2, lit: [2, 5, 6], fold: 9 }), p => p[1] > -.040 ? .30 : way(p) < -.16 + max(0, min(1, (-.070 - p[1]) / .164)) * .48 ? .60 : .45));   // (light in front of its fold, darker behind it, black under her elbow's plate)
	// the third: smaller, behind on her body's side, the other way: its root at her wrist, its point over the first one's root
	list.push(hood([[2.25, -.281, .023], [1.66, -.226, .031], [1.60, -.184, .038], [2.50, -.096, .058], [3.00, -.180, .038], [2.80, -.234, .028]], 3,
		[[2.28, -.222, .039], [2.40, -.165, .050]], [[2.28, -.210, .022], [2.44, -.150, .040]], { glint: 1.1, lit: [2, 3], fold: 1 }));
	// the fourth and smallest: from under the second's broken end to her wrist
	list.push(paint(hood([[-.50, -.152, .036], [.06, -.196, .034], [.02, -.232, .032], [-.34, -.284, .0395], [-.92, -.236, .031], [-1.06, -.190, .032]], 3,
		[[-.46, -.192, .043], [-.38, -.240, .0415]], [[-.46, -.190, .022], [-.36, -.248, .029]], { glint: 1.2, lit: [2, 3], fold: 9 }), p => p[1] > -.206 ? .30 : .45));   // (black where the second lies over it)
	// the light between them
	list.push(...gap([[.80, -.112, 0], [.74, -.144, .0030], [.80, -.176, .0036], [.98, -.208, .0022], [1.14, -.236, 0]]));
	list.push(...gap([[-1.38, -.080, 0], [-1.34, -.118, .0030], [-1.22, -.156, .0036], [-1.36, -.200, 0]]));
	return carried(list, 'fore_');
}
exports.hood = hood; exports.solid = solid;
exports.build = () => ({ upper_r: upper(), fore_r: fore() });
