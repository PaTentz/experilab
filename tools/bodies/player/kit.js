// Plates, lofts, cloth: built as loose faces, joined at the end (smooth over gentle bends, crisp at edges).
const S = require('../sculpt.js'), D = require('../solid.js');
const { V } = S, { clamp, noise } = D;
const bag = () => ({ f: [] });   // faces: {p:[..], c:[[r,b,a]..], uv:[..]}
const put = (b, p, c, out, uv) => {
	const n = V.cross(V.sub(p[1], p[0]), V.sub(p[2], p[0])), m = p.length === 4 ? V.cross(V.sub(p[2], p[0]), V.sub(p[3], p[0])) : [0, 0, 0]; let s = V.add(n, m);
	if (V.len(s) < 1e-10) return;
	if (V.dot(s, out) < 0) { s = V.mul(s, -1); p = p.slice().reverse(); c = c.slice().reverse(); if (uv) uv = uv.slice().reverse(); }
	b.f.push({ p, c, uv, n: V.norm(s), w: V.len(s) });
};
// The faces as a mesh. `deg`: bends sharper than this stay sharp.
function mesh(b, deg = 35) {
	const cos = Math.cos(deg * Math.PI / 180), at = new Map(), key = p => p.map(x => Math.round(x * 20000)).join();
	for (const f of b.f) for (const p of f.p) { const k = key(p); if (!at.has(k)) at.set(k, []); at.get(k).push(f); }
	const m = { P: [], N: [], UV: [], C: [], idx: [] };
	for (const f of b.f) {
		const a = m.P.length;
		f.p.forEach((p, i) => {
			let n = [0, 0, 0]; for (const g of at.get(key(p))) if (V.dot(g.n, f.n) > cos) n = V.add(n, V.mul(g.n, g.w));
			m.P.push(p); m.N.push(V.norm(n)); m.UV.push(f.uv ? f.uv[i] : [p[0] + p[2], p[1]]); m.C.push([f.c[i][0], 1, f.c[i][1] || 0, f.c[i][2] || 0]);
		});
		for (let i = 1; i < f.p.length - 1; i++) m.idx.push(a, a + i + 1, a + i);
	}
	return m;
}
// Rings of points one after another, closed round; caps at both ends. red: how worn each side (0: plain, 1: edge).
function loft(b, rings, o = {}) {
	const mid = r => V.mul(r.reduce(V.add, [0, 0, 0]), 1 / r.length), n = rings[0].length;
	for (let i = 0; i + 1 < rings.length; i++) {
		const A = rings[i], C = rings[i + 1], m = V.lerp(mid(A), mid(C), 0.5), ra = o.ringRed ? o.ringRed[i] : 0.12, rc = o.ringRed ? o.ringRed[i + 1] : 0.12;
		for (let k = 0; k < n; k++) { const j = (k + 1) % n, q = [A[k], A[j], C[j], C[k]]; put(b, q, [[ra], [ra], [rc], [rc]], V.sub(mid(q), m)); }
	}
	if (o.caps !== false) { const a = rings[0], z = rings[rings.length - 1], d = V.sub(mid(z), mid(a)); put(b, a, a.map(() => [0.3]), V.mul(d, -1)); put(b, z, z.map(() => [0.3]), d); }
	return b;
}
// A bent plate: f(u, v) its outside; th thick; its border bevelled and worn. out(p): the way its outside faces.
function shell(b, f, nu, nv, th, o = {}) {
	const bw = o.bevel ?? 0.004, out = o.out || (p => [p[0], 0, p[2]]);
	const lu = V.len(V.sub(f(1, 0.5), f(0.5, 0.5))) + V.len(V.sub(f(0, 0.5), f(0.5, 0.5))), lv = V.len(V.sub(f(0.5, 1), f(0.5, 0))) || 0.01;
	const cuts = (n, l) => { const e = Math.min(bw / l, 0.2), r = [0]; for (let i = 0; i <= n; i++) r.push(e + (1 - 2 * e) * i / n); r.push(1); return r; };
	const us = o.round ? Array.from({ length: nu + 1 }, (_, i) => i / nu) : cuts(nu, lu), vs = cuts(nv, lv);
	const N = (u, v) => { const e = 2e-3, n = V.norm(V.cross(V.sub(f(Math.min(u + e, 1), v), f(Math.max(u - e, 0), v)), V.sub(f(u, Math.min(v + e, 1)), f(u, Math.max(v - e, 0))))); return V.dot(n, out(f(u, v))) < 0 ? V.mul(n, -1) : n; };
	const g = us.map((u, i) => vs.map((v, j) => { const rim = (!o.round && (i === 0 || i === us.length - 1)) || j === 0 || j === vs.length - 1, n = N(u, v), p = f(u, v); return { n, p: V.sub(p, V.mul(n, rim ? bw * 0.7 : 0)), q: V.sub(p, V.mul(n, th)), r: rim ? 1 : (o.red ?? 0.12) }; }));
	const I = us.length, J = vs.length;
	for (let i = 0; i + 1 < I; i++) for (let j = 0; j + 1 < J; j++) {
		const a = g[i][j], c = g[i + 1][j], d = g[i + 1][j + 1], e = g[i][j + 1];
		put(b, [a.p, c.p, d.p, e.p], [[a.r], [c.r], [d.r], [e.r]], a.n); put(b, [a.q, c.q, d.q, e.q], [[0], [0], [0], [0]], V.mul(a.n, -1));
	}
	const rim = (x, y) => put(b, [x.p, y.p, y.q, x.q], [[0.8], [0.8], [0.3], [0.3]], V.sub(V.lerp(x.p, y.p, 0.5), g[I >> 1][J >> 1].p));
	for (let i = 0; i + 1 < I; i++) { rim(g[i][0], g[i + 1][0]); rim(g[i][J - 1], g[i + 1][J - 1]); }
	if (!o.round) for (let j = 0; j + 1 < J; j++) { rim(g[0][j], g[0][j + 1]); rim(g[I - 1][j], g[I - 1][j + 1]); }
	return b;
}
// Cloth: one layer, seen from both sides. c(u, v) = [how near its torn end 0..1, lining on both sides]; out: its outer side.
function sheet(b, f, nu, nv, c, out) {
	const g = [], uv = [];
	for (let i = 0; i <= nu; i++) { g.push([]); uv.push([]); for (let j = 0; j <= nv; j++) { g[i].push(f(i / nu, j / nv)); const a = i ? V.len(V.sub(g[i][j], g[i - 1][j])) : 0, d = j ? V.len(V.sub(g[i][j], g[i][j - 1])) : 0; uv[i].push([i ? uv[i - 1][j][0] + a : 0, j ? uv[i][j - 1][1] + d : 0]); } }
	for (let i = 0; i <= nu; i++) for (let j = 0; j <= nv; j++) uv[i][j][0] = (i / nu - 0.5) * (uv[nu][Math.min(2, nv)][0]);
	let vote = 0; const nn = (i, j) => V.cross(V.sub(g[i + 1][j], g[i][j]), V.sub(g[i][j + 1], g[i][j]));
	for (let i = 0; i < nu; i++) for (let j = 0; j < nv; j++) vote += V.dot(nn(i, j), out(g[i][j]));
	const k = uv.s = S.rnd() * 9;
	for (let i = 0; i < nu; i++) for (let j = 0; j < nv; j++) {
		const q = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]; let n = nn(i, j); if (V.len(n) < 1e-10) n = V.cross(V.sub(g[i + 1][j + 1], g[i][j]), V.sub(g[i][j + 1], g[i + 1][j])); if (vote < 0) n = V.mul(n, -1);
		put(b, q.map(([x, y]) => g[x][y]), q.map(([x, y]) => c(x / nu, y / nv)), n, q.map(([x, y]) => [uv[x][y][0] + k, uv[x][y][1] + k]));
	}
	return b;
}
// A blade-like spike along a bend: w wide (toward `up`), t thick, to a point (or broken off at `stop`).
function horn(b, a, m, z, w, t, up, stop = 1, n = 9) {
	const pts = S.bez(a, m, z, n).slice(0, Math.max(2, Math.round(n * stop) + 1)), rings = [];
	pts.forEach((p, i) => {
		const d = V.norm(V.sub(pts[Math.min(i + 1, pts.length - 1)], pts[Math.max(i - 1, 0)])), k = Math.pow(1 - i / n, 0.8) + 0.02;
		const u = V.norm(V.sub(up, V.mul(d, V.dot(up, d)))), s = V.cross(d, u), e = 0.22;
		const at = (x, y) => V.add(p, V.add(V.mul(u, x * w * k), V.mul(s, y * t * k)));
		rings.push([at(1, 0), at(e, 1), at(-e, 1), at(-1, 0), at(-e, -1), at(e, -1)]);
	});
	return loft(b, rings, { ringRed: pts.map((_, i) => 0.25 + 0.6 * i / n) });
}
// A frame: its -Y runs from a toward z, its -Z toward `front`.
function frame(a, z, front) { const y = V.norm(V.sub(a, z)), zz = V.norm(V.sub(V.mul(y, V.dot(front, y)), front)), x = V.cross(y, zz); return { o: a, x, y, z: zz, at: p => [0, 1, 2].map(k => a[k] + x[k] * p[0] + y[k] * p[1] + zz[k] * p[2]), way: p => [0, 1, 2].map(k => x[k] * p[0] + y[k] * p[1] + zz[k] * p[2]) }; }
const placed = (b, F, flip = false) => ({ f: b.f.map(f => { const g = q => flip ? [-q[0], q[1], q[2]] : q, p = f.p.map(q => F.at(g(q))), n = F.way(g(f.n)); return { ...f, p: flip ? p.slice().reverse() : p, c: flip ? f.c.slice().reverse() : f.c, uv: f.uv && flip ? f.uv.slice().reverse() : f.uv, n }; }) });
const mirrored = b => placed(b, { at: p => p, way: p => p }, true);
const all = (...b) => ({ f: b.flatMap(x => x.f) });
const table = (rows, y) => { if (y <= rows[0][0]) return rows[0].slice(1); for (let i = 0; i + 1 < rows.length; i++) if (y <= rows[i + 1][0]) { let t = (y - rows[i][0]) / (rows[i + 1][0] - rows[i][0]); t = t * t * (3 - 2 * t) * 0.5 + t * 0.5; return rows[i].slice(1).map((v, k) => v + (rows[i + 1][k + 1] - v) * t); } return rows[rows.length - 1].slice(1); };
// How much light reaches each point, from the whole figure (voxels, short rays).
function shade(meshes) {
	const cell = 0.012, set = new Set(), k = (x, y, z) => (x + 200) + 400 * ((y + 20) + 300 * (z + 200)), q = v => Math.floor(v / cell);
	for (const { P, idx } of meshes) for (let i = 0; i < idx.length; i += 3) {
		const [a, b, c] = [P[idx[i]], P[idx[i + 1]], P[idx[i + 2]]], l = Math.max(V.len(V.sub(b, a)), V.len(V.sub(c, a)), V.len(V.sub(c, b))), n = Math.min(Math.ceil(l / (cell * 0.7)), 60);
		for (let u = 0; u <= n; u++) for (let v = 0; v <= n - u; v++) { const s = u / n, t = v / n; set.add(k(...[0, 1, 2].map(d => q(a[d] + (b[d] - a[d]) * s + (c[d] - a[d]) * t)))); }
	}
	const dirs = Array.from({ length: 40 }, (_, i) => { const y = 1 - 2 * (i + 0.5) / 40, r = Math.sqrt(1 - y * y), a = i * 2.39996; return [Math.cos(a) * r, y, Math.sin(a) * r]; });
	for (const m of meshes) m.P.forEach((p, i) => {
		const n = m.N[i], o = V.add(p, V.mul(n, 0.022)); let sum = 0, w = 0;
		for (const d of dirs) { const c = V.dot(d, n); if (c < 0.1) continue; w += c; let open = 1; for (let s = 1; s <= 14; s++) { const r = s * 0.014, e = V.add(o, V.mul(d, r)); if (set.has(k(q(e[0]), q(e[1]), q(e[2])))) { open = Math.pow(s / 15, 0.8); break; } } sum += open * c; }
		m.C[i][1] = clamp(0.06 + 0.94 * Math.pow(sum / Math.max(w, 0.001), 1.3), 0, 1);
	});
}
module.exports = { S, D, V, clamp, noise, bag, put, mesh, loft, shell, sheet, horn, frame, placed, mirrored, all, table, shade };
