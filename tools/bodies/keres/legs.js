// Keres's legs: heavy pale thighs, strong as a sprinter's, under a black shield on the outside; from the knee down slim and black, in a few big torn shards over each other with
// small light in the gaps, a sharp blade beside the knee, down into a heavy machine boot. From behind, 5 m away, she must read as pale thigh, jagged black shin, big boot.
const K = require('./kit.js'), { THIGH, SHIN } = require('./form.js');
const { S, muscles, melt, onto, V, curve, fields, seams, flat, shard, part, carried, bag, put, loft, mix, step, clamp, sin, cos, abs, pow, PI, TAU, max, min, sign, norm, sub, dot, hypot, atan2, table, PLATE, STEEL, EMBER, SKIN } = K;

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
	return part(b, EMBER, { deg: 60, tone: () => .30 });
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
// what is thickest over a place on her: the skin, or one of these plates (so a light lies in the gap, on the layer below, never floats)
function top(at, plates) {
	const tris = plates.flatMap(q => { const { P, idx } = q.m, o = []; for (let i = 0; i < idx.length; i += 3) o.push([P[idx[i]], P[idx[i + 1]], P[idx[i + 2]]]); return o; });
	return (a, y, off = 0) => {
		const s = at(a, y, 0), e = at(a, y, .06), d = norm(sub(e, s)); let far = 0;
		for (const [A, B, C] of tris) { const u = sub(B, A), v = sub(C, A), h = V.cross(d, v), k = dot(u, h); if (abs(k) < 1e-12) continue; const w = sub(s, A), m = dot(w, h) / k; if (m < 0 || m > 1) continue; const c = V.cross(w, u), n = dot(d, c) / k; if (n < 0 || m + n > 1) continue; far = max(far, dot(v, c) / k); }
		return s.map((x, i) => x + d[i] * (far + off));
	};
}
// An outline [way round, height, off] laid flat, in metres; which way each of its edges looks there, from the edge that starts at its first corner
const laid = q => [q[0] * .045, q[1]], turned = O => sign(O.reduce((s, q, i) => { const a = laid(q), b = laid(O[(i + 1) % O.length]); return s + a[0] * b[1] - a[1] * b[0]; }, 0));
const looks = O => { const t = turned(O); return O.map((q, i) => { const a = laid(q), b = laid(O[(i + 1) % O.length]), l = hypot(b[0] - a[0], b[1] - a[1]); return [(b[1] - a[1]) / l * t, (a[0] - b[0]) / l * t]; }); };
// The dark wall behind the broken end of a plate that stands off her (its corners from .. to): from a little inside its edge down to her skin, so only a thin rim glows and nobody looks into it.
function wall(at, O, from, to) {
	const b = bag(), way = looks(O), P = q => at(...q), into = (i, d, off) => { const p = way[(i + O.length - 1) % O.length], q = way[i], x = p[0] + q[0], y = p[1] + q[1], l = hypot(x, y), k = min(2 * d / l, 1.8 * d); return [O[i][0] - x / l * k / .045, O[i][1] - y / l * k, off]; }, g = [], h = [];
	for (let i = from; i < to; i++) { const n = max(1, Math.ceil(abs(O[i][0] - O[i + 1][0]) / .30)), q = [into(i, .010, O[i][2] - .004), into(i + 1, .010, O[i + 1][2] - .004), into(i, .045, .001), into(i + 1, .045, .001)]; for (let k = 0; k < n + (i === to - 1 ? 1 : 0); k++) { g.push(V.lerp(q[0], q[1], k / n)); h.push(V.lerp(q[2], q[3], k / n)); } }
	for (let i = 0; i + 1 < g.length; i++) put(b, [P(g[i]), P(g[i + 1]), P(h[i + 1]), P(h[i])], [[0], [0], [0], [0]], (([x, , z]) => [-x, -.02, -z])(P(g[i])));
	return part(b, PLATE, { deg: 60, shut: 0, folds: 0, forms: 0, tone: () => .30 });
}
// A torn plate: shard() for outlines with deep notches and sharp teeth. O: its corners [way round, height, off]; R: its fold, ending at the corner `tip`; teeth: the corners where it runs out thin.
// tones: [flat paint on the side of the smaller angle, on the other side of the fold]; glint: how strong the pale lines are along what looks up; cut: the edges (by their first corner) of the tear that catch light
function tear(at, O, R, o) {
	const N = O.length, th = o.th ?? .009, P = q => at(...q), far = (a, b) => V.len(sub(P(a), P(b))), area = (a, b, c) => { const [A, B, C] = [a, b, c].map(laid); return (B[0] - A[0]) * (C[1] - A[1]) - (B[1] - A[1]) * (C[0] - A[0]); };
	const top = O.reduce((b, q, i) => far(q, R[0]) < far(O[b], R[0]) ? i : b, 0), turn = turned(O), way = looks(O), tris = [];
	for (const s of [1, -1]) {   // on each side of the fold: the shortest net of triangles between it and the outline, none folded over
		const c = [O[top]]; for (let i = top; i !== o.tip;) { i = (i + s + N) % N; c.push(O[i]); }
		c.push(...R.slice(0, -1).reverse()); const best = {}, go = (i, k) => { if (k - i < 2) return [0]; const key = i * 99 + k; if (best[key]) return best[key]; let b = [1e9]; for (let j = i + 1; j < k; j++) if (area(c[i], c[j], c[k]) * turn * s > 1e-6) { const w = far(c[i], c[k]) + go(i, j)[0] + go(j, k)[0]; if (w < b[0]) b = [w, j]; } return best[key] = b; };
		const take = (i, k) => { if (k - i < 2) return; const [w, j] = go(i, k); if (w > 1e8) throw new Error('a plate that folds over: ' + JSON.stringify(O[o.tip])); tris.push([c[i], c[j], c[k]]); take(i, j); take(j, k); }; take(0, c.length - 1);
	}
	const n = max(...tris.map(t => Math.ceil(max(far(t[0], t[1]), far(t[1], t[2]), far(t[2], t[0])) / (o.fine ?? .045)))), b = bag(), none = [[0], [0], [0]], out = c => [c[0], 0, c[2]];
	for (const [A, B, C] of tris) { const g = (i, j) => P(A.map((x, k) => x + (B[k] - x) * i / n + (C[k] - x) * j / n)); for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) { const t = [g(i, j), g(i + 1, j), g(i, j + 1)]; put(b, t, none, out(t[0])); if (j < n - i - 1) { const u = [g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)]; put(b, u, none, out(u[0])); } } }
	const lines = [], mid = P(R[R.length >> 1]), side = i => Array.from({ length: n + 1 }, (_, k) => P(O[i].map((x, j) => mix(x, O[(i + 1) % N][j], k / n)))), thin = i => o.teeth.includes(i % N) ? .0015 : th;
	O.forEach((q, i) => {
		const l = side(i), m = O[i].map((x, j) => mix(x, O[(i + 1) % N][j], .5)), off = sub(P([m[0] + way[i][0] * .1, m[1] + way[i][1] * .0045, m[2]]), P(m)), inner = l.map((p, k) => sub(p, V.mul(norm(out(p)), mix(thin(i), thin(i + 1), k / n)))); for (let k = 0; k < n; k++) put(b, [l[k], l[k + 1], inner[k + 1], inner[k]], [...none, [0]], off);
		const e = norm(sub(l[l.length >> 1], mid)), up = step(-.05, .70, e[1] * .85 + .35 * abs(e[0])), cut = o.cut.includes(i); if (cut || up > .1) lines.push({ pts: l, w: cut ? .0018 : (o.glint ?? 1) * .0026 * up });
	});
	const fold = R; return { m: K.mesh(b, 12), mat: PLATE, lines, shut: .20, folds: 0, forms: 0, tone: p => { const a = o.map.of(p)[0], y = p[1]; let i = 0; while (i < fold.length - 2 && y < fold[i + 1][1]) i++; const k = clamp((y - fold[i][1]) / (fold[i + 1][1] - fold[i][1]), 0, 1), d = a - mix(fold[i][0], fold[i + 1][0], k); return o.tones[d - TAU * Math.round(d / TAU) < 0 ? 0 : 1]; } };
}
// ---- her shin: torn black shards, no two alike, each close to her at its root and standing off at its broken end; light in the gaps between them
function shin() {
	const T = LEAN.at, on = (a, y, off) => { const p = T(a, clamp(y, -.470, .010), off); return [p[0], y, p[2]]; };   // (on: also above her knee and over her foot)
	const map = flat(LEAN.mid, y => .052 - .018 * step(-.18, -.34, y)), list = [net(LEAN, rows([-.030, -.21, 7], [-.21, -.41, 6]), 18, { ink: () => .003 })];
	// Their outlines, from the lowest layer to the highest: LOW and TOE round her leg, their ends inside the boot; FRONT, CALF and SIDE, whose points hang over its edge; SIDE with the blade beside her knee; KNEE
	const LOW = [[4.98, -.200, .004], [5.02, -.350, .006], [4.56, -.386, .012], [3.95, -.384, .010], [3.40, -.378, .010], [2.95, -.384, .012], [2.40, -.390, .013], [1.95, -.384, .012], [1.50, -.370, .010], [1.46, -.280, .004], [1.70, -.215, .004], [2.40, -.190, .004], [3.30, -.160, .004], [4.20, -.150, .004]];
	const TOE = [[0, -.250, .004], [.90, -.240, .004], [1.50, -.300, .004], [1.50, -.382, .010], [1.10, -.386, .012], [.56, -.382, .010], [.06, -.390, .008], [-.52, -.382, .010], [-1.10, -.386, .012], [-1.36, -.380, .010], [-1.34, -.270, .004], [-.70, -.250, .004]];
	const FRONT = [[.02, -.100, .006], [.46, -.105, .006], [.72, -.180, .009], [.80, -.276, .020], [.34, -.292, .018], [-.52, -.396, .029], [-.84, -.324, .018], [-1.34, -.300, .012], [-1.38, -.150, .006], [-.60, -.100, .006]];
	const CALF = [[2.20, .010, .014], [2.62, -.060, .009], [3.12, -.138, .010], [3.62, -.066, .008], [4.10, -.014, .010], [4.52, -.072, .010], [4.86, -.150, .012], [4.92, -.222, .017], [4.62, -.312, .028], [3.98, -.192, .015], [3.46, -.292, .021], [3.34, -.262, .020], [2.80, -.390, .029], [2.34, -.268, .017], [1.95, -.235, .008], [1.72, -.130, .005], [1.88, -.050, .007]];
	const SIDE = [[1.24, .100, .042], [1.62, .004, .021], [1.84, -.080, .017], [2.00, -.170, .019], [2.10, -.306, .038], [1.76, -.244, .016], [1.42, -.368, .036], [1.14, -.296, .017], [.92, -.240, .011], [.82, -.140, .009], [.76, -.060, .012], [.88, .018, .022]];
	const KNEE = [[-.10, .070, .018], [.15, .030, .017], [.46, .056, .014], [.82, .006, .010], [.88, -.042, .012], [.64, -.154, .025], [.26, -.098, .019], [-.20, -.220, .028], [-.54, -.106, .018], [-.88, -.070, .013], [-.98, -.015, .010], [-.60, .026, .013]];
	// the black shadow that shards throw on what lies under them
	const under = (...above) => { const d = fields(map, above.flatMap(o => [[0, .020], [.13, .006], [-.13, .006]].map(([x, y]) => ({ pts: o.map(q => [q[0] + x, q[1] - y]), soft: false })))); return { ink: p => d(p) }; };
	// one of them: with the dark wall behind its broken end (that runs from corner `from` to corner `to`)
	const torn = (O, fold, tip, teeth, cut, [from, to], tones, o = {}) => { const R = [...fold, O[tip]], p = { ...tear(on, O, R, { map, tip, teeth, cut, tones, ...o }), ...o.part }; list.push(p, wall(on, O, from, to)); return p; };
	const low = torn(LOW, [[3.30, -.200, .006], [3.20, -.280, .009], [2.90, -.350, .013]], 6, [2, 6], [5], [1, 8], [.42, .58], { glint: .4, part: under(CALF, SIDE) });
	const toe = torn(TOE, [[.02, -.280, .008], [.02, -.330, .010], [.05, -.365, .011]], 6, [6], [5], [3, 9], [.42, .58], { glint: .4, part: under(FRONT, SIDE) });
	const front = torn(FRONT, [[.02, -.125, .012], [.02, -.200, .024], [-.14, -.290, .026], [-.36, -.352, .027]], 5, [3, 5], [4], [3, 7], [.60, .42], { part: under(KNEE, SIDE) });
	const calf = torn(CALF, [[2.36, -.050, .018], [2.60, -.130, .025], [2.78, -.230, .028], [2.80, -.330, .029]], 12, [0, 4, 8, 10, 12], [11], [7, 14], [.60, .46], { glint: .9, part: under(SIDE) });
	torn(SIDE, [[1.24, .062, .045], [1.22, -.030, .032], [1.26, -.170, .025], [1.36, -.300, .029]], 6, [0, 4, 6], [5], [2, 8], [.60, .44]);
	list.push(lined(on, [[1.24, .100, .042], [1.62, .004, .021], [1.70, -.040, .018], [.80, -.040, .014], [.88, .018, .022]], [[1.24, .062, .045], [1.23, -.010, .036]], { out: c => [c[0], 0, c[2]], fine: .2, th: .009, glint: 0 })[1]);   // (the inside of the blade)
	torn(KNEE, [[-.06, .042, .022], [0, -.010, .038], [-.05, -.080, .036], [-.15, -.160, .032]], 7, [0, 2, 5, 7], [6], [4, 9], [.44, .60]);
	// the light between them
	const lit = (below, pts, w) => list.push(ember(top(on, below), pts, w, .0015));
	lit([low], [[3.86, -.226], [3.60, -.290], [3.32, -.352]], .0048);
	lit([calf], [[1.98, -.100], [2.06, -.150], [2.16, -.215]], .0036);
	lit([toe], [[.24, -.306], [.04, -.332], [-.18, -.364]], .0042);
	return carried(list, 'shin_');
}
// ---- her boot: a heavy machine boot. A round blunt toe cap on a thick sole with a few big notches, a gap under the arch, a block of a heel that flares back with two bolts on its outer side,
// a strap with a big square buckle over the instep; at her ankle a thick roller with a toothed wheel on its outer end, over it a smooth shaft with one big round drum, behind it a spring.
// (f = how far ahead of her ankle, x = outward; the roller lies on the line her ankle turns round, so foot and shaft turn over it and nothing opens or stabs)
const FOOT_ = { moves: ['foot_', 'foot_', () => 0] }, SHAFT_ = { moves: ['shaft_', 'shaft_', () => 0] }, NONE = [[0], [0], [0], [0]], GROUND = -.1225, SEAT = -.092;
const box = e => (s, w) => w * pow(max(1 - pow(clamp(s, 0, 1), e), 0), 1 / e), blunt = box(2.7), dome = box(3);
const middle = f => table([[-.10, 0], [.04, .002], [.12, .000], [.21, -.005]], f)[0];   // (a foot is no ruler: her toes point a little inward)
// the foot under everything: [f, half as wide, how high its top]
const LAST = [[-.078, .018, -.056], [-.068, .031, -.032], [-.050, .038, -.014], [-.02, .043, .002], [.030, .046, .000], [.050, .047, -.012], [.070, .050, -.023], [.095, .054, -.035], [.125, .056, -.044]];
const upper = (f, a, off = 0) => { const [w, t] = table(LAST, f), s = sin(a), c = max(cos(a), 0), low = max(abs(a) - PI / 2, 0); return [middle(f) + sign(s) * pow(abs(s), .78) * (w + off), SEAT + (t - SEAT + off) * pow(c, .75) - low * .05, -f]; };
const TIP = .2085, capWide = f => f < .138 ? table([[.06, .0545], [.10, .0590], [.138, .0606]], f)[0] : blunt((f - .138) / (TIP - .138), .0606), capHigh = f => f < .118 ? table([[.06, .072], [.118, .0610]], f)[0] : dome((f - .118) / (TIP - .118), .0610);
const soleWide = f => f < .135 ? table([[.010, .048], [.04, .0525], [.085, .0605], [.135, .0645]], f)[0] : blunt((f - .135) / (.2130 - .135), .0645);
// a tone that is flat on each side of one sharp edge: what looks `way` more than `cut` is `hi`
const split = (way, cut, lo, hi) => { const w = norm(way); return (p, n) => dot(n, w) > cut ? hi : lo; };
// A plate: a net of places (rows of points) and its edge, `th` thick, down along -way(p). Gives { b, edges: [first row, last row, first of each row, last of each row] }
function cover(g, way, th, b = bag()) {
	const I = g.length - 1, J = g[0].length - 1, m = g[I >> 1][J >> 1], inner = p => sub(p, V.mul(norm(way(p)), th));
	for (let i = 0; i < I; i++) for (let j = 0; j < J; j++) put(b, [g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]], NONE, way(g[i][j]));
	const edges = [g[0], g[I], g.map(r => r[0]), g.map(r => r[J])]; for (const e of edges) for (let i = 0; i + 1 < e.length; i++) put(b, [e[i], e[i + 1], inner(e[i + 1]), inner(e[i])], NONE, sub(V.lerp(e[i], e[i + 1], .5), m));
	return { b, edges };
}
const net2 = (n, m, f) => Array.from({ length: n + 1 }, (_, i) => Array.from({ length: m + 1 }, (_, j) => f(i / n, j / m)));
// Something round about the line from `o` along `d`: profile = [[how far along, how far out], ...]; round(k) = how far out there, times (for teeth)
function turned2(o, d, profile, n = 20, b = bag(), up = [0, 1, 0]) {
	const z = norm(d), x = norm(V.cross(abs(dot(up, z)) > .9 ? [0, 0, 1] : up, z)), y = V.cross(z, x), way = k => { const a = (k + .5) / n * TAU, c = cos(a), s = sin(a); return x.map((v, i) => v * c + y[i] * s); }, at = ([h, r], k) => o.map((v, i) => v + z[i] * h + way(k)[i] * r);
	for (let i = 0; i + 1 < profile.length; i++) { const [p, q] = [profile[i], profile[i + 1]], nr = q[0] - p[0], nh = p[1] - q[1]; for (let k = 0; k < n; k++) put(b, [at(p, k), at(p, k + 1), at(q, k + 1), at(q, k)], NONE, V.add(V.mul(way(k + .5), nr), V.mul(z, nh))); }
	const ring = (h, r) => Array.from({ length: n + 1 }, (_, k) => at([h, r], k)); return { b, ring };
}
// A closed block: rings of points, each up its outer side and back down the inner one, the lowest first
function block(rings, b = bag()) { loft(b, rings, { caps: false }); for (const [r, d] of [[rings[0], -1], [rings[rings.length - 1], 1]]) for (let i = 0, n = r.length; i + 1 < n >> 1; i++) put(b, [r[i], r[i + 1], r[n - 2 - i], r[n - 1 - i]], NONE, [0, d, 0]); return b; }
// A flat thing on her: its middle, which way it looks, which way its length runs; q(along, across, off)
const onside = (o, n, along) => { const z = norm(n), x = norm(sub(along, V.mul(z, dot(along, z)))), y = V.cross(z, x); return (u, v, h) => o.map((c, i) => c + x[i] * u + y[i] * v + z[i] * h); };

function boot() {
	const list = [], add = (b, mat, o = {}) => { const p = part(b, mat, { deg: 28, shut: .35, folds: .10, forms: 0, ...FOOT_, ...o }); list.push(p); return p; };
	const line = (pts, w = .0014) => ({ pts, w });
	// the foot itself, dark, calm
	{ const fs = [-.078, -.074, -.064, -.045, -.020, .030, .055, .080, .110], n = 12; add(loft(bag(), fs.map(f => Array.from({ length: n + 1 }, (_, k) => upper(f, (k / n * 2 - 1) * PI / 2)))), PLATE, { deg: 40, tone: split([.5, .8, 0], .72, .45, .45) }); }
	// ---- the sole: a thick band round her foot, higher round the toe, on blocks with gaps between them
	{
		const fs = [.018, .040, .065, .090, .115, .137, .155, .171, .185, .196, .2045, .2105], outline = (y, off = 0, k = 1) => [...fs.map(f => [middle(f) + soleWide(f) * k + off, y(f), -f]), [middle(.2125), y(.2125), -.2130 - off], [middle(.2125), y(.2125), -.2130 - off], ...fs.slice().reverse().map(f => [middle(f) - soleWide(f) * k - off, y(f), -f])];
		const top = f => -.0905 + .0085 * step(.120, .165, f), b = block([outline(() => -.1100, -.002), outline(() => -.1070), outline(f => top(f) - .003), outline(top, -.0035)]), edge = outline(f => top(f) - .003);
		add(b, PLATE, { deg: 24, shut: 0, tone: (p, n) => n[1] > .5 ? .60 : n[1] < -.8 ? .30 : .42, lines: [line(edge, .0013)] });
		const lift = f => GROUND + .011 * step(.160, .2125, f), wide = (f, off) => soleWide(f) - off;
		const lug = (f0, f1, n) => { const q = Array.from({ length: n + 1 }, (_, i) => mix(f0, f1, i / n)), ring = (y, off) => [...q.map(f => [middle(f) + wide(f, off), y(f), -f]), ...q.slice().reverse().map(f => [middle(f) - wide(f, off), y(f), -f])]; add(block([ring(lift, .002), ring(() => -.106, .0005)]), PLATE, { deg: 20, tone: (p, n) => n[1] < -.5 ? .45 : .33 }); };
		lug(.018, .078, 3); lug(.090, .113, 1); lug(.125, .148, 1); lug(.160, .182, 2); lug(.194, .2110, 3);
	}
	// ---- the toe cap: one big smooth round dome
	{
		const back = a => mix(.108, .080, pow(abs(sin(a)), 1.6)), at = (u, v) => { const a = (v * 2 - 1) * PI / 2, f = back(a) + (TIP - back(a)) * sin(u * PI / 2), s = sin(a); return [middle(f) + sign(s) * pow(abs(s), .85) * capWide(f), SEAT + capHigh(f) * pow(max(cos(a), 0), .85), -f]; };
		const { b, edges } = cover(net2(9, 16, at), p => [p[0], p[1] - SEAT + .01, p[2] + .11], .008); add(b, STEEL, { deg: 40, tone: split([.25, .95, .1], .66, .33, .48), lines: [line(edges[0], .0019)] });
	}
	// ---- the heel: a block, wider and further back at the ground
	{
		const ring = (y0, y1, q) => { const fF = q[0][0], fB = q[3][0], h = f => mix(y0, y1, clamp((f - fF) / (fB - fF), 0, 1)); return [...q.map(([f, w]) => [w, h(f), -f]), ...q.slice().reverse().map(([f, w]) => [-w, h(f), -f])]; };
		const wide = [[-.012, .0540], [-.066, .0620], [-.1000, .0525], [-.1145, .0330]], less = q => q.map(([f, w], i) => [f + [.001, 0, .003, .0045][i], w - .0045]);
		const rings = [ring(GROUND, GROUND, wide), ring(-.1090, -.1090, wide), ring(-.1075, -.1075, less(wide)), ring(-.0920, -.0780, [[-.005, .0485], [-.063, .0555], [-.0940, .0465], [-.1075, .0290]]), ring(-.0820, -.0500, [[.003, .0450], [-.056, .0495], [-.0820, .0405], [-.0935, .0250]])], half = [[0, 4], [3, 5], [4, 8]];
		add(block(rings), PLATE, { deg: 14, tone: (p, n) => n[1] < -.8 ? .45 : p[1] < -.1085 ? .33 : n[1] > .7 || n[2] > .88 ? .61 : .45, lines: [...half.map(q => line(rings[1].slice(...q), .0016)), ...half.map(q => line(rings[4].slice(...q), .0015))] });
		// two bolts in a dark plate on its outer side
		const o = [.0522, -.0918, .036], n = norm([1, .05, -.125]), q = onside(o, n, [.085, .11, 1]), frame = (l, w, h) => [[-l, -w], [l, -w], [l + .001, w], [-l + .001, w]].map(([x, y]) => q(x, y, h));
		const g = bag(); loft(g, [frame(.0245, .0118, -.005), frame(.0245, .0118, .0020), frame(.0235, .0108, .0030)]); add(g, PLATE, { deg: 20, tone: () => .33, lines: [line([...frame(.0240, .0113, .0026), frame(.0240, .0113, .0026)[0]], .0011)] });
		for (const u of [-.0110, .0110]) { const r = turned2(q(u, 0, 0), n, [[.0025, .0086], [.0055, .0086], [.0070, .0068], [.0070, .0034], [.0050, .0030], [.0050, 0]], 12); add(r.b, STEEL, { deg: 25, tone: (p, k) => len3(sub(p, q(u, 0, 0)), n) < .0034 ? .30 : .60 }); }
	}
	// ---- behind her heel: a smooth round shell that stands on the block, an arch from behind
	{
		const wall = (a, y, off = 0) => { const k = clamp((y + .070) / .056, 0, 1.2), w = .0420 - .007 * k * k + off, d = .0505 - .011 * k * k + off, s = sin(a), c = cos(a), r = 1 / pow(pow(abs(s) / w, 2.3) + pow(abs(c) / d, 2.3), 1 / 2.3); return [s * r, y, .032 + c * r]; }, W = 1.85, top = a => mix(-.012, -.076, pow(abs(a) / W, 2.6));
		const { b, edges } = cover(net2(14, 3, (u, v) => { const a = (u * 2 - 1) * W; return wall(a, mix(-.086, top(a), v), .003); }), p => [p[0], .02, p[2] - .032], .020); add(b, PLATE, { deg: 40, tone: () => .33, lines: [line(edges[3], .0013)] });
	}
	// ---- over the instep: her tongue plate, the strap with its buckle
	{
		const t = cover(net2(4, 6, (u, v) => upper(mix(.034, .078, u), (v * 2 - 1) * mix(.62, .74, u), mix(.004, .006, u))), p => [p[0], .06, -.02], .008); add(t.b, PLATE, { deg: 34, tone: () => .60, lines: [line(t.edges[2], .0012), line(t.edges[3], .0012)] });
		const mid = a => .073 - .012 * a / (PI / 2), W = .0165, at = (u, v, off) => { const a = mix(-1.565, 1.565, u); return upper(mid(a) + (v * 2 - 1) * W, a, off); };
		const s = cover(net2(16, 1, (u, v) => at(u, v, abs(u - .5) > .49 ? .0020 : .0078)), p => [p[0], .03 + p[1] - SEAT, 0], .0075); add(s.b, PLATE, { deg: 34, tone: () => .32, lines: [line(s.edges[2], .0014), line(s.edges[3], .0014)] });
		const a = .74, o = upper(mid(a), a, .0078), e = 1e-2, n = norm(V.cross(sub(upper(mid(a), a + e), upper(mid(a), a - e)), sub(upper(mid(a) + .004, a), upper(mid(a) - .004, a)))), N = n[1] < 0 ? V.mul(n, -1) : n, q = onside(o, N, sub(upper(mid(a + .1), a + .1), upper(mid(a - .1), a - .1)));
		const sq = (r, h, c = .30) => [[-1, -1 + c], [-1 + c, -1], [1 - c, -1], [1, -1 + c], [1, 1 - c], [1 - c, 1], [-1 + c, 1], [-1, 1 - c]].map(([x, y]) => q(x * r, y * r, h)), g = bag(), ringed = [sq(.0225, -.009), sq(.0225, .0042), sq(.0205, .0066), sq(.0145, .0066), sq(.0135, .0030)];
		for (let i = 0; i + 1 < ringed.length; i++) for (let k = 0; k < 8; k++) { const j = (k + 1) % 8, f = [ringed[i][k], ringed[i][j], ringed[i + 1][j], ringed[i + 1][k]], c = sub(V.lerp(f[0], f[2], .5), o), flatc = sub(c, V.mul(N, dot(c, N))); put(g, f, NONE, i < 2 ? V.add(flatc, V.mul(N, .004)) : i === 2 ? N : V.mul(flatc, -1)); }
		add(g, STEEL, { deg: 20, tone: () => .60, lines: [line([...ringed[2], ringed[2][0]], .0009)] });
		const i = bag(); put(i, ringed[4], ringed[4].map(() => [0]), N); add(i, PLATE, { tone: () => .60 });
	}
	// ---- the joint: a thick roller across her ankle, a toothed wheel on its outer end
	{
		const X = [1, 0, 0], O = [0, 0, 0], streak = (p, n) => { if (n[0] < -.7) return .48; const a = atan2(p[1], -p[2]); return a > .18 && a < .62 || a > 2.50 && a < 2.92 ? .62 : a > -.10 || a < -3.02 ? .48 : .33; };
		const r = turned2(O, X, [[-.053, 0], [-.053, .0260], [-.048, .0330], [-.040, .0330], [-.040, .0350], [.012, .0350], [.012, .0390], [.046, .0390]], 20); add(r.b, STEEL, { ...SHAFT_, deg: 26, tone: streak });
		const T = 10, n = T * 4, tooth = (x, r, d) => Array.from({ length: n }, (_, k) => { const a = (k + .5) / n * TAU, m = k % 4, R = m === 1 || m === 2 ? r + d : r; return [x, sin(a) * R, -cos(a) * R]; }), g = bag();
		const rings = [tooth(.044, .036, 0), tooth(.046, .0385, .0070), tooth(.064, .0385, .0070), tooth(.0675, .0365, .0045), tooth(.0675, .0290, 0)]; for (let i = 0; i + 1 < rings.length; i++) for (let k = 0; k < n; k++) { const j = (k + 1) % n, f = [rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], m = V.lerp(f[0], f[2], .5), c = (k + 1) / n * TAU, up = [0, sin(c), -cos(c)], side = [0, cos(c), sin(c)]; put(g, f, NONE, i === 0 ? [-1, up[1], up[2]] : i === 3 ? X : i === 2 ? [1.2, up[1] + side[1] * [-1, 0, 1, 0][k % 4], up[2] + side[2] * [-1, 0, 1, 0][k % 4]] : k % 4 === 0 ? V.mul(side, -1) : k % 4 === 2 ? side : up); }
		add(g, PLATE, { deg: 24, tone: (p, n) => n[0] > .6 ? .60 : hypot(p[1], p[2]) > .0430 ? .60 : .32, shut: .2 });
		const w = turned2(O, X, [[.0670, .0295], [.0610, .0270], [.0610, 0]], 20); add(w.b, PLATE, { deg: 24, tone: () => .30 });
		const h = turned2(O, X, [[.0600, .0190], [.0690, .0190], [.0720, .0155], [.0720, 0]], 6); add(h.b, STEEL, { deg: 20, tone: (p, n) => n[0] > .9 ? .48 : n[0] > .3 ? .62 : .40 });
	}
	// ---- the shaft: smooth, narrow at her ankle, wide at its top
	const TALL = [[.008, .038, .029, .029], [.035, .043, .033, .035], [.070, .047, .038, .041], [.100, .0505, .0425, .0455], [.132, .0525, .0450, .0480]];
	const shaft = (a, y, off = 0) => { const [w, f, k] = table(TALL, y), s = sin(a), c = cos(a); return (r => [s * r, y, -c * r])(1 / pow(pow(abs(s) / w, 2.5) + pow(abs(c) / (c > 0 ? f : k), 2.5), 1 / 2.5) + off); };
	const rim = a => .119 + .006 * step(.4, 1.3, a) * step(3.6, 2.8, a) - .010 * pow(max(cos(a), 0), 3);   // (how high it ends: lower in front, higher outside)
	{
		const n = 24, ring = (y, off = 0) => Array.from({ length: n }, (_, k) => { const a = k / n * TAU; return shaft(a, typeof y === 'function' ? y(a) : y, off); }), b = bag(), rows = [ring(.012), ring(.045), ring(.080), ring(a => rim(a) - .002), ring(rim, -.002), ring(rim, -.007)];
		for (let i = 0; i + 1 < rows.length; i++) for (let k = 0; k < n; k++) { const j = (k + 1) % n, f = [rows[i][k], rows[i][j], rows[i + 1][j], rows[i + 1][k]], m = V.lerp(f[0], f[2], .5); put(b, f, NONE, i < 3 ? [m[0], 0, m[2]] : i === 3 ? [m[0], .05, m[2]] : [0, 1, 0]); }
		add(b, PLATE, { ...SHAFT_, deg: 40, tone: (p, k) => p[1] < .042 || dot(k, norm([p[0], 0, p[2]])) < 0 ? .30 : dot(k, norm([-.35, 0, 1])) > .80 ? .60 : .45, lines: [line([...rows[3], rows[3][0]], .0017)] });
		{ const g = bag(), q = [ring(rim, -.0065), ring(a => rim(a) + .0035, -.0130), ring(a => rim(a) - .0010, -.0310)]; for (let i = 0; i < 2; i++) for (let k = 0; k < n; k++) { const j = (k + 1) % n; put(g, [q[i][k], q[i][j], q[i + 1][j], q[i + 1][k]], NONE, [0, 1, 0]); } add(g, PLATE, { ...SHAFT_, deg: 60, shut: .2, tone: () => .42 }); }   // (a thick collar closes it round her leg)
		// in front: one long smooth plate, wider at its top
		const w = v => mix(.52, .80, v), g = cover(net2(4, 5, (u, v) => { const a = (u * 2 - 1) * w(v); return shaft(a, mix(.038, rim(a) + .006, v), .0045); }), p => [p[0], 0, p[2]], .007); add(g.b, PLATE, { ...SHAFT_, deg: 34, tone: () => .60, lines: [line(g.edges[2], .0014), line(g.edges[3], .0014), line(g.edges[1], .0014)] });
	}
	// on its outer side a big smooth shield, round below, with a raised corner behind
	{
		const g = cover(net2(8, 7, (u, v) => { const k = 1 - pow(1 - v, 1.6), h = 1.02 * pow(sin(PI / 2 * min(k / .62, 1)), .75) + .04, a = mix(2.08, 1.93, k) + (u * 2 - 1) * h; return shaft(a, mix(.036, rim(a) + .007 + .007 * step(2.3, 2.95, a), k), .0062); }), p => [p[0], 0, p[2]], .008); add(g.b, PLATE, { ...SHAFT_, deg: 34, tone: () => .61, lines: [line(g.edges[0], .0015), line(g.edges[1], .0015), line(g.edges[3], .0017)] });
	}
	// its big round drum, out and a little behind
	{
		const a = 1.95, d = [sin(a), 0, -cos(a)], o = [0, .084, 0], R = .036, away = p => len3(sub(p, o), d), r = turned2(o, d, [[.030, R], [.0615, R], [.0645, R - .0030], [.0645, R - .0080], [.0585, R - .0092]], 22); add(r.b, STEEL, { ...SHAFT_, deg: 26, tone: (p, n) => dot(n, d) > .8 ? .60 : .46 });
		const f = turned2(o, d, [[.0585, R - .0090], [.0585, .0210], [.0645, .0200], [.0670, .0170], [.0670, 0]], 22); add(f.b, PLATE, { ...SHAFT_, deg: 26, tone: p => away(p) > .0202 ? .30 : .61 });
		const m = turned2(o, d, [[.0665, .0085], [.0695, .0085], [.0710, .0065], [.0710, 0]], 12); add(m.b, STEEL, { ...SHAFT_, deg: 26, tone: (p, n) => dot(n, d) > .9 ? .48 : .62 });
		const g = bag(), q = onside(o, d, [0, 1, 0]), at = (c, r) => q(cos(c) * r, sin(c) * r, .0647); for (let k = 0; k < 9; k++) { const c = (j => mix(.55, 2.75, j / 9)), [u, v] = [c(k), c(k + 1)]; put(g, [at(u, .0218), at(v, .0218), at(v, .0258), at(u, .0258)], NONE, d); } add(g, EMBER, { ...SHAFT_ });
	}
	// ---- behind her ankle: a spring on a rod, from the shaft down to the heel (it is pressed together when she points her toes)
	{
		const A = [0, .090, .056], B = [0, -.040, .084], L = len(sub(B, A)), d = norm(sub(B, A)), share = p => clamp(1 - (dot(sub(p, A), d) - .034) / (L - .034 - .030), 0, 1), M = { moves: ['foot_', 'shaft_', share] };
		const s = turned2(A, d, [[-.010, 0], [-.010, .0105], [-.007, .0135], [.028, .0135], [.032, .0110], [.032, .0060]], 14, bag(), [1, 0, 0]); add(s.b, PLATE, { ...M, deg: 28, tone: () => .33 });
		const zig = []; for (let i = 0; i < 7; i++) { const h = .0335 + i * .0092; zig.push([h, .0058], [h + .0022, .0108], [h + .0050, .0108], [h + .0072, .0058]); } zig.push([L - .034, .0068]); const c = turned2(A, d, zig, 10, bag(), [1, 0, 0]); add(c.b, STEEL, { ...M, deg: 26, tone: (p, n) => len(sub(sub(p, A), V.mul(d, dot(sub(p, A), d)))) > .0095 ? .48 : .30 });
		const e = turned2(A, d, [[L - .036, .0060], [L - .036, .0115], [L, .0130]], 14, bag(), [1, 0, 0]); add(e.b, PLATE, { ...M, deg: 28, tone: () => .45 });
	}
	return list;
}
const len3 = (v, n) => len(sub(v, V.mul(n, dot(v, n)))), { len } = V;
exports.build = () => ({ thigh_r: thigh(), shin_r: shin(), boot_r: boot() });
