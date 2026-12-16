// Hard things for the sculptor (sculpt.js): boards, frames, rings. Any shape given as a distance (below 0
// inside) becomes a mesh. Colour for the hard shaders (worn_metal, old_wood): red = how worn (its outer
// edges), green = light that reaches it, blue = `tint(p, n)` if given.
const { V } = require('./sculpt.js');
const clamp = (x, a, b) => Math.min(Math.max(x, a), b);
const box = (c, h, r = 0.01) => p => { const q = [0, 1, 2].map(k => Math.abs(p[k] - c[k]) - h[k] + r); return Math.hypot(...q.map(x => Math.max(x, 0))) + Math.min(Math.max(...q), 0) - r; };
const turned = (f, a, at = [0, 0, 0]) => { const c = Math.cos(a), s = Math.sin(a); return p => { const x = p[0] - at[0], y = p[1] - at[1]; return f([at[0] + x * c + y * s, at[1] - x * s + y * c, p[2]]); }; };
const any = (...fs) => p => Math.min(...fs.map(f => f(p)));
const cut = (f, ...gs) => p => Math.max(f(p), ...gs.map(g => -g(p)));
const h3 = (x, y, z) => { const s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return s - Math.floor(s); };
const noise = (x, y, z) => { const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), s = t => t * t * (3 - 2 * t), u = s(x - i), v = s(y - j), w = s(z - k), L = (a, b, t) => a + (b - a) * t; return L(L(L(h3(i, j, k), h3(i + 1, j, k), u), L(h3(i, j + 1, k), h3(i + 1, j + 1, k), u), v), L(L(h3(i, j, k + 1), h3(i + 1, j, k + 1), u), L(h3(i, j + 1, k + 1), h3(i + 1, j + 1, k + 1), u), v), w); };

function solid(f, lo, hi, cell, tint = null) {
	const n = [0, 1, 2].map(k => Math.ceil((hi[k] - lo[k]) / cell) + 4), o = lo.map(x => x - cell * 1.5371);
	const at = (i, j, k) => i + n[0] * (j + n[1] * k), val = new Float32Array(n[0] * n[1] * n[2]);
	for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++) val[at(i, j, k)] = f([o[0] + i * cell, o[1] + j * cell, o[2] + k * cell]);
	const id = new Int32Array(val.length).fill(-1), P = [], idx = [];
	for (let k = 0; k < n[2] - 1; k++) for (let j = 0; j < n[1] - 1; j++) for (let i = 0; i < n[0] - 1; i++) {
		const v = [], sum = [0, 0, 0]; let c = 0;
		for (let b = 0; b < 8; b++) v.push(val[at(i + (b & 1), j + (b >> 1 & 1), k + (b >> 2 & 1))]);
		for (let a = 0; a < 8; a++) for (const bit of [1, 2, 4]) if (!(a & bit) && (v[a] < 0) !== (v[a | bit] < 0)) { const t = v[a] / (v[a] - v[a | bit]); sum[0] += (a & 1) + (bit === 1 ? t : 0); sum[1] += (a >> 1 & 1) + (bit === 2 ? t : 0); sum[2] += (a >> 2 & 1) + (bit === 4 ? t : 0); c++; }
		if (c) { id[at(i, j, k)] = P.length; P.push([0, 1, 2].map(q => o[q] + ([i, j, k][q] + sum[q] / c) * cell)); }
	}
	for (let k = 1; k < n[2] - 1; k++) for (let j = 1; j < n[1] - 1; j++) for (let i = 1; i < n[0] - 1; i++) {
		const a = val[at(i, j, k)], quad = (q, flip) => { if (q.some(x => x < 0)) return; flip ? idx.push(q[0], q[2], q[1], q[0], q[3], q[2]) : idx.push(q[0], q[1], q[2], q[0], q[2], q[3]); };
		if ((a < 0) !== (val[at(i + 1, j, k)] < 0)) quad([id[at(i, j, k)], id[at(i, j - 1, k)], id[at(i, j - 1, k - 1)], id[at(i, j, k - 1)]], a < 0);
		if ((a < 0) !== (val[at(i, j + 1, k)] < 0)) quad([id[at(i, j, k)], id[at(i, j, k - 1)], id[at(i - 1, j, k - 1)], id[at(i - 1, j, k)]], a < 0);
		if ((a < 0) !== (val[at(i, j, k + 1)] < 0)) quad([id[at(i, j, k)], id[at(i - 1, j, k)], id[at(i - 1, j - 1, k)], id[at(i, j - 1, k)]], a < 0);
	}
	const N = [], UV = [], C = [], e = cell * 0.35;
	const grad = p => V.norm([0, 1, 2].map(a => { const x = p.slice(), y = p.slice(); x[a] += e; y[a] -= e; return f(x) - f(y); }));
	for (let i = 0; i < P.length; i++) {
		for (let s = 0; s < 2; s++) P[i] = V.sub(P[i], V.mul(grad(P[i]), clamp(f(P[i]), -cell * 0.45, cell * 0.45)));
		const g = grad(P[i]); N.push(g);
		let ao = 1; for (const [h, w] of [[0.03, 4], [0.08, 2.2], [0.2, 0.9]]) ao -= w * Math.max(h - f(V.add(P[i], V.mul(g, h))), 0);
		const worn = clamp(1 + f(V.sub(P[i], V.mul(g, cell * 1.6))) / (cell * 1.6), 0, 1);
		UV.push([P[i][0], P[i][1]]); C.push([clamp(worn * 2.2, 0, 1), clamp(ao, 0.05, 1), tint ? tint(P[i], g) : 0, 0]);
	}
	return { P, N, UV, C, idx };
}
const paint = (m, f) => { m.C = m.C.map((c, i) => f(c, m.P[i], m.N[i])); return m; };   // (a tube's colour is the flesh shader's: give it this one's)
module.exports = { box, turned, any, cut, noise, solid, paint, clamp };
