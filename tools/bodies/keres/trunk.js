// Keres's trunk: a hard closed cuirass (two pale plates, each folded across and folded back again toward the arm, and a black breastplate folded over the middle of them) that ends
// on her ribs; under it a black band from the breastplate's point back to each side, black ribs, a narrow waist with a pale field down each side of its middle; a strong plated back.
// Round her hips few big shapes: a wing on each side, a pod that stands off her waist and opens forward (you see the light inside); behind, where her spine ends, one arrowhead;
// and at each side one big rounded shield that rides on her thigh (piece `skirt_r`): it swings with every step and no leg goes through it.
const K = require('./kit.js'), { TRUNK } = require('./form.js');
const { S, curve, form, fields, seams, flat, shard, onto, melt, muscles, carried, both, bag, put, mesh, mix, step, smax, clamp, add3, mul, sub, norm, len, cross, lerp, sin, cos, abs, pow, PI, TAU, max, min, PLATE, PALE } = K, { ceil } = Math;
const M = S.muscle, soft = v => ({ k: v, tendon: 0 }), bell = (x, c, w) => Math.exp(-pow((x - c) / w, 2));

// her own shape: what form.js gives, drawn in at the waist, her chest flatter and filled up into one closed shell, broad muscles down from her shoulder blades
const more = muscles([
	M([.004, 1.424, -.077], [.040, 1.420, -.076], [.082, 1.420, -.056], .036, .036, .032, 0, soft(.03)),   // (one shell over her chest, no dip in its middle)
	M([.010, 1.352, -.074], [.044, 1.348, -.070], [.082, 1.352, -.046], .034, .034, .030, 0, soft(.03)),   // (...and it runs straight down into her ribs)
	M([.010, 1.290, -.052], [.040, 1.285, -.050], [.074, 1.290, -.032], .028, .030, .028, 0, soft(.03)),
	M([.050, 1.250, -.046], [.054, 1.160, -.041], [.048, 1.070, -.050], .020, .025, .022, 0, soft(.03)),   // (her belly runs over into her sides, no dip)
	M([.086, 1.470, .046], [.114, 1.390, .040], [.074, 1.240, .032], .030, .036, .020, 0, soft(.04)),       // (her back)
], true);
const slim = p => { const k = bell(p[1], 1.165, .070), s = 1 + .17 * k, flatter = p[2] < 0 ? .09 * bell(p[1], 1.41, .055) : 0; return TRUNK.f([p[0] * s, p[1], p[2] * (1 + .03 * k + flatter)]) / s; };
// Her cuirass: four planes that meet at the corner of its two folds. The fold across: over it her chest leans back to her throat, under it it turns back into her ribs. The other
// one runs down through the same corner: outside it both turn round toward her arm. (For her right side, the left one is the same.) z(x, y) = where it is, `off` ahead of it.
const sheet = (a, b, c) => { const n = cross(sub(b, a), sub(c, a)); return (x, y) => a[2] - (n[0] * (x - a[0]) + n[1] * (y - a[1])) / n[2]; };
const FOLD = [[.034, 1.384, -.120], [.090, 1.400, -.101], [.130, 1.416, -.058]], [INNER, CORNER, OUTER] = FOLD, on = (f, x, y) => [x, y, f(x, y)];
const UPPER = sheet(INNER, CORNER, [.034, 1.496, -.070]), LOWER = sheet(INNER, CORNER, [.030, 1.300, -.095]), SIDES = [on(UPPER, .080, 1.496), on(LOWER, .052, 1.312)], FACES = [UPPER, LOWER, ...SIDES.map(p => sheet(CORNER, OUTER, p))];
const CHEST = (x, y, off = 0) => [x, y, max(...FACES.map(f => f(abs(x), y))) - off];
// (it ends inside her shoulders: past .134 it would show behind the plates on her arms. Her chest is cut flat, and filled up, to just under the cuirass)
const ends = x => mix(1.300, 1.348, clamp((x - .030) / .074, 0, 1)), over = p => { const x = max(abs(p[0]), .046); return (CHEST(x, max(p[1], ends(x)), -.007)[2] - p[2]) * .8; };
const block = p => max(over(p), abs(p[0]) - mix(.086, .126, step(1.22, 1.40, p[1])), (ends(abs(p[0])) - p[1]) * .7, p[1] - 1.490, p[2] - .01);
const whole = melt(.030, slim, more), bust = p => p[1] < 1.10 || p[1] > 1.62 ? whole(p) : smax(K.smin(whole(p), block(p), .012), min(over(p), p[1] - 1.250, 1.512 - p[1]), .006);
// ...and so are her shoulders, under a plate folded along its top: two planes, one ahead of the fold, one behind it
const TOP = [[.050, 1.588, .012], [.130, 1.562, .002]], up = (a, b, c) => { const n = norm(cross(sub(b, a), sub(c, a))), q = n[1] < 0 ? mul(n, -1) : n; return { far: p => K.dot(sub([abs(p[0]), p[1], p[2]], a), q), y: (x, z) => [x, a[1] - (q[0] * (x - a[0]) + q[2] * (z - a[2])) / q[1], z] }; };
const AHEAD = up(...TOP, [.080, 1.496, -.062]), BEHIND = up(...TOP, [.088, 1.508, .096]), shoulder = p => min(max(AHEAD.far(p), BEHIND.far(p)) + .009, max(abs(p[0]) - .046, -p[2] - .048), p[1] - 1.480);
const under = p => smax(bust(p), abs(p[0]) - .134, .020), BODY = p => p[1] > 1.45 ? smax(under(p), shoulder(p), .006) : under(p), T = onto(under, TRUNK.mid, .26), map = flat(TRUNK.mid, () => .100);

// which bones carry a height of her trunk
const bends = [['pelvis', 'waist', p => step(1.03, 1.17, p[1])], ['waist', 'chest', p => step(1.17, 1.36, p[1])], ['chest', 'head', p => step(1.585, 1.64, p[1])]];
const along = p => p[1] < 1.17 ? bends[0] : p[1] < 1.40 ? bends[1] : bends[2], by = y => along([0, y, 0]);

// A plate that stands free of her: ring = its corners (places in space, one after the other round it), ridge = the fold over its middle. Inside the ring its border is cut
// off slanting: o.cut wide, o.high high. hub: a place inside her (its outside looks away from it). shut: its inside is closed too (else it glows, as every open plate);
// lip: how wide its inside is dark along its border; crease: 0 = no line along the fold; tone: its paint, if it isn't that of `facets`
const near = (ridge, p) => { let b = ridge[0], d = 9; for (let i = 0; i + 1 < ridge.length; i++) { const e = sub(ridge[i + 1], ridge[i]), t = clamp(K.dot(sub(p, ridge[i]), e) / K.dot(e, e), 0, 1), q = lerp(ridge[i], ridge[i + 1], t), l = len(sub(q, p)); if (l < d) { d = l; b = q; } } return b; };
function plate(ring, ridge, o = {}) {
	const hub = o.hub, cut = o.cut ?? .012, high = o.high ?? .006, th = o.th ?? .006, b = bag(), N = ring.length, tris = [], away = c => norm(sub(c, typeof hub === 'function' ? hub(c) : hub));
	const inner = ring.map(p => { const q = near(ridge, p), d = len(sub(q, p)), a = lerp(p, q, min(cut / d, .45)); return add3(a, mul(away(a), high)); });
	for (let i = 0; i < N; i++) { const j = (i + 1) % N; if (len(sub(ring[i], inner[j])) < len(sub(ring[j], inner[i]))) tris.push([ring[i], ring[j], inner[j]], [ring[i], inner[j], inner[i]]); else tris.push([ring[i], ring[j], inner[i]], [ring[j], inner[j], inner[i]]); }
	const close = r => { let k = 0, d = 9; inner.forEach((q, i) => { const e = len(sub(q, r)); if (e < d) { d = e; k = i; } }); return k; }, i0 = close(ridge[0]), i1 = close(ridge[ridge.length - 1]);
	for (const way of [1, -1]) {
		const c = [inner[i0]]; let i = i0; do { i = (i + way + N) % N; c.push(inner[i]); } while (i !== i1);
		const far = l => { const d = [0]; for (let q = 1; q < l.length; q++) d.push(d[q - 1] + len(sub(l[q], l[q - 1]))); return d.map(x => x / (d[d.length - 1] || 1)); }, a = far(c), r = far(ridge); let x = 0, y = 0;
		while (x < c.length - 1 || y < ridge.length - 1) { if (y >= ridge.length - 1 || (x < c.length - 1 && a[x + 1] < r[y + 1] - 1e-9)) { tris.push([ridge[y], c[x], c[x + 1]]); x++; } else { tris.push([ridge[y], c[x], ridge[y + 1]]); y++; } }
	}
	const fine = o.fine ?? .048, face = (A, B, C, back) => {
		const n = max(ceil(max(len(sub(A, B)), len(sub(B, C)), len(sub(C, A))) / fine), 1), g = (i, j) => { const p = add3(A, mul(sub(B, A), i / n), mul(sub(C, A), j / n)); return back ? sub(p, mul(away(p), th)) : p; };
		for (let i = 0; i < n; i++) for (let j = 0; j < n - i; j++) for (const t of [[g(i, j), g(i + 1, j), g(i, j + 1)], j < n - i - 1 && [g(i + 1, j), g(i + 1, j + 1), g(i, j + 1)]]) if (t && len(cross(sub(t[1], t[0]), sub(t[2], t[0]))) > 1e-8) { const w = away(mul(add3(...t), 1 / 3)); put(b, t, [[0], [0], [0]], back ? mul(w, -1) : w); }
	};
	for (const t of tris) { face(...t); if (o.shut) face(...t, true); }
	if (!o.shut && o.lip !== 0) for (let i = 0; i < N; i++) { const j = (i + 1) % N, [p, q] = [i, j].map(k => { const c = near(ridge, ring[k]), d = len(sub(c, ring[k])); return lerp(ring[k], c, min((o.lip ?? .010) / d, .5)); }); face(ring[i], ring[j], q, true); face(ring[i], q, p, true); }
	const cutUp = (p, q) => { const n = max(ceil(len(sub(p, q)) / .018), 1); return Array.from({ length: n + 1 }, (_, i) => lerp(p, q, i / n)); }, mid = lerp(ridge[0], ridge[ridge.length - 1], .5), lines = [], g = o.glint ?? 1;
	for (let i = 0; i < N; i++) {
		const p = ring[i], q = ring[(i + 1) % N], l = cutUp(p, q), e = norm(sub(lerp(p, q, .5), mid));
		for (let k = 0; k + 1 < l.length; k++) put(b, [l[k], l[k + 1], sub(l[k + 1], mul(away(l[k + 1]), th)), sub(l[k], mul(away(l[k]), th))], [[0], [0], [0], [0]], sub(l[k], mid));
		lines.push({ pts: l, w: g * mix(.0008, .0020, step(-.7, .7, e[1] * .8 + .3 * abs(e[0]))) });
	}
	if (ridge.length > 1 && o.crease !== 0) lines.push({ pts: ridge.slice(1).flatMap((p, i) => cutUp(ridge[i], p)), w: g * .0011 });
	return { m: mesh(b, o.deg ?? 10), mat: o.mat ?? PLATE, moves: o.moves, lines, ...calm, tone: o.tone ?? facets };
}

// The paint of her plates: each facet one flat tone, as if light fell from high up, a little from one side, on her back as on her front.
const facets = (p, n) => { const l = -.42 * n[0] + .72 * n[1] + .55 * abs(n[2]); return clamp(.46 + .52 * (l - .38), .20, .63); };

const calm = { shut: .42, folds: 0, forms: 0 };   // (how much ink their hollows get: only where they go under each other)

// An outline of soft lines that meet in sharp corners.
const path = (...runs) => ({ pts: runs.flatMap(r => r.length > 2 ? curve(r).slice(0, -1) : [r[0]]), soft: false });
function skins() {
	const pale = fields(map, [
		path([[.36, 1.186], [.62, 1.222], [1.04, 1.274]], [[1.04, 1.274], [.88, 1.196], [.62, 1.122], [.33, 1.040]], [[.33, 1.040], [.24, 1.112], [.36, 1.186]]),   // down each side of her belly, from under her ribs to a point beside the narrow plate
		path([[2.76, 1.400], [2.40, 1.460], [1.92, 1.440], [1.76, 1.330]], [[1.76, 1.330], [1.86, 1.225], [2.16, 1.160], [2.62, 1.112]], [[2.62, 1.112], [2.54, 1.190], [2.68, 1.280], [2.76, 1.400]]),   // under her shoulder blades, down to a point at her waist
	], { both: true });
	const how = { pale, ink: seams(map, [{ pts: [[1.30, 1.290], [1.42, 1.210], [1.36, 1.120]], w: .0010 }], { both: true }), tone: (p, n, t) => pale(p) > 0 ? clamp(.50 + .34 * (-.30 * n[0] + .80 * n[1] + .45 * abs(n[2]) - .10), .42, .66) : min(t, .50) };   // (the pale fields in two clean tones, the black suit in the dark ones only)
	return [form(BODY, [-.20, .87, -.18], [.20, 1.71, .18], .0110, { ...how, moves: along })];
}
function chest() {
	const list = [], C = CHEST, back = p => [0, p[1], .02];
	// each half of her cuirass is one plate with its two folds, each of its four faces one flat tone; its lower edge lies on her ribs and rises toward her side
	const half = plate([C(.034, 1.490), SIDES[0], C(.116, 1.474), OUTER, C(.104, 1.348), SIDES[1], C(.030, 1.296), INNER], [lerp(INNER, CORNER, .08), CORNER, lerp(OUTER, CORNER, .10)], { hub: back, mat: PALE, shut: true, th: .012, cut: .004, high: .0005, crease: 0, glint: .8, fine: .06 });
	list.push(...both({ ...half, lines: half.lines.slice(0, 5), tone: p => { const z = FACES.map(f => f(abs(p[0]), p[1])); return [.61, .46, .61, .34][z.indexOf(max(...z))]; } }));
	// over its middle a black breastplate, folded along a keel, from her throat down to a point under her ribs
	const rim = [C(.040, 1.500, .009), C(.066, 1.458, .010), C(.045, 1.408, .010), C(.042, 1.384, .010), C(.032, 1.300, .008), [.018, 1.256, -.092]], other = rim.map(([x, y, z]) => [-x, y, z]).reverse();
	list.push(plate([[0, 1.508, -.078], ...rim, [0, 1.215, -.082], ...other], [[0, 1.490, -.092], [0, 1.388, -.138], [0, 1.300, -.114], [0, 1.240, -.094]], { hub: back, shut: true, cut: .007, high: .002, th: .010, glint: 1.1 }));
	// under it, on her ribs: a black band from the breastplate's point back to a point at her side
	const band = shard(T, [[.14, 1.216, .002], [.16, 1.296, .002], [.40, 1.312, .002], [.80, 1.332, .002], [1.13, 1.356, .002], [1.56, 1.374, .000], [1.18, 1.310, .005], [.75, 1.270, .006]], [[.18, 1.250, .008], [.75, 1.298, .013], [1.14, 1.332, .011], [1.42, 1.357, .004]], { th: .010, glint: .9 });
	list.push(...both({ ...band, lines: band.lines.slice(-1), tone: (p, n) => n[1] > -.10 ? .585 : .45 }));
	// over each shoulder one plate from her collarbone to her shoulder blade, folded along the top
	const shoulderRim = [AHEAD.y(.006, -.076), AHEAD.y(.084, -.066), AHEAD.y(.122, -.044), TOP[1], BEHIND.y(.126, .062), BEHIND.y(.088, .098), BEHIND.y(.036, .092), TOP[0], AHEAD.y(.034, -.036)], yoke =
		plate(shoulderRim, [lerp(...TOP, .08), lerp(...TOP, .92)], { hub: p => [p[0] * .8, 1.47, .01], shut: true, cut: .006, high: .001, th: .010, crease: 0, glint: .9, tone: (p, n) => n[2] > 0 ? .50 : .45 });
	list.push(...both({ ...yoke, lines: [1, 2].map(i => yoke.lines[i]) }));   // (dark, only its outer edge in front is pale)
	// her collar: a sharp blade round each side of her neck, highest behind her ear
	list.push(...both(plate([[.010, 1.516, -.072], [.044, 1.580, -.046], [.060, 1.622, -.008], [.058, 1.654, .034], [.040, 1.638, .058], [.007, 1.622, .070], [.010, 1.545, .084], [.060, 1.545, .052], [.066, 1.550, .002], [.046, 1.512, -.066]], [[.046, 1.548, -.058], [.067, 1.586, .000], [.064, 1.598, .040], [.042, 1.590, .066]], { hub: p => [0, p[1] - .010, .010], shut: true, cut: .006, high: .003, th: .004, crease: 0, tone: (p, n) => n[2] > .45 ? .585 : .45 })));
	// behind: her shoulder blades, each a big plate that ends in a point
	const blade = shard(T, [[PI - .22, 1.535], [2.30, 1.520], [1.90, 1.475], [2.02, 1.400], [2.50, 1.320], [PI - .20, 1.225], [PI - .16, 1.380]], [[2.72, 1.505, .014], [2.52, 1.420, .030], [2.80, 1.300, .014]], { lift: .007, fine: .030 });
	list.push(...both({ ...blade, lines: blade.lines.slice(1) }));
	list.slice(0, 5).forEach(q => q.moves = bends[1]);   // (what lies on her ribs bends as they do)
	return carried(list.map(q => ({ ...q, ...calm, tone: q.tone ?? facets, lines: q.lines.filter(l => l.pts.length < 3 || l.pts.some(p => abs(p[0]) > .034) || l.pts[0][2] < 0) })), 'chest');
}
// Down her spine: five heavy plates, each lies with its point over the next.
function spine() {
	const at = (x, h, off) => { const p = T(PI - x / .1, h, off); return [x, p[1], p[2]]; };
	return [0, 1, 2, 3, 4].map(i => {
		const y = 1.488 - i * .086, w = [.034, .040, .037, .033, .030][i], q = shard(at, [[0, y + .036, .006], [w * .8, y + .030, .006], [w, y - .014, .014], [w * .42, y - .052, .022], [0, y - .088, .026], [-w * .42, y - .052, .022], [-w, y - .014, .014], [-w * .8, y + .030, .006]], [[0, y + .030, .010], [0, y - .016, .034], [0, y - .072, .034]], { th: .010, hub: [0, y, -.2], moves: by(y) });
		return { ...q, ...calm, tone: facets, lines: q.lines.slice(-1).map(l => ({ ...l, w: .0012 })) };   // (only its fold is drawn)
	});
}
const HIP = [.066, .985, 0], hung = q => q.map(p => sub(p, HIP));   // (the lower plates are made at her hip's joint: they ride on her thigh)
function hips() {
	const list = [], hub = p => [p[0] * .3, p[1] + .02, p[2] * .2];
	// the wing: a pod round each hip that stands far off her waist, wide above with a peak at her side, slim below, open to the front
	list.push(...both(plate([[.142, 1.122, -.082], [.178, 1.150, -.030], [.208, 1.232, .050], [.164, 1.164, .094], [.106, 1.112, .122], [.092, 1.054, .134], [.106, 1.004, .148], [.126, .956, .154], [.166, 1.000, .116], [.186, 1.036, .054], [.176, 1.050, -.044], [.136, 1.074, -.080]],
		[[.164, 1.102, -.052], [.214, 1.114, .032], [.180, 1.078, .106], [.126, 1.004, .156]], { hub, cut: .013, lip: .014, crease: 0, glint: 1.5, tone: (p, n) => n[2] > .65 ? .585 : .45 })));
	// in front: a band from under each wing down to a narrow plate that hangs
	list.push(...both(plate([[.020, .992, -.102], [.064, 1.048, -.094], [.122, 1.098, -.068], [.128, 1.036, -.082], [.110, .986, -.108], [.026, .932, -.110]], [[.044, .990, -.112], [.114, 1.058, -.090]], { hub: [0, 1.02, .05], cut: .008, high: .004, shut: true, crease: 0, tone: p => p[1] > .990 + (p[0] - .044) * .97 ? .585 : .45 })));
	list.push(plate([[0, 1.076, -.092], [.026, 1.050, -.096], [.036, .990, -.110], [.018, .944, -.114], [0, .905, -.112], [-.018, .944, -.114], [-.036, .990, -.110], [-.026, 1.050, -.096]], [[0, 1.050, -.110], [0, .988, -.130], [0, .930, -.122]], { hub: [0, 1, .1], cut: .007, high: .003, shut: true }));
	// behind: where her spine ends one heavy arrowhead with two horns
	list.push(plate([[0, 1.090, .116], [.040, 1.142, .100], [.070, 1.080, .130], [.088, 1.036, .144], [.034, .982, .170], [.015, .916, .186], [0, .846, .188], [-.015, .916, .186], [-.034, .982, .170], [-.088, 1.036, .144], [-.070, 1.080, .130], [-.040, 1.142, .100]], [[0, 1.072, .144], [0, 1.024, .176], [0, .910, .197]], { hub: [0, 1, 0], shut: true, glint: 1.3 }));
	return list.map(q => ({ ...q, moves: ['pelvis', 'pelvis', () => 0] }));
}
function skirt() {
	// one big shield at the side of her hip, folded once from top to bottom, round outside, standing off her thigh below: from behind you see the light between them
	const ridge = [[.190, 1.044, .042], [.244, 1.004, .056], [.274, .952, .060], [.288, .896, .060], [.284, .846, .054], [.262, .806, .040]];
	const shield = plate(hung([[.176, 1.046, .062], [.200, .995, .080], [.220, .940, .080], [.231, .885, .080], [.236, .832, .070], [.236, .782, .034], [.238, .812, -.018], [.230, .858, -.058], [.214, .910, -.080], [.202, .970, -.086], [.184, 1.032, -.060], [.174, 1.060, -.010], [.172, 1.064, .030]]),
		hung(ridge), { hub: [0, -.06, 0], cut: .012, high: .004, th: .010, lip: .010, tone: (p, n) => n[2] > .4 ? .585 : .45 });
	const much = [.7, .7, .5, .3, 0, 0, .3, .5, .6, .7, .8, .8, .8], lines = shield.lines.map((l, i) => ({ ...l, w: i < much.length ? l.w * much[i] : .0019 }));   // (its fold is the edge you see from behind: that catches the light)
	return [{ ...shield, lines, moves: ['thigh_', 'thigh_', () => 0] }];
}
exports.build = () => ({ trunk: skins(), chest: chest(), spine: spine(), hips: hips(), skirt_r: skirt() });
