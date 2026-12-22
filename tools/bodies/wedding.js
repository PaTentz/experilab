// What the two of the VOW share (groom.js, bride.js): wax that ran down over them and set, and cloth cut to what is under it.
const { V, MEAT, muscle, join, rnd, field } = require('./sculpt.js');
const K = require('./player/kit.js');
const { clamp } = require('./solid.js');
const S = (...a) => { const o = a.length > 7 ? a[7] : {}; return muscle(a[0], a[1], a[2], a[3], a[4], a[5], a[6], { tendon: 0, ...o }); };
// How far out the shapes reach at height y, going round (a = 0: straight ahead, -Z), from the upright line through (0, y, z0).
function reach(shapes, mirror = true, z0 = 0) {
	const seen = new Map();
	return (a, y) => {
		const k = Math.round(a * 400) + ',' + Math.round(y * 800); if (seen.has(k)) return seen.get(k);
		const d = [Math.sin(a), 0, -Math.cos(a)]; let r = 1.3;
		for (let i = 0; i < 90 && r > 0; i++) { const x = field(shapes, [d[0] * r, y, z0 + d[2] * r], mirror); if (x < 0.0008) break; r -= Math.min(Math.max(x * 0.8, 0.0012), 0.12); }
		r = Math.max(r, 0); seen.set(k, r); return r;
	};
}
// One shape through eight points, as thick as `rad` there.
function along(pts, rad, kind, k) {
	const s = S(pts[0], null, pts[7], 0.01, 0.01, 0.01, kind, { k }), R = Math.max(...rad); s.pts = pts; s.rad = rad; s.at = [0];
	for (let i = 1; i < 8; i++) s.at.push(s.at[i - 1] + V.len(V.sub(pts[i], pts[i - 1])));
	s.lo = [0, 1, 2].map(q => Math.min(...pts.map(p => p[q])) - R); s.hi = [0, 1, 2].map(q => Math.max(...pts.map(p => p[q])) + R);
	return s;
}
// A run of wax down over `shapes` from near `p`, `l` long: it lies on them, and hangs free where they end. `way`: where it goes on the flat.
function run(shapes, p, l, r, o = {}) {
	const m = o.mirror ?? true, F = q => field(shapes, q, m), grad = q => V.norm([0, 1, 2].map(a => { const x = q.slice(), y = q.slice(); x[a] += 0.004; y[a] -= 0.004; return F(x) - F(y); }));
	const on = q => { for (let i = 0; i < 6; i++) q = V.sub(q, V.mul(grad(q), clamp(F(q), -0.1, 0.1))); return q; };
	p = on(p); const pts = [p], way = o.way || [0, 0, 0], step = 0.045; let free = 0, bend = (rnd() - 0.5) * 0.5;
	for (let done = 0; done < l; done += step) {
		const n = grad(p); let d = V.sub([0, -1, 0], V.mul(n, -n[1])); d = V.add(d, V.mul(way, Math.max(0, n[1])));
		if (n[1] < -0.45 || free) { free++; p = V.add(p, [0, -step * 0.9, 0]); if (free > (o.hang ?? 3)) break; }
		else { bend += (rnd() - 0.5) * 0.35; d = V.norm(V.add(V.norm(d), V.mul(V.cross(n, V.norm(d)), bend * 0.25))); p = on(V.add(p, V.mul(d, step))); }
		pts.push(V.add(p, V.mul(grad(p), free ? 0 : r * 0.12)));
	}
	const w = t => r * (1.25 - 0.50 * smooth(t / 0.45) + 0.40 * smooth((t - 0.72) / 0.22)), at = t => { const i = Math.min(t * (pts.length - 1), pts.length - 1.001), j = Math.floor(i); return V.lerp(pts[j], pts[j + 1], i - j); };
	return [along([0, 0.16, 0.34, 0.52, 0.68, 0.82, 0.92, 1].map(at), [0, 0.16, 0.34, 0.52, 0.68, 0.82, 0.92, 1].map(w), o.kind ?? MEAT, o.k ?? 0.022)];
}
// Loose cloth: f(u, v) -> point; o.end(u, v) = how near its torn end, o.hang(u, v) = how far it hangs, o.thick = how closely it's worked,
// o.dark(p) = light that reaches it.
function cloth(f, nu, nv, o = {}) {
	const b = K.bag(), end = o.end || ((u, v) => Math.max(0, (v - 0.55) / 0.45) * 0.9), hang = o.hang || ((u, v) => v), thick = o.thick || (() => 0);
	K.sheet(b, f, nu, nv, (u, v) => [end(u, v), hang(u, v), thick(u, v)], o.out || (p => [p[0], 0, p[2]]));
	const m = K.mesh(b, 80);
	if (o.dark) m.C = m.C.map((c, i) => [c[0], clamp(o.dark(m.P[i]), 0, 1), c[2], c[3]]);
	m.plain = true;   // (its holes and its sway don't survive being made rougher)
	return m;
}
// A cut plate of thick cloth (a lapel, a collar): f(u, v) its outside.
function plate(f, nu, nv, th, kind, o = {}) { const m = K.mesh(K.shell(K.bag(), f, nu, nv, th, { bevel: 0.006, red: 0, ...o }), 60); m.C = m.C.map(c => [0, clamp(c[1] * (0.75 + 0.25 * (1 - c[0])), 0, 1), kind === 3 ? 0.45 : 0, kind === 2 ? 1 : 0]); return m; }
const joinCloth = (list, pivot) => Object.assign(join(list, pivot), { plain: true });
const smooth = t => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
module.exports = { S, along, reach, run, cloth, plate, joinCloth, clamp, smooth, K };
