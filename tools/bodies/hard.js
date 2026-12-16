// Machined things: plates, blocks, rails with crisp faces and broken edges (flat faces, few triangles), where
// solid.js would make them soft. Colour as there: red = worn (the broken edges), green = light that reaches it, blue = tint(p, n).
const { V } = require('./sculpt.js');
const face = (m, pts, red, green = 1, tint = null) => {   // (a flat many-sided face, its points going round against the clock seen from outside)
	let n = [0, 0, 0]; for (let i = 0; i < pts.length; i++) n = V.add(n, V.cross(pts[i], pts[(i + 1) % pts.length])); n = V.norm(n);
	const a = m.P.length; for (const p of pts) { m.P.push(p); m.N.push(n); m.UV.push([p[0], p[1]]); m.C.push([red, green, tint ? tint(p, n) : 0, 0]); }
	for (let i = 1; i < pts.length - 1; i++) m.idx.push(a, a + i + 1, a + i);
};
const empty = () => ({ P: [], N: [], UV: [], C: [], idx: [] });
const chamfer = (poly, c) => poly.flatMap((p, i) => { const a = poly[(i + poly.length - 1) % poly.length], b = poly[(i + 1) % poly.length], to = q => { const d = [q[0] - p[0], q[1] - p[1]], l = Math.hypot(...d); return [p[0] + d[0] / l * Math.min(c, l * 0.45), p[1] + d[1] / l * Math.min(c, l * 0.45)]; }; return [to(a), to(b)]; });
const shrink = (poly, b) => poly.map((p, i) => {   // (every side moved in by b)
	const a = poly[(i + poly.length - 1) % poly.length], c = poly[(i + 1) % poly.length], n = (u, w) => { const d = [w[0] - u[0], w[1] - u[1]], l = Math.hypot(...d) || 1e-9; return [-d[1] / l, d[0] / l]; }, n1 = n(a, p), n2 = n(p, c), k = b / Math.max(1 + n1[0] * n2[0] + n1[1] * n2[1], 0.3); return [p[0] + (n1[0] + n2[0]) * k, p[1] + (n1[1] + n2[1]) * k]; });
// An outline in x, y (against the clock, no dents) pushed along Z; `b` breaks its edges; `to` places it.
function prism(poly, z0, z1, b = 0.002, o = {}) {
	const m = empty(), to = o.to || (p => p), g = o.green ?? 1, r = o.red ?? 0.12, t = o.tint, out = b > 0 ? chamfer(poly, b) : poly, inn = b > 0 ? shrink(out, b) : out, n = out.length, s = o.small ?? 1, cx = o.about || [0, 0];
	const far = q => [cx[0] + (q[0] - cx[0]) * s, cx[1] + (q[1] - cx[1]) * s];   // (`small`: the z0 end is this much smaller)
	const A = out.map(q => to([...far(q), z0 + b])), B = out.map(q => to([...q, z1 - b])), A2 = inn.map(q => to([...far(q), z0])), B2 = inn.map(q => to([...q, z1]));
	for (let i = 0; i < n; i++) { const j = (i + 1) % n, edge = b > 0 && i % 2 === 0; face(m, [B[i], A[i], A[j], B[j]], edge ? 1 : r, g, t); if (b > 0) { face(m, [B2[i], B[i], B[j], B2[j]], 1, g, t); face(m, [A[i], A2[i], A2[j], A[j]], 1, g, t); } }
	face(m, B2, r, g, t); face(m, A2.slice().reverse(), r, g, t);
	return m;
}
const rect = (x0, y0, x1, y1) => [[x0, y0], [x1, y0], [x1, y1], [x0, y1]];
const ngon = (x, y, r, n, turn = 0) => Array.from({ length: n }, (_, i) => { const a = turn + i / n * Math.PI * 2; return [x + Math.cos(a) * r, y + Math.sin(a) * r]; });
// A ring: n sides, outside r1, inside r0.
function hoop(x, y, r0, r1, z0, z1, n, b = 0.002, o = {}) {
	const m = empty(), t = o.tint, g = o.green ?? 1, r = o.red ?? 0.12, at = (q, i, z) => { const a = (o.turn || 0) + i / n * Math.PI * 2; return [x + Math.cos(a) * q, y + Math.sin(a) * q, z]; };
	const L = [[r0, z1 - b], [r0 + b, z1], [r1 - b, z1], [r1, z1 - b], [r1, z0 + b], [r1 - b, z0], [r0 + b, z0], [r0, z0 + b]];
	for (let i = 0; i < n; i++) for (let k = 0; k < 8; k++) { const a = L[k], c = L[(k + 1) % 8]; face(m, [at(a[0], i, a[1]), at(c[0], i, c[1]), at(c[0], i + 1, c[1]), at(a[0], i + 1, a[1])], k % 2 === 0 ? 0.9 : r, g, t); }
	return m;
}
// Turned round the Z axis through (x, y) by `a`, after being made pointing up (+Y).
const around = (x, y, a) => { const c = Math.cos(a - Math.PI / 2), s = Math.sin(a - Math.PI / 2); return p => [x + p[0] * c - p[1] * s, y + p[0] * s + p[1] * c, p[2]]; };
module.exports = { face, empty, prism, hoop, rect, ngon, around, chamfer };
