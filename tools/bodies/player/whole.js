//   node tools/bodies/player/whole.js <folder>   writes <folder>/whole.json (whole.sh does it and saves the game's files: assets/models/player/)
// All of him as others see him, with bones (WholeBody moves them): the same parts as player.js, one mesh with one surface for
// each material. Each limb is made at its own joint (0, 0, 0), runs down its -Y, its front is -Z; his trunk and head stand
// where they are in him. His hands are the ones you see yourself (view.js), his coat's tails and front flaps too.
process.argv[3] = process.argv[2]; process.argv[2] = 'view';
const B = require('./player.js'), { M, K, add, join } = B, { S, D, V, bag, sheet, mesh, shade, clamp } = K;
const { sin, abs, pow } = Math;
const BONES = ['pelvis', 'waist', 'chest', 'head', 'upper_r', 'fore_r', 'upper_l', 'fore_l', 'thigh_r', 'shin_r', 'foot_r', 'shaft_r', 'thigh_l', 'shin_l', 'foot_l', 'shaft_l'];
const all = {};   // material -> { p, n, uv, c, i, b (two bones a point), w (how much of the second) }
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let tris = 0;
function part(make, weigh) {
	for (const k of Object.keys(M)) M[k].length = 0;
	const more = make() || {}, kinds = {}; for (const k of Object.keys(M)) if (M[k].length) kinds[k] = join(M[k]);
	for (const [k, m] of Object.entries(more)) kinds[k] = m;
	for (const [k, m] of Object.entries(kinds)) m.C = m.C.map(c => [c[0] || 0, 1, k === 'cloth' ? c[2] || 0 : 0, 0]);
	shade(Object.values(kinds));
	for (const [k, m] of Object.entries(kinds)) {
		const to = all[k] = all[k] || { p: [], n: [], uv: [], c: [], i: [], b: [], w: [] }, at = new Map(), r = (a, n) => a.map(x => +x.toFixed(n)); let n = to.w.length;
		for (const i of m.idx) {
			if (!at.has(i)) {
				if (![...m.P[i], ...m.N[i]].every(Number.isFinite)) throw new Error('a bad point in ' + k);
				const [a, b, w] = weigh(m.P[i], k), c = m.C[i]; at.set(i, n++); to.p.push(...r(m.P[i], 5)); to.n.push(...r(m.N[i], 4)); to.uv.push(...r(m.UV[i], 4));
				to.c.push(...r([c[0], k === 'cloth' ? .45 + .55 * c[1] : Math.max(c[1], .14), c[2], 0], 3)); to.b.push(BONES.indexOf(a), BONES.indexOf(b)); to.w.push(+w.toFixed(3));
			}
			to.i.push(at.get(i));
		}
		tris += m.idx.length / 3;
	}
}
const on = bone => () => [bone, bone, 0];
// ================================================================ his trunk bends at the waist; his head turns on his neck
const trunk = ([x, y, z]) => y < 1.17 ? ['pelvis', 'waist', smooth(1.03, 1.17, y)] : y < 1.40 ? ['waist', 'chest', smooth(1.17, 1.36, y)] : ['chest', 'chest', 0];
part(() => {
	B.torso(); B.coat('upper');
	const s = [], m = (a, b, r0, r1, r2) => s.push(S.muscle(a, null, b, r0, r1, r2, S.MEAT, { k: .025 }));   // (the body under it: player.js, flesh)
	m([-.045, 1.0, 0], [.045, 1.0, 0], .072, .076, .072); m([0, 1.0, 0], [0, 1.16, 0], .070, .062, .060); m([0, 1.16, 0], [0, 1.42, 0], .060, .080, .080); m([-.05, 1.44, 0], [.05, 1.44, 0], .078, .084, .078); m([-.125, 1.535, .002], [.125, 1.535, .002], .030, .040, .030); m([0, 1.52, 0], [0, 1.66, 0], .034, .028, .026);
	return { suit: D.paint(S.skin(s, .015), () => [.1, 1, 0, 0]) };
}, (p, k) => k === 'dark' && p[1] > 1.585 && Math.hypot(p[0], p[2]) < .055 ? ['chest', 'head', smooth(1.585, 1.63, p[1])] : trunk(p));   // (the cables of his neck go along with his head)
part(() => ({ eyes: B.head() }), on('head'));
// ================================================================ his arms and legs
const o = [0, 0, 0], front = [0, 0, -1], X = [1, 0, 0], limb = (len, r0, r1, r2) => D.paint(S.skin([S.muscle(o, null, [0, -len, 0], r0, r1, r2, S.MEAT, { k: .025 })], .013), () => [.1, 1, 0, 0]);
for (const s of 'rl') {
	part(() => { B.upperArm(o, [0, -.300, 0], front); B.sleeve(K.frame(o, [0, -.300, 0], front), s.toUpperCase()); return { suit: limb(.135, .032, .028, .022) }; }, on('upper_' + s));
	part(() => {
		B.foreArm(o, [0, -.310, 0], front, X, s === 'r');
		const ring = (q, y) => Array.from({ length: 20 }, (_, k) => { const t = k / 20 * Math.PI * 2; return [sin(t) * q, y, Math.cos(t) * q]; }), c = bag();   // (its cuff: view.js)
		K.loft(c, [ring(.0130, -.272), ring(.0180, -.277), ring(.0212, -.288), ring(.0216, -.3005), ring(.0196, -.3030), ring(.0150, -.2990)], { ringRed: [.3, .4, .35, .7, .8, .2] }); add('steel', c, 30);
		B.wire('ember', ring(.0217, -.2930).concat([ring(.0217, -.2930)[0]]), .0012, 5, 0);
	}, on('fore_' + s));
	part(() => { B.thigh(o, [0, -.455, 0], X); return { suit: limb(.410, .062, .054, .028) }; }, on('thigh_' + s));
	part(() => B.shin(o, [0, -.490, 0], front, X), on('shin_' + s));
	part(() => B.boot(o, [0, 1, 0], [0, 0, -1], s === 'r' ? 1 : -1), p => ['foot_' + s, 'shaft_' + s, smooth(-.03, .045, p[1])]);
}
const body = { ...all }; for (const k of Object.keys(all)) delete all[k];
console.log('body    triangles', tris, Object.keys(body).join(' ')); tris = 0;
// ================================================================ the long strips off his back: each hangs straight down from where it is sewn on, half a metre lower than there: as low as his waist, where the wind takes hold of it (player_coat.gdshader)
part(() => {
	const c = bag();
	for (const [p, l, w, k] of [[[-.085, 1.560, .125], 1.10, .062, 0], [[-.135, 1.545, .110], .92, .052, 1.7], [[-.030, 1.570, .130], 1.30, .044, 3.1], [[-.150, 1.530, .090], .74, .040, 4.4], [[.075, 1.555, .125], .82, .038, 5.5]])
		sheet(c, (u, v) => { const tw = .5 * sin(v * 3.6 + k), x = (u - .5) * 2 * w * (1 - .45 * v); return [p[0] + x * Math.cos(tw) + .045 * sin(v * 5 + k * 2) * v, p[1] - .5 - l * v, p[2] + x * sin(tw) + .035 * sin(v * 6.5 + k) * v + .006 * (1 - 2 * pow(abs(sin(u * 6 + k)), .75))]; }, 8, 40, (u, v) => { const x = abs(u - .5) * 2, s = clamp((v - .25) / .75, 0, 1); return [clamp(.5 + (x - pow(1 - s, .55) * (1 + .25 * sin(v * 23 + k))) * 1.3, 0, 1) * Math.min(v * 8, 1), 0]; }, () => [0, 0, 1]);
	M.cloth.push(mesh(c, 180));
}, on('chest'));
console.log('strips  triangles', tris);
require('fs').writeFileSync((process.argv[3] || '.') + '/whole.json', JSON.stringify({ bones: BONES, parts: { whole_body: body, coat_strips: all } }));
