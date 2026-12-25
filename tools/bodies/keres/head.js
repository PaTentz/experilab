// Keres's head: a smooth black mask, a cold narrow face in a few big planes (a straight brow, high cheekbones over hollow cheeks, a slim jaw, a small chin), two thin lit slits for
// eyes. Her hairline is drawn on it in sharp points; everything behind that lies under her hair (hair.js: nothing here may stand out of that skull).
const K = require('./kit.js');
const { V, part, both, flip, step, clamp, sin, cos, abs, pow, PI, TAU, max, min, hypot, bag, put, loft, mix, norm, sub, lerp, MASK, EYES, CAP } = K;
const H = ['head', 'head', () => 0];

// The right half of her face as a net of places: each row goes from the middle of the face (0) over the side of the nose, under the eye, the ridge of the cheek (3), the hollow
// of the cheek and the jaw to behind her ear; the rows go from her hair down to under her chin. [x, y, how far ahead (-z)], in millimetres; y from her neck's joint (1.62).
const ROWS = [
	[[0, 226, 14], [12, 225, 13], [26, 222, 12], [40, 215, 9], [52, 203, 5], [60, 192, 0], [62, 186, -6]],
	[[0, 206, 52], [12, 205, 51], [27, 202, 47], [43, 196, 39], [55, 188, 26], [63, 180, 12], [65, 174, -5]],
	[[0, 180, 76], [13, 179, 75], [29, 177, 69], [45, 173, 57], [57, 168, 40], [64, 162, 18], [66, 158, -5]],
	[[0, 155, 88], [13, 154.5, 87], [29, 153, 80], [46, 151, 66], [58, 148, 46], [65, 145, 20], [66, 142, -5]],
	[[0, 135, 92.5], [12, 134.5, 92], [29, 136, 86], [47, 139, 70], [59, 138, 48], [65, 134, 20], [66, 130, -5]],   // (her brow)
	[[0, 122, 89.5], [8.5, 122, 85], [28, 123.5, 77.5], [47, 127, 65.5], [59, 128, 46], [65, 124, 20], [66, 120, -5]],
	[[0, 109, 93], [7.5, 108.5, 85.5], [27, 107.5, 77.5], [47.5, 111, 66], [60, 113, 45], [65, 112, 20], [66, 110, -5]],   // (her eyes)
	[[0, 96, 97], [8.5, 95, 87.5], [27, 94, 83], [49, 98, 69.5], [61.5, 102, 45], [65, 104, 20], [65, 103, -5]],   // (her cheekbones)
	[[0, 85.5, 100.5], [10, 82, 89], [25, 81, 83], [43.5, 85, 66], [54.5, 90, 43], [61.5, 95, 19], [63, 96, -5]],
	[[0, 79, 95.5], [10, 77, 89], [23, 74, 82], [38, 75, 64], [50.5, 81, 41], [59, 87, 18], [61, 89, -5]],
	[[0, 69.5, 93.5], [9.5, 69, 91], [20, 66.5, 82.5], [33.5, 66, 64], [47, 73, 40], [56.5, 80, 17], [59, 83, -5]],
	[[0, 61.5, 93], [9.5, 61, 90.5], [18.5, 58, 81.5], [30, 57.5, 62], [44, 65, 39], [54.5, 73, 16], [57, 77, -5]],   // (her mouth: where two planes meet, no more)
	[[0, 53, 88], [8.5, 52.5, 86], [16.5, 50, 78.5], [27.5, 50.5, 60], [41, 58, 38], [52.5, 67, 15], [55, 72, -5]],
	[[0, 44, 90], [7.5, 43.5, 88], [14.5, 43, 78.5], [25.5, 45, 58], [38.5, 52, 36], [50.5, 62, 14], [53.5, 68, -5]],   // (her chin)
	[[0, 35, 86.5], [6.5, 35, 84.5], [12.5, 36.5, 75.5], [23.5, 40.5, 55], [36, 48, 33.5], [48, 58, 12], [51, 65, -6]],   // (the edge of her jaw)
	[[0, 37, 62], [5.5, 37, 61], [10.5, 39, 55], [19, 43, 40], [29, 50.5, 22], [40, 60, 2], [44, 67, -10]],
].map((r, i) => r.map(([x, y, z], c) => {   // (her chin is slim, and her jaw rises from it to her ear in one slant)
	const slim = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, .05, .10, .15, .19, .21, .21][i] * K.table([[0, 1], [3, 1], [6, 0]], c)[0], up = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3.5, 6][i] * K.table([[0, 0], [1, .15], [3, 1], [5, 1.5], [6, .6]], c)[0];
	return [x * (1 - slim) / 1000, 1.62 + (y + up) / 1000, -z / 1000];
}));
// ...and two more places back along her skull, so its black goes on behind her ears, under her hair
const HEAD = [.068, .102, .096], skull = (y, z) => HEAD[0] * pow(max(1 - pow((y - 1.748) / HEAD[1], 2) - pow((z - .004) / HEAD[2], 2), .02), .5);
for (const r of ROWS) { const y = r[6][1]; for (const [k, z] of [[.2, .034], [.4, .062]]) { const h = mix(y, 1.745, k); r.push([skull(h, z) + .0015, h, z]); } }
const cut = (a, b, c, d, t) => [0, 1, 2].map(j => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t)), mid = p => [-p[0], p[1], p[2]];
// A place on it: r = which row (3.5 = between two), c = how far round (0 to 8). It bends softly but for the ridge of the cheek (3), where two planes meet.
const RIDGE = 3, across = (row, c) => { const i = min(Math.floor(c), 7), t = c - i, g = k => k < 0 ? mid(row[-k]) : row[min(k, 8)]; return cut(i === RIDGE ? V.sub(V.mul(g(i), 2), g(i + 1)) : g(i - 1), g(i), g(i + 1), i + 1 === RIDGE ? V.sub(V.mul(g(i + 1), 2), g(i)) : g(i + 2), t); };
// Behind her temple it never sinks into the skull (HEAD).
const face = (r, c) => { const i = clamp(Math.floor(r), 0, ROWS.length - 2), g = k => across(ROWS[clamp(k, 0, ROWS.length - 1)], c), p = cut(g(i - 1), g(i), g(i + 1), g(i + 2), r - i), over = skull(p[1], p[2]) + .002 - p[0]; if (c > 4.2 && r < 11 && over > 0) p[0] += over * step(4.2, 5.6, c); return p; };
// where it is, seen from ahead at (x, y)
const NET = []; for (let r = 0; r <= 14; r += .125) for (let c = 0; c <= 5; c += .125) NET.push(face(r, c));
const on = (x, y, off = 0) => { let w = 0, z = 0; for (const p of NET) { const d = hypot(p[0] - abs(x), p[1] - y); if (d > .006) continue; const k = pow(1 - d / .006, 3); w += k; z += p[2] * k; } return [x, y, z / max(w, 1e-9) - off]; };

// Her eyes: a straight slanted edge above, a flat bow below, a point at each end
const EYE = t => [mix(.0135, .0455, t), 1.62 + mix(.1065, .1155, t)], tall = t => .0046 * pow(sin(PI * pow(t, .8)), .75);
const eye = () => { const b = bag(), n = 14; for (let i = 0; i < n; i++) for (let j = 0; j < 2; j++) { const at = (i, j) => { const t = i / n, [x, y] = EYE(t); return on(x, y - tall(t) * j / 2 + .0006 * sin(PI * t), .0009); }, q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)]; put(b, q, [[0], [0], [0], [0]], [0, 0, -1]); } return part(b, EYES, { deg: 60, moves: H }); };
// the black round them: runs out to a point toward her temple (metres inside it, + , or outside)
const dark = p => { const x = abs(p[0]); if (p[2] > -.03) return -1; const t = clamp((x - .0095) / .047, 0, 1), y = 1.62 + mix(.1045, .1185, t), h = .0072 * pow(sin(PI * pow(t, .62)), .8); return x < .0085 || x > .058 ? -1 : h - abs(p[1] - y + .001); };

// Her hairline: where her hair begins on that net, [how far round (- = her left), which row], in sharp points that all lean toward her left, as it is thrown
const HAIRLINE = [[-8, 9.6], [-7, 7.6], [-6.2, 5.6], [-5.75, 5.2], [-5.35, 8.2], [-4.75, 4.1], [-4.2, 3.0], [-3.75, 4.5], [-2.8, 2.45], [-2.0, 2.15], [-1.65, 3.45], [-.75, 1.95], [.1, 1.8], [.4, 3.1], [1.3, 1.8], [2.2, 1.85], [2.6, 3.4], [3.6, 2.4], [4.5, 3.3], [5.0, 4.4], [5.4, 7.7], [5.8, 5.0], [6.2, 5.6], [7, 7.6], [8, 9.6]];
const starts = c => K.table(HAIRLINE, c)[0], round = p => Math.atan2(p[0], -(p[2] - .004)), h = n => { const x = sin(n * 91.7) * 43758.5; return x - Math.floor(x); };
// Hair that lies flat on her skull, drawn: broad locks side by side round her head, lighter and darker ones, a thin line between two of them.
const lie = p => round(p) * 2.6 + .55 * sin((p[1] - 1.62) * 17 + round(p) * 2) + 40, combed = p => { const k = lie(p), i = Math.floor(k), f = k - i; return p[1] < 1.826 && h(i) > .45 && f > .10 + .3 * h(i + 7) ? .5 : .2; };
const between = p => { const k = lie(p), f = abs(k - Math.round(k)) / 2.6 * .062; return .0010 * step(1.70, 1.76, p[1]) * step(1.846, 1.815, p[1]) - f; };
const hairline = () => {
	const b = bag(), cols = []; for (let i = 0; i + 1 < HAIRLINE.length; i++) { const [a] = HAIRLINE[i], [z] = HAIRLINE[i + 1], n = max(Math.ceil((z - a) / .45), 1); for (let k = 0; k < n; k++) cols.push(mix(a, z, k / n)); } cols.push(8);
	const n = 5, at = (c, k) => { const q = face(starts(c) * k / n, abs(c)), p = c < 0 ? mid(q) : q; return V.add(p, V.mul(norm(sub(p, [0, 1.745, .004])), k === n ? .0002 : .0016)); };
	for (let i = 0; i + 1 < cols.length; i++) for (let k = 0; k < n; k++) { const q = [at(cols[i], k), at(cols[i + 1], k), at(cols[i + 1], k + 1), at(cols[i], k + 1)]; put(b, q, [[0], [0], [0], [0]], sub(q[0], [0, 1.745, .004])); }
	return part(b, CAP, { deg: 60, moves: H, tone: combed, ink: between, shut: 0, folds: 0, forms: 0 });
};

exports.build = () => {
	const b = bag(), list = []; for (let r = 0; r < ROWS.length - 1; r += 1 / 3) list.push(r); list.push(ROWS.length - 1);
	const cols = []; for (let c = 0; c < 8; c += c < 4.9 ? 1 / 3 : .5) cols.push(+c.toFixed(4)); cols.push(8);
	for (let i = 0; i + 1 < list.length; i++) for (let j = 0; j + 1 < cols.length; j++) {
		const q = [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]].map(([a, c]) => face(list[a], cols[c])), m = V.mul(q.reduce(V.add), .25), out = sub(m, [0, m[1] + (i > 38 ? .03 : 0), -.01]);
		put(b, q, [[0], [0], [0], [0]], out); put(b, q.map(mid), [[0], [0], [0], [0]], mid(out));
	}
	const run = (r0, c0, r1, c1, n = 12) => Array.from({ length: n + 1 }, (_, i) => face(mix(r0, r1, i / n), mix(c0, c1, i / n)));
	const line = (pts, w) => [{ pts, w }, { pts: pts.map(mid), w }];
	const lines = [...line(run(7.0, 5.2, 7.35, 3.0).concat(run(7.35, 3, 10.6, 3).slice(1)), .0011), ...line(run(14, .8, 14, 5.4, 18), .0012)];
	const tone = (p, N, t) => { const up = N[1] * .75 - N[2] * .45 + abs(N[0]) * .1; return up > .62 && p[1] > 1.70 ? .61 : up < .18 ? .30 : .5; };
	const mask = part(b, MASK, { deg: 26, moves: H, lines, ink: dark, tone, shut: .25, folds: .25, forms: .2 });
	const e = eye(), cap = bag(), R = []; for (let i = 0; i <= 14; i++) { const t = mix(.02, .985, i / 14) * PI; R.push(Array.from({ length: 22 }, (_, j) => { const a = j / 22 * TAU, z = .004 - cos(a) * sin(t) * HEAD[2], ahead = clamp((-.01 - z) / .05, 0, 1); const y = 1.748 + cos(t) * HEAD[1], low = step(1.725, 1.660, y); return [sin(a) * sin(t) * mix(HEAD[0], .060, ahead) * (1 - .45 * low), y, (z < -.03 ? -.03 + (z + .03) * .42 : z) * (1 - .3 * low) + .018 * low]; })); } loft(cap, R);
	// (the eyes come right after the mask: keres.js writes a point's number into its colour, and there it comes back whole; at some other numbers it doesn't, and her skull would glow)
	return { head: [mask, e, flip(e), part(cap, CAP, { deg: 80, moves: H, tone: combed, ink: between, shut: 0, folds: 0, forms: 0 }), hairline()] };
};
