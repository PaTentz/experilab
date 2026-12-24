// Windbag's small pieces: what sits on his skin (windbag_skin.js), and the nail that flies out of it. Metres; out of the skin is -Z.
//   bash tools/comic/make.sh windbag
const { V, MEAT, BONE, muscle, ball, tube, both, join, tag, skin, bar, eye, mirrored, clamp, mix } = require('../comic/kit.js');
const SKIN = 0, ROPE = 1, RUST = 2, WHITE = 3, PUPIL = 4, LIP = 5, HORN = 6, TAU = Math.PI * 2;
const step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// Every triangle looks the way its points say.
function wind(m) { for (let i = 0; i < m.idx.length; i += 3) { const [a, b, c] = [0, 1, 2].map(k => m.idx[i + k]), q = V.cross(V.sub(m.P[b], m.P[a]), V.sub(m.P[c], m.P[a])); if (V.dot(q, V.add(V.add(m.N[a], m.N[b]), m.N[c])) > 0) { m.idx[i + 1] = c; m.idx[i + 2] = b; } } return m; }
// A sheet: where(i, k) is its point, i along (0..n), k round it (0..sides, closed); color(i, k) = [light, how deep in, material]; out: -1 turns it inside out.
function sheet(n, sides, where, color, out = 1) {
	const m = { P: [], N: [], UV: [], C: [], idx: [] };
	for (let i = 0; i <= n; i++) for (let k = 0; k <= sides; k++) { const h = 0.02, a = V.sub(where(Math.min(i + h, n), k), where(Math.max(i - h, 0), k)), b = V.sub(where(i, k + h), where(i, k - h)); m.P.push(where(i, k)); m.N.push(V.norm(V.mul(V.cross(b, a), out))); m.UV.push([0, 0]); const [l, d, id] = color(i, k); m.C.push([0, clamp(l, 0.05, 1), d, id / 10]); }
	for (let i = 0; i < n; i++) for (let k = 0; k < sides; k++) { const a = i * (sides + 1) + k, b = a + sides + 1; m.idx.push(a, a + 1, b, a + 1, b + 1, b); }
	return m;
}
const along = (list, i) => { const k = Math.min(Math.floor(i), list.length - 2), t = i - k, p = list[Math.max(k - 1, 0)], a = list[k], b = list[k + 1], q = list[Math.min(k + 2, list.length - 1)]; return a.map((x, j) => 0.5 * (2 * x + (b[j] - p[j]) * t + (2 * p[j] - 5 * x + 4 * b[j] - q[j]) * t * t + (3 * x - p[j] - 3 * b[j] + q[j]) * t * t * t)); };

// The skin gathered over the rope, like the end of a sausage. Origin: the top of the skin; up is Y.
function knot() {
	const L = [[0.225, -0.10], [0.165, 0.02], [0.130, 0.11], [0.150, 0.20], [0.240, 0.33], [0.345, 0.46], [0.395, 0.60], [0.360, 0.615], [0.270, 0.47], [0.150, 0.33], [0.060, 0.22], [0.001, 0.20]], sides = 48;
	const m = [sheet(L.length - 1, sides, (i, k) => {
		const a = k / sides * TAU, [r, y] = along(L, i), open = step(2, 6, i) * step(10, 7, i), w = Math.cos(a * 7 + 0.8) * 0.75 + Math.cos(a * 3 + 2) * 0.35, pl = Math.pow(Math.abs(Math.cos(a * 7 + 0.8)), 0.7) * Math.sign(Math.cos(a * 7 + 0.8)), q = r * (1 + 0.20 * pl * (0.35 + open * 0.75)) + 0.02 * Math.cos(a * 2);
		return [q * Math.sin(a) + 0.05 * y, y + 0.085 * w * open + 0.05 * open * Math.sin(a + 0.7), -q * Math.cos(a) + 0.10 * y * y];
	}, (i, k) => { const c = Math.cos(k / sides * TAU * 7 + 0.8); return [i > 6.5 ? 0.62 - (i - 6.5) * 0.05 + 0.2 * c : clamp(0.86 + 0.62 * c, 0.12, 1), i > 9.2 ? (i - 9.2) * 0.8 : 0, SKIN]; }, -1)];
	for (const [y, r, lean] of [[0.055, 0.180, 0.10], [0.115, 0.168, -0.06], [0.172, 0.176, 0.07]]) m.push(bar(Array.from({ length: 25 }, (_, i) => { const a = i / 24 * TAU; return [Math.sin(a) * r, y + lean * r * Math.sin(a + 1), -Math.cos(a) * r]; }), 0.036, ROPE, { sides: 7 }));
	m.push(tag(tube([[-0.05, 0.13, -0.205], [0.0, 0.125, -0.235], [0.05, 0.11, -0.205]], [0.042, 0.066, 0.042], 8, BONE, { ao: 1 }), ROPE));
	for (const [x, l, d] of [[-1, 0.34, 0.05], [1, 0.26, 0.08]]) { m.push(bar([[0.02 * x, 0.12, -0.23], [0.075 * x, 0.07, -0.27], [0.11 * x, -0.04, -0.285], [(0.11 + d) * x, 0.06 - l, -0.31]], [0.028, 0.028, 0.026, 0.024], ROPE, { sides: 6 })); for (const e of [-1, 0, 1]) m.push(bar([[(0.11 + d) * x, 0.07 - l, -0.31], [(0.115 + d) * x + e * 0.022, 0.02 - l, -0.315 - Math.abs(e) * 0.01], [(0.12 + d) * x + e * 0.035, -0.035 - l, -0.315]], [0.013, 0.011, 0.003], ROPE, { sides: 4 })); }
	return wind(join(m));
}
// His mouth: the end of a balloon. Two fat lips pulled together round a hole.
function mouth() {
	const L = [[0.315, 0.13], [0.235, 0.05], [0.180, -0.05], [0.178, -0.13], [0.232, -0.185], [0.250, -0.245], [0.205, -0.295], [0.135, -0.285], [0.080, -0.225], [0.062, -0.13], [0.050, -0.06], [0.001, -0.055]], sides = 55;
	return wind(sheet((L.length - 1), sides, (i, k) => {
		const a = k / sides * TAU, [r, z] = along(L, i), lips = step(2.5, 4.5, i) * step(8.5, 7, i), c = Math.cos(a * 11 + 0.4), fold = Math.pow(Math.abs(c), 0.6) * Math.sign(c), q = r * (1 + fold * (0.040 + 0.045 * lips)) * (1 + 0.05 * Math.cos(a * 2));
		return [q * Math.sin(a), q * Math.cos(a) * 0.92 - 0.01 * lips, z - 0.012 * fold * lips];
	}, (i, k) => { const c = Math.cos(k / sides * TAU * 11 + 0.4), lips = i > 3.4 && i < 8.2; return [i > 7.6 ? 0.1 : clamp(0.74 + 0.5 * c, 0.1, 1), i > 7.6 ? (i - 7.6) * 0.7 : 0, lips ? LIP : SKIN]; }));
}
function eyeball() {
	const m = [wind(eye([0, 0, 0], 0.135, WHITE, { n: 20, m: 14 }))], p = tag(tube([[0, 0, -0.112], [0, 0, -0.1365], [0, 0, -0.1395]], [0.052, 0.044, 0.0], 14, BONE, { ao: 1 }), PUPIL); m.push(p); return join(m);
}
// The skin over his eye: half a shell. Turned about X it comes down over it.
function lid() {
	const n = 9, sides = 22, R = 0.150, at = (i, k) => { const a = k / sides * TAU, b = i / n * 1.62, r = R * (1 + 0.10 * step(0.7, 1, i / n)); return [Math.sin(b) * Math.sin(a) * r, Math.cos(b) * r, -Math.sin(b) * Math.cos(a) * r]; };
	const m = [sheet(n, sides, at, () => [1, 0, SKIN])]; m.push(tag(tube(Array.from({ length: sides + 1 }, (_, k) => at(n, k)), Array(sides + 1).fill(0.017), 5, MEAT, { ao: 0.9 }), SKIN)); return wind(join(m));
}
// The left hand of the man he was: it hangs from its wrist, its back to -Z.
function hand() {
	const s = [muscle([0, 0.06, 0], [0, -0.03, 0.0], [0, -0.09, 0], 0.075, 0.062, 0.070, MEAT, { k: 0.03 }), muscle([-0.045, -0.13, 0], [0, -0.17, -0.012], [0.05, -0.14, 0], 0.078, 0.098, 0.075, MEAT, { k: 0.05, tendon: 0 }), muscle([-0.07, -0.20, 0], null, [0.075, -0.20, 0], 0.052, 0.056, 0.052, MEAT, { k: 0.035 })];
	const F = [[-0.082, -0.05, 0.125], [-0.030, -0.015, 0.165], [0.028, 0.02, 0.155], [0.080, 0.055, 0.115]];
	for (const [x, dx, l] of F) s.push(muscle([x, -0.20, 0], [x + dx * 0.6, -0.22 - l * 0.55, -0.022], [x + dx, -0.215 - l, 0.018], 0.040, 0.041, 0.034, MEAT, { k: 0.010 }));
	s.push(muscle([0.055, -0.10, -0.01], [0.135, -0.13, -0.035], [0.165, -0.205, -0.03], 0.045, 0.044, 0.035, MEAT, { k: 0.02 }));
	const m = [skin(s, 0.026, { id: SKIN })];
	for (const [x, dx, l] of F) m.push(wind(eye([x + dx * 0.95, -0.210 - l, -0.012], [0.021, 0.026, 0.012], HORN, { n: 8, m: 5 })));
	return join(m);
}
// His right foot: its ankle is the origin, toes along -Z.
function foot() {
	const s = [muscle([0, 0.08, 0.02], [0, 0.0, 0.02], [0, -0.06, 0.0], 0.082, 0.070, 0.085, MEAT, { k: 0.03 }), muscle([0, -0.085, 0.07], [0, -0.075, -0.06], [0.01, -0.105, -0.21], 0.080, 0.090, 0.075, MEAT, { k: 0.05, tendon: 0 }), muscle([-0.055, -0.115, -0.21], null, [0.070, -0.120, -0.19], 0.056, 0.058, 0.050, MEAT, { k: 0.04 })];
	const T = [[-0.072, -0.115, -0.285, 0.046], [-0.018, -0.125, -0.310, 0.034], [0.028, -0.128, -0.300, 0.031], [0.068, -0.132, -0.278, 0.029], [0.102, -0.134, -0.245, 0.027]];
	for (const [x, y, z, r] of T) s.push(muscle([x * 0.9, y, z + 0.09], null, [x, y, z], r * 0.8, r * 0.85, r, MEAT, { k: 0.010 }));
	const m = [skin(s, 0.026, { id: SKIN })];
	for (const [x, y, z, r] of T) m.push(wind(eye([x, y + r * 0.62, z - r * 0.55], [r * 0.55, r * 0.35, r * 0.55], HORN, { n: 8, m: 5 })));
	return join(m);
}
// The nail: four sides, a flat head, a little bent. It flies along -Z.
function nail() {
	const pts = [], rad = []; for (let i = 0; i <= 6; i++) { const t = i / 6; pts.push([0.030 * Math.sin(t * 3.3) * t, 0.018 * Math.sin(t * 5), 0.40 - 0.80 * t]); rad.push(0.050 * (1 - 0.74 * Math.pow(t, 1.6)) * (i === 6 ? 0.15 : 1)); }
	return wind(join([tag(tube(pts, rad, 4, BONE, { ao: 1 }), RUST), tag(tube([[0.004, 0, 0.445], [0, 0, 0.440], [0, 0, 0.405], [0, 0, 0.378]], [0.004, 0.098, 0.112, 0.045], 7, BONE, { ao: 1 }), RUST)]));
}
// The nail as it flies at you: a white streak behind it.
function flying() {
	const n = 8, pts = Array.from({ length: n + 1 }, (_, i) => [0, 0, 0.40 + 1.55 * i / n]), rad = pts.map((_, i) => 0.062 * Math.pow(1 - i / n, 0.8) + 0.004);
	return wind(join([nail(), tag(tube(pts, rad, 6, BONE, { ao: 1 }), WHITE)]));
}
exports.build = () => ({ knot: knot(), mouth: mouth(), eye: eyeball(), lid: lid(), hand_l: hand(), hand_r: mirrored('hand_l'), foot_r: foot(), foot_l: mirrored('foot_r'), nail: nail(), nail_shot: flying() });

const big = 0.5;
exports.comic = {
	big, texel: 0.0022,
	ink: { shut: 0.80, black: 0.54, nicks: 3, apart: 0.0075, long: 0.018, mats: { [ROPE]: { light: -0.02 }, [WHITE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true, light: -0.4 }, [HORN]: { plain: true, light: 0.05 }, [LIP]: { light: 0.02 } } },
	pieces: {
		knot: { forms: 1.2, folds: 1.4, hand: (q, S, T) => ropes(q, T) }, mouth: { nicks: 0, long: 0.026 }, eye: { nicks: 0 }, lid: { nicks: 0, hand: (q, S, T) => rim(q, T) },
		hand_l: { apart: 0.006, long: 0.013, shut: 1.25, folds: 3.2, forms: 3.0, ridge: 1.6 }, foot_r: { apart: 0.006, long: 0.013, shut: 1.25, folds: 3.2, forms: 3.0, ridge: 1.6 }, nail: { nicks: 6, forms: 0.6, hand: (q, S, T) => rust(q, T) }, nail_shot: { nicks: 4, forms: 0.6, hand: (q, S, T) => rust(q, T) },
	},
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['735520', 'c9a542', 'ecd680'], ['24140d', '54331f', '80563a'], ['4a2a10', 'a8601f', 'd9954a'], ['b9ab7c', 'f3ead0', 'fffaea', 0.45], ['140c0c', '140c0c', '140c0c'], ['5a3026', '9c6450', 'c99474'], ['5b4320', 'a98c4e', 'd6bd80']],
};
// The rope's twist: short lines across it.
function ropes(q, T) {
	for (const [y, r, lean] of [[0.055, 0.180, 0.10], [0.115, 0.168, -0.06], [0.172, 0.176, 0.07]]) for (let i = 0; i < 26; i++) { const a = i / 26 * TAU, at = (da, dy) => V.mul([Math.sin(a + da) * (r + 0.034), y + lean * r * Math.sin(a + 1) + dy, -Math.cos(a + da) * (r + 0.034)], big); q.stroke([at(-0.07, -0.026), at(0, 0), at(0.07, 0.026)], [0.0010, 0.0030, 0.0010], [Math.sin(a), 0, -Math.cos(a)]); }
}
// The edge of his lid: one thick line.
function rim(q, T) { const pts = [], w = [], ns = []; for (let k = 0; k <= 30; k++) { const a = k / 30 * TAU, b = 1.50; pts.push(V.mul([Math.sin(b) * Math.sin(a) * 0.160, Math.cos(b) * 0.160, -Math.sin(b) * Math.cos(a) * 0.160], big)); w.push(0.0052); ns.push([Math.sin(a), 0, -Math.cos(a)]); } q.stroke(pts, w, ns); }
// Its edge in the dark, and where the rust ate into it.
function rust(q, T) {
	for (const x of [-1, 1]) q.stroke([0, 0.25, 0.5, 0.75, 1].map(t => V.mul([x * 0.040 * (1 - 0.7 * t), -0.022 * (1 - 0.7 * t), 0.37 - 0.70 * t], big)), [0.0045, 0.0050, 0.0042, 0.0030, 0.0008], [0, 0, 0]);
	for (let i = 0; i < 7; i++) { const t = T.rnd(), a = T.rnd() * TAU; q.stroke([V.mul([Math.cos(a) * 0.04, Math.sin(a) * 0.04, 0.33 - 0.55 * t], big), V.mul([Math.cos(a) * 0.04, Math.sin(a) * 0.04, 0.27 - 0.55 * t], big)], [0.0028, 0.0006], [0, 0, 0]); }
	q.stroke(Array.from({ length: 15 }, (_, k) => { const a = k / 14 * TAU; return V.mul([Math.cos(a) * 0.055, Math.sin(a) * 0.055, 0.385], big); }), Array(15).fill(0.0040), [0, 0, 0]);
}
