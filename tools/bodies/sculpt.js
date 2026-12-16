// Sculpts an enemy's body: every muscle, rib, tooth and claw as a soft shape, melted together into one
// skin per body piece, with what the flesh shader needs baked in (assets/shaders/flesh.gdshader).
//   node tools/bodies/sculpt.js <enemy> <folder>      reads tools/bodies/<enemy>.js, writes <folder>/<enemy>.json
//   godot --headless --path . -s tools/bodies/save_meshes.gd -- --lab-defaults <folder>/<enemy>.json
// The game only uses the meshes that come out (assets/models/<enemy>/). Metres; forward is -Z, up is Y.
const fs = require('fs');
const V = {
	add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]],
	mul: (a, s) => [a[0] * s, a[1] * s, a[2] * s], dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2],
	len: a => Math.hypot(a[0], a[1], a[2]), cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]],
	lerp: (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t],
	norm: a => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
};
const clamp = (x, a, b) => Math.min(Math.max(x, a), b);
let seed = 7;
const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const SEG = 7;

// ---------------------------------------------------------------- shapes
const MEAT = 0, BONE = 1, DARK = 2, GUM = 3;   // what a shape is made of

// A muscle: bends from a through m to b, thin at its ends, thick in its belly. `out`: the way its
// outside faces (its fibres are counted from there).
function muscle(a, m, b, r0, r1, r2, kind = MEAT, o = {}) {
	if (m === null) m = V.lerp(a, b, 0.5);
	const pts = [], rad = [], at = [0];
	for (let i = 0; i <= SEG; i++) {
		const t = i / SEG, u = 1 - t;
		pts.push([0, 1, 2].map(k => u * u * a[k] + 2 * u * t * (2 * m[k] - 0.5 * (a[k] + b[k])) + t * t * b[k]));
		rad.push((r0 * u + r2 * t) + (r1 - 0.5 * (r0 + r2)) * Math.pow(Math.sin(Math.PI * t), 0.8));
		if (i > 0) at.push(at[i - 1] + V.len(V.sub(pts[i], pts[i - 1])));
	}
	let lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9]; const R = Math.max(...rad);
	for (const p of pts) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], p[k] - R); hi[k] = Math.max(hi[k], p[k] + R); }
	return { pts, rad, at, kind, lo, hi, shift: rnd() * 5, out: o.out || null, k: o.k ?? 0.035, tendon: o.tendon ?? 0.22, cut: false };
}
const ball = (c, r, kind = MEAT, o = {}) => muscle(c, null, V.add(c, [0, 0.001, 0]), r, r, r, kind, { tendon: 0, ...o });
const hole = (a, b, r0, r1, k = 0.02) => Object.assign(muscle(a, null, b, r0, (r0 + r1) / 2, r1, DARK), { cut: true, k });
// A fan of muscles from a line (a1..a2) to a small place (b1..b2).
function fan(n, a1, a2, b1, b2, bulge, r0, r1, r2, o = {}) {
	const out = [];
	for (let i = 0; i < n; i++) {
		const t = n === 1 ? 0.5 : i / (n - 1), a = V.lerp(a1, a2, t), b = V.lerp(b1, b2, t);
		out.push(muscle(a, V.add(V.lerp(a, b, 0.5), bulge), b, r0, r1 * (0.9 + rnd() * 0.2), r2, o.kind ?? MEAT, o));
	}
	return out;
}

function near(s, p) {   // [distance, where along (m), how far along 0..1, segment, share]
	let best = 1e9, bi = 0, bt = 0;
	for (let i = 0; i < SEG; i++) {
		const a = s.pts[i], b = s.pts[i + 1], ab = V.sub(b, a), l2 = V.dot(ab, ab);
		const t = l2 > 1e-12 ? clamp(V.dot(V.sub(p, a), ab) / l2, 0, 1) : 0;
		const d = Math.hypot(p[0] - a[0] - ab[0] * t, p[1] - a[1] - ab[1] * t, p[2] - a[2] - ab[2] * t) - (s.rad[i] + (s.rad[i + 1] - s.rad[i]) * t);
		if (d < best) { best = d; bi = i; bt = t; }
	}
	return [best, bi, bt];
}
function boxd(s, p) {
	const x = Math.max(s.lo[0] - p[0], 0, p[0] - s.hi[0]), y = Math.max(s.lo[1] - p[1], 0, p[1] - s.hi[1]), z = Math.max(s.lo[2] - p[2], 0, p[2] - s.hi[2]);
	return Math.hypot(x, y, z);
}
function field(shapes, q, mirror, want) {
	const p = mirror ? [Math.abs(q[0]), q[1], q[2]] : q;
	let d = 1e9, d1 = 1e9, d2 = 1e9, who = null, how = null;
	for (const s of shapes) {
		if (s.cut) continue;
		if (boxd(s, p) > Math.min(d, 0.5) + 0.12) continue;
		const n = near(s, p), x = n[0];
		if (x < d1) { d2 = d1; d1 = x; who = s; how = n; } else if (x < d2) d2 = x;
		const h = Math.max(s.k - Math.abs(d - x), 0) / s.k;
		d = Math.min(d, x) - h * h * s.k * 0.25;
	}
	let holed = 0;
	for (const s of shapes) if (s.cut) {
		const x = -near(s, p)[0];
		const h = Math.max(s.k - Math.abs(d - x), 0) / s.k;
		if (x > d - 0.01) holed = clamp((x - d + 0.01) / 0.02, 0, 1);
		d = Math.max(d, x) + h * h * s.k * 0.25;
	}
	return want ? { d, who, how, gap: d2 - d1, holed, p } : d;
}

// ---------------------------------------------------------------- shapes to a skin (surface nets)
function skin(shapes, cell, mirror = false) {
	const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
	for (const s of shapes) if (!s.cut) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], s.lo[k]); hi[k] = Math.max(hi[k], s.hi[k]); }
	if (mirror) lo[0] = -hi[0];
	const n = [0, 1, 2].map(k => Math.ceil((hi[k] - lo[k]) / cell) + 5);
	const o = [0, 1, 2].map(k => (lo[k] + hi[k]) / 2 - (n[k] - 1) / 2 * cell);
	const at = (i, j, k) => i + n[0] * (j + n[1] * k), val = new Float32Array(n[0] * n[1] * n[2]);
	for (let k = 0; k < n[2]; k++) for (let j = 0; j < n[1]; j++) for (let i = 0; i < n[0]; i++)
		val[at(i, j, k)] = field(shapes, [o[0] + i * cell, o[1] + j * cell, o[2] + k * cell], mirror);
	const id = new Int32Array(val.length).fill(-1), P = [], idx = [];
	for (let k = 0; k < n[2] - 1; k++) for (let j = 0; j < n[1] - 1; j++) for (let i = 0; i < n[0] - 1; i++) {
		let sum = [0, 0, 0], c = 0;
		const v = []; for (let b = 0; b < 8; b++) v.push(val[at(i + (b & 1), j + (b >> 1 & 1), k + (b >> 2 & 1))]);
		for (let a = 0; a < 8; a++) for (const bit of [1, 2, 4]) if (!(a & bit)) {
			const b = a | bit;
			if ((v[a] < 0) !== (v[b] < 0)) {
				const t = v[a] / (v[a] - v[b]);
				sum[0] += (a & 1) + (bit === 1 ? t : 0); sum[1] += (a >> 1 & 1) + (bit === 2 ? t : 0); sum[2] += (a >> 2 & 1) + (bit === 4 ? t : 0); c++;
			}
		}
		if (c) { id[at(i, j, k)] = P.length; P.push([o[0] + (i + sum[0] / c) * cell, o[1] + (j + sum[1] / c) * cell, o[2] + (k + sum[2] / c) * cell]); }
	}
	for (let k = 1; k < n[2] - 1; k++) for (let j = 1; j < n[1] - 1; j++) for (let i = 1; i < n[0] - 1; i++) {
		const a = val[at(i, j, k)];
		const quad = (q, flip) => { if (q.some(x => x < 0)) return; flip ? idx.push(q[0], q[2], q[1], q[0], q[3], q[2]) : idx.push(q[0], q[1], q[2], q[0], q[2], q[3]); };
		if ((a < 0) !== (val[at(i + 1, j, k)] < 0)) quad([id[at(i, j, k)], id[at(i, j - 1, k)], id[at(i, j - 1, k - 1)], id[at(i, j, k - 1)]], a < 0);
		if ((a < 0) !== (val[at(i, j + 1, k)] < 0)) quad([id[at(i, j, k)], id[at(i, j, k - 1)], id[at(i - 1, j, k - 1)], id[at(i - 1, j, k)]], a < 0);
		if ((a < 0) !== (val[at(i, j, k + 1)] < 0)) quad([id[at(i, j, k)], id[at(i - 1, j, k)], id[at(i - 1, j - 1, k)], id[at(i, j - 1, k)]], a < 0);
	}
	const N = [], UV = [], C = [];
	const grad = (p, h) => V.norm([0, 1, 2].map(a => { const x = p.slice(), y = p.slice(); x[a] += h; y[a] -= h; return field(shapes, x, mirror) - field(shapes, y, mirror); }));
	for (let i = 0; i < P.length; i++) {
		for (let s = 0; s < 2; s++) P[i] = V.sub(P[i], V.mul(grad(P[i], 0.004), clamp(field(shapes, P[i], mirror), -cell * 0.4, cell * 0.4)));
		const g = grad(P[i], 0.005), f = field(shapes, V.add(P[i], V.mul(g, 0.001)), mirror, true);
		N.push(g);
		let ao = 1;
		for (const [h, w] of [[0.02, 5], [0.05, 3.2], [0.11, 1.8], [0.2, 0.9]]) ao -= w * Math.max(h - field(shapes, V.add(P[i], V.mul(g, h)), mirror), 0);
		const crease = clamp(f.gap / 0.022, 0, 1);
		const s = f.who, [, si, st] = f.how, a = s.pts[si], b = s.pts[si + 1];
		const along = s.at[si] + (s.at[si + 1] - s.at[si]) * st, t = along / Math.max(s.at[SEG], 0.001);
		const ax = V.norm(V.sub(b, a)), c = V.lerp(a, b, st);
		let ref = s.out || V.norm(V.sub(c, [0, c[1] - 0.2, c[2]]));
		ref = V.norm(V.sub(ref, V.mul(ax, V.dot(ref, ax))));
		const side = V.cross(ax, ref), r = V.sub(f.p, c);
		UV.push([Math.atan2(V.dot(r, side), V.dot(r, ref)) * Math.max(s.rad[si], 0.03) + s.shift, along + s.shift]);
		const end = s.tendon > 0 ? clamp(1 - Math.min(t, 1 - t) / s.tendon, 0, 1) : 0;
		C.push([s.kind === BONE ? 1 : 0, clamp(ao, 0.04, 1) * (0.45 + 0.55 * crease), s.kind === MEAT ? end : (s.kind === GUM ? 0.45 : 0), Math.max(s.kind === DARK ? 1 : 0, f.holed)]);
	}
	return { P, N, UV, C, idx };
}

// ---------------------------------------------------------------- ribs, teeth, claws, tatters: built as tubes
// Through `pts`, as thick as `rad` there; `flat` squashes it one way. kind as above, `dark`: 0..1.
function tube(pts, rad, sides = 7, kind = BONE, o = {}) {
	const m = { P: [], N: [], UV: [], C: [], idx: [] }, n = pts.length;
	let up = o.up || [0, 1, 0]; let run = 0; const shift = rnd() * 5;
	for (let i = 0; i < n; i++) {
		const t = V.norm(V.sub(pts[Math.min(i + 1, n - 1)], pts[Math.max(i - 1, 0)]));
		let x = V.cross(t, up); x = V.len(x) > 0.05 ? V.norm(x) : V.norm(V.cross(t, [1, 0, 0.1]));
		const y = V.cross(x, t);
		if (i > 0) run += V.len(V.sub(pts[i], pts[i - 1]));
		for (let s = 0; s <= sides; s++) {
			const a = s / sides * Math.PI * 2, cx = Math.cos(a), cy = Math.sin(a) * (o.flat ?? 1);
			const d = V.add(V.mul(x, cx), V.mul(y, cy));
			m.P.push(V.add(pts[i], V.mul(d, rad[i])));
			m.N.push(V.norm(V.add(V.mul(x, Math.cos(a)), V.mul(y, Math.sin(a) / Math.max(o.flat ?? 1, 0.2)))));
			m.UV.push([a * Math.max(rad[i], 0.02) + shift, run + shift]);
			const k = i / (n - 1), root = o.root ?? 0;   // (blood where it comes out of the flesh)
			m.C.push([kind === BONE ? 1 : 0, clamp((o.ao ?? 0.95) - root * Math.pow(1 - k, 3), 0.05, 1), o.tendon ?? 0, o.dark ?? 0]);
		}
	}
	for (let i = 0; i < n - 1; i++) for (let s = 0; s < sides; s++) {
		const a = i * (sides + 1) + s, b = a + sides + 1;
		m.idx.push(a, a + 1, b, a + 1, b + 1, b);
	}
	return m;
}
// A spike (tooth, claw, bone end) from a, bending by `bend` on its way, `l` long.
function spike(a, way, l, r, bend = [0, 0, 0], sides = 6, o = {}) {
	const pts = [], rad = [], n = o.n ?? 4;
	for (let i = 0; i <= n; i++) { const t = i / n; pts.push(V.add(V.add(a, V.mul(way, l * t)), V.mul(bend, t * t))); rad.push(r * Math.pow(1 - t, 0.75) + 0.0012); }
	return tube(pts, rad, sides, o.kind ?? BONE, { root: 0.55, ...o });
}
const bez = (a, m, b, n) => Array.from({ length: n + 1 }, (_, i) => { const t = i / n, u = 1 - t; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * m[k] + t * t * b[k]); });
// A strip of torn hide hanging down from a.
function tatter(a, l, w, sway = [0, 0, 0]) {
	const pts = [], rad = [];
	for (let i = 0; i <= 5; i++) { const t = i / 5; pts.push(V.add(a, [sway[0] * t * t + (rnd() - 0.5) * 0.02, -l * t, sway[2] * t * t + (rnd() - 0.5) * 0.02])); rad.push(w * (1 - t * 0.85) * (0.8 + rnd() * 0.4)); }
	return tube(pts, rad, 5, MEAT, { flat: 0.18, up: [sway[2] + 0.01, 0, 1], dark: 0.75, ao: 0.6 });
}
function flipX(m) {
	const f = v => [-v[0], v[1], v[2]], idx = [];
	for (let i = 0; i < m.idx.length; i += 3) idx.push(m.idx[i], m.idx[i + 2], m.idx[i + 1]);
	return { P: m.P.map(f), N: m.N.map(f), UV: m.UV, C: m.C, idx };
}
const both = m => [m, flipX(m)];
function join(list, pivot = [0, 0, 0]) {
	const o = { P: [], N: [], UV: [], C: [], idx: [] };
	for (const m of list) { const b = o.P.length; for (const p of m.P) o.P.push(V.sub(p, pivot)); o.N.push(...m.N); o.UV.push(...m.UV); o.C.push(...m.C); for (const i of m.idx) o.idx.push(i + b); }
	return o;
}

module.exports = { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, flipX, both, join, rnd, field };
if (require.main === module) {
	const pieces = require('./' + process.argv[2] + '.js').build();
	const out = {}; let tris = 0;
	for (const [name, m] of Object.entries(pieces)) {
		out[name] = { p: m.P.flat().map(x => +x.toFixed(5)), n: m.N.flat().map(x => +x.toFixed(4)), uv: m.UV.flat().map(x => +x.toFixed(4)), c: m.C.flat().map(x => +x.toFixed(3)), i: m.idx, ...(m.plain ? { plain: true } : {}) };   // (plain: no lighter versions)
		console.log(name.padEnd(12), m.idx.length / 3); tris += m.idx.length / 3;
	}
	console.log('all', tris);
	fs.writeFileSync(process.argv[3] + '/' + process.argv[2] + '.json', JSON.stringify(out));
}
