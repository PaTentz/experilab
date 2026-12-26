// The tool all that is in the park and its people are carved with (docs/comic_look.md, "The park"): soft shapes melted together, with paint, fine wrinkles and folds.
//   node tools/park/carve.js <file> <folder> [pieces]     reads tools/park/<file>.js, writes <folder>/<file>.<piece>.json
//   godot --headless --path . -s res://tools/park/save.gd -- --lab-defaults <folder>/<file>.<piece>.json ...
// Metres; forward is -Z, up is Y. A stuff (group) is what a shape is made of: { kind, col(p, n, i), bump(p) }; shapes of one stuff melt together, two stuffs meet in an edge.
const fs = require('fs');
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], len = a => Math.hypot(a[0], a[1], a[2]), norm = a => { const l = len(a) || 1; return mul(a, 1 / l); };
const cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], mix = (a, b, t) => a + (b - a) * t, lerp = (a, b, t) => a.map((x, i) => mix(x, b[i], t));
const clamp = (x, a = 0, b = 1) => Math.min(Math.max(x, a), b), step = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
let seed = 11;
const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const reseed = s => { seed = s; };
const hash = (x, y, z) => { let h = Math.imul(x, 374761393) ^ Math.imul(y, 668265263) ^ Math.imul(z, 2147483647 - 7919); h = Math.imul(h ^ (h >>> 13), 1274126177); return ((h ^ (h >>> 16)) >>> 0) / 4294967295; };
function noise(x, y, z) {
	const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z); let u = x - i, v = y - j, w = z - k; u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w);
	return mix(mix(mix(hash(i, j, k), hash(i + 1, j, k), u), mix(hash(i, j + 1, k), hash(i + 1, j + 1, k), u), v), mix(mix(hash(i, j, k + 1), hash(i + 1, j, k + 1), u), mix(hash(i, j + 1, k + 1), hash(i + 1, j + 1, k + 1), u), v), w);
}
const ridge = x => 1 - Math.abs(2 * (x - Math.floor(x)) - 1);   // 0 at whole numbers, 1 between

// ---------------------------------------------------------------- shapes
const SEG = 7;
// Bends from a through m to b, r0, r1, r2 thick there.
function limb(stuff, a, m, b, r0, r1, r2, o = {}) {
	if (m === null) m = lerp(a, b, 0.5);
	const X = [], Y = [], Z = [], R = [];
	for (let i = 0; i <= SEG; i++) {
		const t = i / SEG, u = 1 - t, q = k => u * u * a[k] + 2 * u * t * (2 * m[k] - 0.5 * (a[k] + b[k])) + t * t * b[k];
		X.push(q(0)); Y.push(q(1)); Z.push(q(2)); R.push(u * u * r0 + 2 * u * t * (2 * r1 - 0.5 * (r0 + r2)) + t * t * r2);
	}
	const big = Math.max(...R), flat = o.flat || null;   // flat: [way, share] squashed along that way
	const d = (x, y, z) => {
		let best = 1e9;
		for (let i = 0; i < SEG; i++) {
			const ax = X[i], ay = Y[i], az = Z[i], bx = X[i + 1] - ax, by = Y[i + 1] - ay, bz = Z[i + 1] - az, l2 = bx * bx + by * by + bz * bz;
			let px = x - ax, py = y - ay, pz = z - az, t = l2 > 1e-12 ? (px * bx + py * by + pz * bz) / l2 : 0; t = t < 0 ? 0 : t > 1 ? 1 : t;
			px -= bx * t; py -= by * t; pz -= bz * t;
			const r = R[i] + (R[i + 1] - R[i]) * t; let e;
			if (flat) { const f = flat[0], h = (px * f[0] + py * f[1] + pz * f[2]) * (1 / flat[1] - 1); px += f[0] * h; py += f[1] * h; pz += f[2] * h; e = (Math.sqrt(px * px + py * py + pz * pz) - r) * Math.sqrt(flat[1]); }
			else e = Math.sqrt(px * px + py * py + pz * pz) - r;
			if (e < best) best = e;
		}
		return best;
	};
	const lo = [Math.min(...X) - big, Math.min(...Y) - big, Math.min(...Z) - big], hi = [Math.max(...X) + big, Math.max(...Y) + big, Math.max(...Z) + big];
	return { stuff, d, lo, hi, k: o.k ?? 0.012, cut: !!o.cut, late: !!o.late };
}
const ball = (stuff, c, r, o) => limb(stuff, c, null, add(c, [0, 1e-4, 0]), r, r, r, o);
// Turned by rot (round X, then Y, then Z).
function turn(r) { const [a, b, c] = r, [cx, sx, cy, sy, cz, sz] = [Math.cos(a), Math.sin(a), Math.cos(b), Math.sin(b), Math.cos(c), Math.sin(c)]; return ([x, y, z]) => { [y, z] = [y * cx - z * sx, y * sx + z * cx]; [x, z] = [x * cy + z * sy, -x * sy + z * cy]; return [x * cz - y * sz, x * sz + y * cz, z]; }; }
function axes(r) { const t = turn(r); return [t([1, 0, 0]), t([0, 1, 0]), t([0, 0, 1])]; }
function egg(stuff, c, r, rot = [0, 0, 0], o = {}) {
	const [ex, ey, ez] = axes(rot), R = Math.max(...r);
	const d = (x, y, z) => { x -= c[0]; y -= c[1]; z -= c[2]; const a = (x * ex[0] + y * ex[1] + z * ex[2]) / r[0], b = (x * ey[0] + y * ey[1] + z * ey[2]) / r[1], e = (x * ez[0] + y * ez[1] + z * ez[2]) / r[2]; const k0 = Math.sqrt(a * a + b * b + e * e), k1 = Math.sqrt(a * a / r[0] / r[0] + b * b / r[1] / r[1] + e * e / r[2] / r[2]); return k1 < 1e-9 ? -Math.min(...r) : k0 * (k0 - 1) / k1; };
	return { stuff, d, lo: c.map(q => q - R), hi: c.map(q => q + R), k: o.k ?? 0.012, cut: !!o.cut, late: !!o.late };
}
function block(stuff, c, h, rot = [0, 0, 0], round = 0.004, o = {}) {
	const [ex, ey, ez] = axes(rot), R = Math.hypot(...h);
	const d = (x, y, z) => { x -= c[0]; y -= c[1]; z -= c[2]; const a = Math.abs(x * ex[0] + y * ex[1] + z * ex[2]) - h[0] + round, b = Math.abs(x * ey[0] + y * ey[1] + z * ey[2]) - h[1] + round, e = Math.abs(x * ez[0] + y * ez[1] + z * ez[2]) - h[2] + round; return Math.hypot(Math.max(a, 0), Math.max(b, 0), Math.max(e, 0)) + Math.min(Math.max(a, b, e), 0) - round; };
	return { stuff, d, lo: c.map(q => q - R), hi: c.map(q => q + R), k: o.k ?? 0.003, cut: !!o.cut, late: !!o.late };
}
const shape = (stuff, d, lo, hi, o = {}) => ({ stuff, d, lo, hi, k: o.k ?? 0.004, cut: !!o.cut, late: !!o.late });
const flip = s => ({ ...s, d: (x, y, z) => s.d(-x, y, z), lo: [-s.hi[0], s.lo[1], s.lo[2]], hi: [-s.lo[0], s.hi[1], s.hi[2]] });
const pair = s => [s, flip(s)];

// ---------------------------------------------------------------- shapes to a skin
function field(shapes) {
	const stuffs = [...new Set(shapes.map(s => s.stuff))], own = stuffs.map(g => shapes.filter(s => s.stuff === g && !s.cut && !s.late)), late = stuffs.map(g => shapes.filter(s => s.stuff === g && s.late)), cuts = stuffs.map(g => shapes.filter(s => s.stuff === g && s.cut));
	const f = (x, y, z, who) => {
		let best = 1e9, bi = 0;
		for (let g = 0; g < stuffs.length; g++) {
			let d = 1e9;
			for (const s of own[g]) {
				const bx = Math.max(s.lo[0] - x, 0, x - s.hi[0]), by = Math.max(s.lo[1] - y, 0, y - s.hi[1]), bz = Math.max(s.lo[2] - z, 0, z - s.hi[2]), b2 = bx * bx + by * by + bz * bz, lim = Math.min(d, best + 0.02, 0.4) + s.k;
				if (b2 > 0 && (lim < 0 || b2 > lim * lim)) { if (d > 1e8) d = Math.min(d, 1e7); continue; }
				const e = s.d(x, y, z), h = Math.max(s.k - Math.abs(d - e), 0) / s.k; d = Math.min(d, e) - h * h * s.k * 0.25;
			}
			for (const s of cuts[g]) { const e = -s.d(x, y, z), h = Math.max(s.k - Math.abs(d - e), 0) / s.k; d = Math.max(d, e) + h * h * s.k * 0.25; }
			for (const s of late[g]) { const e = s.d(x, y, z), h = Math.max(s.k - Math.abs(d - e), 0) / s.k; d = Math.min(d, e) - h * h * s.k * 0.25; }   // (put on after the holes were cut: eyelids)
			if (stuffs[g].bump && Math.abs(d) < 0.04) d -= stuffs[g].bump([x, y, z]);
			if (d < best) { best = d; bi = g; }
		}
		if (who) who.g = stuffs[bi];
		return Math.min(best, 0.4);
	};
	return f;
}
function skin(shapes, cell, o = {}) {
	const lo = [1e9, 1e9, 1e9], hi = [-1e9, -1e9, -1e9];
	for (const s of shapes) if (!s.cut) for (let k = 0; k < 3; k++) { lo[k] = Math.min(lo[k], s.lo[k]); hi[k] = Math.max(hi[k], s.hi[k]); }
	const f = field(shapes), B = 6, n = [0, 1, 2].map(k => Math.ceil((hi[k] - lo[k]) / cell / B + 1) * B + 1), at0 = [0, 1, 2].map(k => (lo[k] + hi[k]) / 2 - (n[k] - 1) / 2 * cell + cell * 0.137);
	const id = (i, j, k) => i + n[0] * (j + n[1] * k), val = new Float32Array(n[0] * n[1] * n[2]).fill(1);
	const reach = cell * B * 0.87 + 0.006;
	for (let c = 0; c < n[2] - 1; c += B) for (let b = 0; b < n[1] - 1; b += B) for (let a = 0; a < n[0] - 1; a += B) {
		const m = f(at0[0] + (a + B / 2) * cell, at0[1] + (b + B / 2) * cell, at0[2] + (c + B / 2) * cell), far = Math.abs(m) > reach * 1.35;
		for (let k = c; k <= c + B; k++) for (let j = b; j <= b + B; j++) for (let i = a; i <= a + B; i++) { const q = id(i, j, k); if (far) { if (val[q] === 1) val[q] = m > 0 ? 1.0001 : -1; } else if (Math.abs(val[q]) >= 1) val[q] = f(at0[0] + i * cell, at0[1] + j * cell, at0[2] + k * cell); }
	}
	const vid = new Int32Array(val.length).fill(-1), P = [], idx = [], v = new Float32Array(8);
	for (let k = 0; k < n[2] - 1; k++) for (let j = 0; j < n[1] - 1; j++) for (let i = 0; i < n[0] - 1; i++) {
		let neg = 0; for (let b = 0; b < 8; b++) { v[b] = val[id(i + (b & 1), j + (b >> 1 & 1), k + (b >> 2 & 1))]; if (v[b] < 0) neg++; }
		if (neg === 0 || neg === 8) continue;
		let sx = 0, sy = 0, sz = 0, c = 0;
		for (let a = 0; a < 8; a++) for (let bit = 1; bit < 8; bit <<= 1) if (!(a & bit) && (v[a] < 0) !== (v[a | bit] < 0)) { const t = v[a] / (v[a] - v[a | bit]); sx += (a & 1) + (bit === 1 ? t : 0); sy += (a >> 1 & 1) + (bit === 2 ? t : 0); sz += (a >> 2 & 1) + (bit === 4 ? t : 0); c++; }
		vid[id(i, j, k)] = P.length; P.push([at0[0] + (i + sx / c) * cell, at0[1] + (j + sy / c) * cell, at0[2] + (k + sz / c) * cell]);
	}
	const quad = (a, b, c, d, fl) => { if (a < 0 || b < 0 || c < 0 || d < 0) return; fl ? idx.push(a, c, b, a, d, c) : idx.push(a, b, c, a, c, d); };
	for (let k = 1; k < n[2] - 1; k++) for (let j = 1; j < n[1] - 1; j++) for (let i = 1; i < n[0] - 1; i++) {
		const a = val[id(i, j, k)] < 0;
		if (a !== (val[id(i + 1, j, k)] < 0)) quad(vid[id(i, j, k)], vid[id(i, j - 1, k)], vid[id(i, j - 1, k - 1)], vid[id(i, j, k - 1)], a);
		if (a !== (val[id(i, j + 1, k)] < 0)) quad(vid[id(i, j, k)], vid[id(i, j, k - 1)], vid[id(i - 1, j, k - 1)], vid[id(i - 1, j, k)], a);
		if (a !== (val[id(i, j, k + 1)] < 0)) quad(vid[id(i, j, k)], vid[id(i - 1, j, k)], vid[id(i - 1, j - 1, k)], vid[id(i, j - 1, k)], a);
	}
	const N = [], C = [], UV = [], K = [], who = {}, F = p => f(p[0], p[1], p[2]), big = o.big ?? 1;
	const grad = (p, h) => norm([f(p[0] + h, p[1], p[2]) - f(p[0] - h, p[1], p[2]), f(p[0], p[1] + h, p[2]) - f(p[0], p[1] - h, p[2]), f(p[0], p[1], p[2] + h) - f(p[0], p[1], p[2] - h)]);
	for (let i = 0; i < P.length; i++) {
		for (let s = 0; s < 2; s++) P[i] = sub(P[i], mul(grad(P[i], cell * 0.5), clamp(F(P[i]), -cell * 0.45, cell * 0.45)));
		const g = grad(P[i], cell * 0.45), p = P[i]; N.push(g);
		let ao = 1; for (const [h, w] of [[0.012, 9], [0.03, 5], [0.07, 2.2], [0.14, 1.1]]) ao -= w / big * Math.max(h * big - F(add(p, mul(g, h * big))), 0);
		const h = o.ink ?? 0.007, ink = clamp(1 - F(add(p, mul(g, h))) / h), out = clamp(1 + F(sub(p, mul(g, h))) / h);
		f(p[0] - g[0] * cell * 0.15, p[1] - g[1] * cell * 0.15, p[2] - g[2] * cell * 0.15, who);
		const info = { ao: clamp(ao, 0.05, 1), ink, out }, c = who.g.col(p, g, info);
		C.push([clamp(c[0]), clamp(c[1]), clamp(c[2]), info.ao]); K.push([who.g.kind, clamp(info.ink)]);
		UV.push(who.g.uv ? who.g.uv(p, g) : [Math.abs(g[0]) > 0.7 ? p[2] : p[0], p[1]]);
	}
	return { P, N, C, UV, K, idx };
}

// ---------------------------------------------------------------- hair, straps, wire: tubes
function tube(stuff, pts, rad, sides = 5, o = {}) {
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, n = pts.length; let run = 0;
	for (let i = 0; i < n; i++) {
		const t = norm(sub(pts[Math.min(i + 1, n - 1)], pts[Math.max(i - 1, 0)])); let x = cross(t, o.up || [0, 1, 0]); x = len(x) > 0.05 ? norm(x) : norm(cross(t, [1, 0, 0.1])); const y = cross(x, t), fl = o.flat ?? 1;
		if (i) run += len(sub(pts[i], pts[i - 1]));
		for (let s = 0; s <= sides; s++) {
			const a = s / sides * Math.PI * 2, d = add(mul(x, Math.cos(a)), mul(y, Math.sin(a) * fl)), nn = norm(add(mul(x, Math.cos(a)), mul(y, Math.sin(a) / Math.max(fl, 0.2)))), p = add(pts[i], mul(d, rad[i])), info = { ao: o.ao ?? 0.95, ink: o.ink ?? 0, out: 0, along: i / (n - 1) }, c = stuff.col(p, nn, info);
			m.P.push(p); m.N.push(nn); m.C.push([clamp(c[0]), clamp(c[1]), clamp(c[2]), clamp(info.ao)]); m.UV.push([a * rad[i], run]); m.K.push([stuff.kind, clamp(info.ink)]);
		}
	}
	for (let i = 0; i < n - 1; i++) for (let s = 0; s < sides; s++) { const a = i * (sides + 1) + s, b = a + sides + 1; m.idx.push(a, a + 1, b, a + 1, b + 1, b); }
	return m;
}
const bez = (a, m, b, n) => Array.from({ length: n + 1 }, (_, i) => { const t = i / n, u = 1 - t; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * m[k] + t * t * b[k]); });
// One hair (or a lock of them) from a, first along `way`, then falling: thin at its end.
function lock(stuff, a, way, l, r, fall = [0, -1, 0], o = {}) { const m = add(a, mul(way, l * 0.45)), b = add(m, mul(norm(add(mul(way, 0.35), fall)), l * 0.6)), n = o.n ?? 5; return tube(stuff, bez(a, m, b, n), Array.from({ length: n + 1 }, (_, i) => r * Math.pow(1 - i / n, 0.6) + r * 0.08), o.sides ?? 4, { flat: 0.55, ...o }); }
function leaf(stuff, a, way, up, l, w, o = {}) {
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, n = 5, x = norm(cross(way, up)), droop = o.droop ?? 0.35, y0 = norm(cross(x, way)), id = rnd();
	for (let i = 0; i <= n; i++) {
		const t = i / n, bend = t * t * droop * l, c = add(add(a, mul(way, l * t * (1 - 0.12 * droop * t))), mul(y0, -bend)), ww = w * (i === 0 ? 0.10 : i === n ? 0.02 : Math.pow(Math.sin(Math.PI * Math.pow(t, 0.75)), 0.8) * (0.82 + 0.36 * rnd()));
		for (const s of [-1, 0, 1]) { const p = add(add(c, mul(x, ww * s)), mul(y0, s ? ww * (o.fold ?? 0.35) : 0)), nn = norm(add(y0, mul(x, -s * 0.5))), info = { ao: o.ao ?? 0.95, ink: s ? 0 : 0.35, out: 0, along: t, id, side: s }, q = stuff.col(p, nn, info); m.P.push(p); m.N.push(nn); m.C.push([clamp(q[0]), clamp(q[1]), clamp(q[2]), info.ao]); m.UV.push([s * ww, t * l]); m.K.push([stuff.kind, info.ink]); }
	}
	for (let i = 0; i < n; i++) for (let s = 0; s < 2; s++) { const p = i * 3 + s, q = p + 3; m.idx.push(p, p + 1, q, p + 1, q + 1, q); }
	return m;
}
function join(list, o = {}) {
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [] }, s = o.size ?? 1, at = o.pivot || [0, 0, 0];
	for (const q of list.flat()) { const b = m.P.length; for (const p of q.P) m.P.push(mul(sub(p, at), s)); m.N.push(...q.N); m.C.push(...q.C); for (const u of q.UV) m.UV.push(mul([...u, 0], s).slice(0, 2)); m.K.push(...q.K); for (const i of q.idx) m.idx.push(i + b); }
	return m;
}
const mirror = m => { const idx = []; for (let i = 0; i < m.idx.length; i += 3) idx.push(m.idx[i], m.idx[i + 2], m.idx[i + 1]); return { ...m, P: m.P.map(p => [-p[0], p[1], p[2]]), N: m.N.map(p => [-p[0], p[1], p[2]]), idx }; };
module.exports = { add, sub, mul, dot, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, hash, ridge, limb, ball, egg, block, shape, flip, pair, skin, field, tube, bez, lock, leaf, join, mirror, turn };

if (require.main === module) {
	const [, , file, to, only] = process.argv, makes = require('./' + file + '.js');
	const names = only ? only.split(',') : Object.keys(makes.pieces);
	if (names.length > 1) {   // (each piece on its own core)
		const { spawn } = require('child_process'); let left = names.slice(), on = 0;
		const next = () => { while (on < 6 && left.length) { on++; spawn(process.execPath, [__filename, file, to, left.shift()], { stdio: 'inherit' }).on('exit', c => { on--; if (c) process.exitCode = 1; next(); }); } }; next();
	} else {
		const t = Date.now(), m = makes.pieces[names[0]](), r = (x, d) => +x.toFixed(d);
		fs.writeFileSync(`${to}/${file}.${names[0]}.json`, JSON.stringify({ p: m.P.flat().map(x => r(x, 5)), n: m.N.flat().map(x => r(x, 3)), c: m.C.flat().map(x => r(x, 3)), uv: m.UV.flat().map(x => r(x, 4)), k: m.K.flat().map(x => r(x, 3)), i: m.idx, plain: !!m.plain, bend: m.bend || null, f: m.F ? m.F.flat().map(x => r(x, 4)) : null, solids: m.solids ? m.solids.map(h => h.flat().map(x => r(x, 3))) : null }));
		console.log(names[0].padEnd(12), m.idx.length / 3, 'faces', ((Date.now() - t) / 1000).toFixed(1), 's');
	}
}
