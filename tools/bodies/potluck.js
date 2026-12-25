// What's in Potluck: the long arm with the knife, and all that falls out of it. (Its sack has a file of its own: potluck_sack.js.)
//   bash tools/comic/make.sh potluck
// Metres. The arm points along -Z, its elbow end at 0; the rest is made round its middle, as it lies on the floor (Y up).
const { V, tag, skin, bar, muscle, ball, hole, tube, spike, bez, join, BONE, mix } = require('../comic/kit.js');
const DEAD = 0, STEEL = 1, WOOD = 2, BONES = 3, MEAT = 4, GUT = 5, NAIL = 6, CLOTH = 7;
const m = (a, b, c, r0, r1, r2, k = .03) => muscle(a, b, c, r0, r1, r2, 0, { k, tendon: 0 }), move = (o, by, k = 1) => { o.P = o.P.map(p => V.add(V.mul(p, k), by)); return o; };
// A torn end: meat with a rim, and the bone that sticks out of it. `way` is out of it.
const stump = (at, way, r, bone) => [tag(tube([[0, 1.02], [.16, .96], [.30, .70], [.32, .02]].map(([z, k]) => V.add(at, V.mul(way, z * r))), [1.05, .98, .72, .05].map(k => k * r), 9, BONE, { ao: .8 }), MEAT), tag(tube([[.1, 0], [.55, 0], [1.0, .02], [1.02, .02]].map(([z, x]) => V.add(at, V.add(V.mul(way, z * r * 1.25), [x, 0, 0]))), [.32, .34, .30, .04].map(k => k * r), 6, BONE, { ao: 1 }), BONES)];

// ---- the arm: thin, too long, its fist shut round the handle, and a kitchen knife nobody would have in a kitchen
function blade() {
	const at = z => { const t = (-z - 1.62) / 1.18; return { top: .075 - .015 * t, low: -.135 * (1 - Math.pow(Math.max(t - .55, 0) / .45, 2.2)) + .06 * Math.pow(Math.max(t - .55, 0) / .45, 2.2) }; };
	const P = [], N = [], C = [], UV = [], idx = [], n = 9, thick = .017;
	for (const s of [1, -1]) for (let i = 0; i <= n; i++) { const z = -1.62 - 1.18 * i / n, e = at(z); for (const [y, x, nx, ny] of [[e.top, thick, 1, .25], [mix(e.top, e.low, .62), thick, 1, -.05], [e.low, .002, .93, -.36]]) { P.push([x * s * (i === n ? .3 : 1), y, z]); N.push(V.norm([nx * s, ny, i === n ? -.3 : 0])); C.push([0, 1, 0, STEEL / 10]); UV.push([0, 0]); } }
	const W = 3; for (const s of [0, 1]) for (let i = 0; i < n; i++) for (let k = 0; k < 2; k++) { const a = s * (n + 1) * W + i * W + k, b = a + W; s ? idx.push(a, b, a + 1, a + 1, b, b + 1) : idx.push(a, a + 1, b, a + 1, b + 1, b); }
	for (let i = 0; i < n; i++) { const a = i * W, b = (n + 1) * W + i * W; idx.push(a, a + W, b, b, a + W, b + W); }   // (its back)
	return { P, N, UV, C, idx };
}
function arm() {
	const flesh = skin([m([0, 0, .02], [.035, .01, -.30], [.02, -.01, -.86], .080, .098, .056), m([-.02, .05, .0], [-.045, .065, -.26], [0, .03, -.62], .05, .060, .028), ball([.0, -.045, -.03], .088), ball([-.01, .06, .0], .06), m([.02, -.01, -.82], null, [0, -.02, -1.10], .062, .058, .072), m([-.01, 0, -1.12], null, [-.01, .02, -1.26], .085, .10, .095)], .050, { id: DEAD });
	const fingers = [-1.16, -1.235, -1.31, -1.38].map((z, i) => tag(tube(bez([-.075, .055 - i * .004, z], [-.02, .16, z - .012], [.085, .06, z], 3).concat(bez([.105, .0, z + .004], [.09, -.075, z + .006], [.005, -.085, z + .010], 3)), [.040, .043, .040, .043, .046, .042, .036, .026], 6, BONE, { ao: 1 }), DEAD));
	const thumb = tag(tube(bez([-.07, -.03, -1.20], [-.13, .01, -1.34], [-.02, .105, -1.43], 4), [.044, .046, .043, .038, .022], 6, BONE, { ao: 1 }), DEAD);
	const handle = [tag(tube([[0, -.02, -1.02], [0, -.025, -1.06], [0, -.015, -1.30], [0, -.02, -1.50], [0, -.02, -1.53]], [.03, .055, .046, .052, .03], 8, BONE, { ao: 1, flat: 1.35, up: [0, 1, 0] }), WOOD), tag(tube([[0, -.02, -1.52], [0, -.02, -1.54], [0, -.02, -1.63], [0, -.02, -1.65]], [.03, .062, .058, .02], 8, BONE, { ao: 1, flat: 1.5, up: [0, 1, 0] }), STEEL)];
	return join([flesh, ...fingers, thumb, ...handle, blade(), ...stump([0, 0, .06], [0, 0, 1], .098)]);
}

// ---- what falls out
const boot = () => join([skin([m([0, -.10, .10], null, [0, .28, .13], .105, .108, .125, .05), m([0, -.125, .12], [0, -.10, -.06], [0, -.145, -.27], .100, .105, .092, .06), ball([0, -.15, .14], .095), hole([0, .24, .135], [0, .46, .14], .085, .12)], .064, { id: WOOD }), tag(tube([[0, -.215, .235], [0, -.225, .22], [0, -.225, .02], [0, -.225, -.20], [0, -.215, -.355], [0, -.20, -.37]], [.03, .098, .082, .108, .085, .03], 8, BONE, { flat: .28, up: [0, 1, 0], ao: 1 }), NAIL), ...stump([0, .20, .135], [.12, .99, 0], .088)]);
const hand = () => join([skin([m([0, 0, .16], null, [0, .02, -.02], .062, .080, .10), m([-.05, .02, 0], null, [.055, .02, -.02], .072, .075, .072), m([-.09, .02, -.04], [-.115, .085, -.16], [-.12, -.005, -.27], .036, .036, .026, .02), m([-.03, .025, -.06], [-.035, .115, -.20], [-.035, .02, -.34], .038, .038, .027, .02), m([.03, .025, -.06], [.04, .11, -.19], [.045, .0, -.31], .037, .037, .027, .02), m([.085, .02, -.03], [.115, .075, -.13], [.125, -.01, -.22], .033, .033, .024, .02), m([-.06, 0, .06], [-.15, .03, -.0], [-.205, -.02, -.10], .044, .042, .030, .02)], .044, { id: DEAD }), ...stump([0, 0, .19], [0, .05, 1], .066)]);
const foot = () => join([skin([m([0, -.05, .14], [0, .0, .02], [.0, -.045, -.16], .078, .078, .066, .05), m([0, -.02, .11], null, [.01, .14, .13], .075, .070, .072, .05), m([.05, -.05, .0], null, [.055, -.06, -.15], .05, .06, .058, .04), ball([-.055, -.055, -.235], .050), ball([.015, -.065, -.255], .036), ball([.065, -.068, -.245], .033), ball([.105, -.070, -.22], .030), ball([.135, -.072, -.185], .027)], .046, { id: DEAD }), ...stump([.01, .17, .135], [0, 1, .05], .072)]);
const skull = () => skin([m([0, .07, .06], null, [0, .06, -.03], .185, .19, .165, .06), m([0, -.07, -.09], null, [0, -.13, -.11], .112, .108, .085, .05), m([-.12, -.01, -.10], null, [-.085, -.05, -.16], .05, .05, .04, .04), m([.12, -.01, -.10], null, [.085, -.05, -.16], .05, .05, .04, .04)], .050, { id: BONES });
function ribs() {   // (half a cage: the spine and what's left on one side)
	const spine = tag(tube([[-.02, -.30, .10], [0, -.15, .13], [0, .05, .14], [-.01, .22, .12], [-.03, .33, .08]], [.045, .055, .058, .052, .035], 7, BONE, { ao: 1 }), BONES), all = [spine];
	[[.24, .20, .02], [.13, .27, -.02], [.01, .30, -.05], [-.11, .29, -.04], [-.22, .22, .02]].forEach(([y, w, z], i) => all.push(tag(tube(bez([.02, y, .12], [w * 1.35, y + .04, .06], [w * .55, y - .09, -.22 + z], 5), [.032, .034, .032, .030, .026, .012 + .010 * (i % 2)], 5, BONE, { ao: 1, flat: 1.5 }), BONES)));
	all.push(skin([m([.10, .20, .07], [.24, .10, -.02], [.20, -.06, -.10], .035, .05, .03), m([.06, -.02, .10], [.25, -.08, .0], [.17, -.20, -.10], .03, .045, .025)], .056, { id: MEAT })); return join(all);
}
const gut = () => join([tag(tube([[-.42, -.03, .10], [-.30, .0, -.10], [-.10, .03, -.16], [.06, .06, -.02], [-.02, .06, .14], [-.18, .04, .10], [-.12, .08, -.04], [.10, .05, -.12], [.28, .01, -.06], [.33, -.02, .12], [.20, .0, .20], [.40, -.03, .27]].flatMap((p, i, l) => i + 1 < l.length ? [p, V.lerp(p, l[i + 1], .5)] : [p]), Array.from({ length: 23 }, (_, i) => i === 0 || i === 22 ? .022 : .052 + .011 * Math.sin(i * 2.4)), 6, BONE, { ao: 1 }), GUT)]);
const scrap = () => { const o = tag(tube([[-.27, .02, .03], [-.17, .05, .02], [-.05, .0, -.02], [.06, .03, .02], [.16, .09, -.02], [.27, .05, .04]], [.02, .15, .09, .17, .10, .015], 6, BONE, { flat: .14, up: [0, 1, 0], ao: 1 }), CLOTH); return o; };

exports.build = () => ({ arm: arm(), boot: boot(), hand: hand(), foot: foot(), skull: skull(), ribs: ribs(), gut: gut(), scrap: scrap() });

const big = .5, across = (q, T, at, wide) => at.forEach(([a, b]) => q.stroke([a, b].map(p => V.mul(p, big)), [wide * big, wide * big * .4], null));
exports.comic = {
	big, texel: .0046,
	ink: { shut: .8, black: .50, folds: 2.0, forms: 1.6, under: .16, nicks: 2, long: .020, apart: .010, blotch: .08, ridge: 1.2, mats: { [STEEL]: { shut: 0, folds: .2, forms: .1, under: 0, blotch: .03, tone: ([x, y, z], n) => n[1] > .1 ? .80 : y < -.045 || Math.abs(x) < .010 ? .74 : .50 + .22 * (Math.sin(z * 9 + y * 5) > .82) }, [MEAT]: { folds: 1, forms: .8 }, [NAIL]: { dark: .30 }, [GUT]: { folds: 1.2, forms: 1.4, under: .22 } } },
	pieces: {
		arm: { axis: 2, hand: (q, S, T) => { for (const s of [1, -1]) q.stroke([[.02 * s, -.048, -1.68], [.02 * s, -.05, -2.1], [.02 * s, -.045, -2.45], [.014 * s, -.01, -2.7]].map(p => V.mul(p, big)), [.0045, .0055, .005, .001].map(w => w * big), [s, 0, 0]); } },
		skull: { hand: (q, S, T) => { const ink = (pts, w) => q.stroke(pts.map(p => V.mul(p, big)), w.map(r => r * big), [0, 0, -1]); ink([[-.086, .030, -.19], [-.070, .020, -.19]], [.050, .054]); ink([[.092, .036, -.19], [.074, .020, -.19]], [.056, .050]); ink([[0, -.050, -.20], [-.010, -.074, -.20]], [.010, .017]); ink([[0, -.050, -.20], [.012, -.074, -.20]], [.010, .017]); ink([[-.085, -.135, -.18], [0, -.142, -.20], [.085, -.132, -.18]], [.004, .0075, .004]); for (let i = -3; i <= 3; i++) ink([[i * .024, -.105, -.20], [i * .023, -.178, -.19]], [.0035, .005]); ink([[.03, .20, -.10], [.05, .15, -.13], [.03, .12, -.15], [.055, .08, -.16]], [.003, .006, .004, .002]); } }, gut: { axis: 0 },
	},
	paints: [['5b6450', 'a3a884', 'd0cfae'], ['56636c', 'b4bfc2', 'f2f5ee'], ['20120c', '4a2c1b', '7a5230'], ['86754d', 'd6c89a', 'f3ebcf'], ['160406', '2b080d', '43131a'], ['43202a', '80505a', 'ae8482'], ['0f0a0a', '241816', '43302a'], ['4a3417', '8a6628', 'b98c3b']],
};
