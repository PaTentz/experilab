// The brush: draws ink on one piece of a body as a comic artist would lay it down: solid black in what's hollow, brush strokes that run out of the black
// and taper off along the form, creases at the joints, and flat painted tones under it. (tools/comic/make.js uses it.)
// A sheet's red = the ink (how far inside a line: over a half is black, so an edge stays sharp however near you are), green = the strokes light
// breaks up into at its edge, blue = how light the paint is there.
const fs = require('fs'), path = require('path');
const V = {
	add: (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]], sub: (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], mul: (a, k) => [a[0] * k, a[1] * k, a[2] * k],
	dot: (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], len: a => Math.hypot(a[0], a[1], a[2]),
	norm: a => { const l = Math.hypot(a[0], a[1], a[2]) || 1; return [a[0] / l, a[1] / l, a[2] / l]; },
	cross: (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], lerp: (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t],
};
const clamp = (x, a, b) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let seed = 1; const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const h3 = (x, y, z) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263) + Math.imul(z, 1274126177)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
function noise(x, y, z) {
	const i = Math.floor(x), j = Math.floor(y), k = Math.floor(z), s = t => t * t * (3 - 2 * t), a = s(x - i), b = s(y - j), c = s(z - k);
	const l = (u, v, t) => u + (v - u) * t, r = (jj, kk) => l(h3(i, jj, kk), h3(i + 1, jj, kk), a);
	return l(l(r(j, k), r(j + 1, k), b), l(r(j, k + 1), r(j + 1, k + 1), b), c);
}
const REACH = 0.004;   // (metres: how far from a line's edge the sheet still says how far)

class Piece {
	constructor(name, o = {}) {   // (o: raw = the folder with its numbers, big = drawn this many times bigger, fine = no side of a triangle longer than this, all = no cords)
		this.name = name; this.o = o;
		const b = fs.readFileSync(path.join(o.raw, name + '.bin')), n = b.readUInt32LE(0), ni = b.readUInt32LE(4);
		this.w = b.readUInt32LE(8); this.h = b.readUInt32LE(12); this.n = n;
		let at = 16; const f = c => { const a = new Float32Array(b.buffer.slice(b.byteOffset + at, b.byteOffset + at + n * c * 4)); at += n * c * 4; return a; };
		this.P = f(3); this.N = f(3); this.C = f(4); this.U = f(2);
		this.I = new Int32Array(b.buffer.slice(b.byteOffset + at, b.byteOffset + at + ni * 4));
		if (o.big) this.P = this.P.map(x => x * o.big);
		if (o.fine) this.split(o.fine);
		if (o.all) { this.hide = new Uint8Array(this.n).fill(1); this.cords = []; } else this.weld();
		this.shape(); this.sheet();
	}
	p(i) { return [this.P[i * 3], this.P[i * 3 + 1], this.P[i * 3 + 2]]; }
	nor(i) { return [this.N[i * 3], this.N[i * 3 + 1], this.N[i * 3 + 2]]; }

	split(long) {   // big flat triangles in smaller ones (the same on the sheet), so there's a point near everywhere
		const a = [this.P, this.N, this.C, this.U].map(x => Array.from(x)), size = [3, 3, 4, 2], out = []; let list = []; for (let t = 0; t < this.I.length; t += 3) list.push([this.I[t], this.I[t + 1], this.I[t + 2]]);
		const mid = new Map(), half = (i, j) => { const k = i < j ? i * 4194304 + j : j * 4194304 + i; if (!mid.has(k)) { mid.set(k, this.n++); a.forEach((x, m) => { for (let c = 0; c < size[m]; c++) x.push((x[i * size[m] + c] + x[j * size[m] + c]) / 2); }); } return mid.get(k); };
		const far = (i, j) => Math.hypot(a[0][i * 3] - a[0][j * 3], a[0][i * 3 + 1] - a[0][j * 3 + 1], a[0][i * 3 + 2] - a[0][j * 3 + 2]);
		while (list.length) { const [i, j, k] = list.pop(), d = [far(i, j), far(j, k), far(k, i)], m = Math.max(...d); if (m <= long) { out.push(i, j, k); continue; } if (m === d[0]) { const h = half(i, j); list.push([i, h, k], [h, j, k]); } else if (m === d[1]) { const h = half(j, k); list.push([i, j, h], [i, h, k]); } else { const h = half(k, i); list.push([i, j, h], [h, j, k]); } }
		[this.P, this.N, this.C, this.U] = a.map(x => new Float32Array(x)); this.I = new Int32Array(out);
	}
	weld() {   // which points hang together: the hide, each stitch, each tatter
		const key = new Map(), up = new Int32Array(this.n), find = i => { while (up[i] !== i) i = up[i] = up[up[i]]; return i; };
		for (let i = 0; i < this.n; i++) { up[i] = i; const k = this.p(i).map(x => Math.round(x * 20000)).join(); if (key.has(k)) up[i] = key.get(k); else key.set(k, i); }
		for (let t = 0; t < this.I.length; t += 3) { const a = find(this.I[t]); up[find(this.I[t + 1])] = a; up[find(this.I[t + 2])] = a; }
		const parts = new Map();
		for (let i = 0; i < this.n; i++) { const r = find(i); if (!parts.has(r)) parts.set(r, []); parts.get(r).push(i); }
		const all = [...parts.values()].sort((a, b) => b.length - a.length);
		this.hide = new Uint8Array(this.n); this.cords = [];
		for (const g of all) {
			const dark = g.reduce((s, i) => s + this.C[i * 4 + 3], 0) / g.length > 0.5;
			if (!dark && (g === all[0] || g.length > 250 || this.name === 'steel')) for (const i of g) this.hide[i] = 1;
			else if (dark && g.length < 90) this.cords.push(g);
		}
	}
	grid(cell, ok) { const g = new Map(); for (let i = 0; i < this.n; i++) if (ok(i)) { const k = Math.floor(this.P[i * 3] / cell) * 73856093 ^ Math.floor(this.P[i * 3 + 1] / cell) * 19349663 ^ Math.floor(this.P[i * 3 + 2] / cell) * 83492791; const l = g.get(k); if (l) l.push(i); else g.set(k, [i]); } return g; }
	near(g, cell, p, r) {
		const out = [], R = Math.ceil(r / cell), c = p.map(x => Math.floor(x / cell)), seen = new Set();
		for (let x = -R; x <= R; x++) for (let y = -R; y <= R; y++) for (let z = -R; z <= R; z++) {
			const k = (c[0] + x) * 73856093 ^ (c[1] + y) * 19349663 ^ (c[2] + z) * 83492791; if (seen.has(k)) continue; seen.add(k);
			for (const i of g.get(k) ?? []) { const d = Math.hypot(this.P[i * 3] - p[0], this.P[i * 3 + 1] - p[1], this.P[i * 3 + 2] - p[2]); if (d < r) out.push([i, d]); }
		}
		return out;
	}
	shape() {   // how hollow it is at every point: a fold (2 cm), a form (5 cm), how much light gets there, whether it looks down
		this.G = this.grid(0.02, i => this.hide[i]);
		const f = this.fold = new Float32Array(this.n), F = this.form = new Float32Array(this.n);
		for (let i = 0; i < this.n; i++) {
			if (!this.hide[i]) continue;
			const p = this.p(i), n = this.nor(i); let a = 0, wa = 0, b = 0, wb = 0;
			for (const [j, d] of this.near(this.G, 0.02, p, 0.055)) {
				if (d < 1e-5 || V.dot(n, this.nor(j)) < -0.2) continue;
				const up = V.dot(n, V.sub(this.p(j), p)) / d;
				if (d < 0.024) { a += up; wa++; } b += up; wb++;
			}
			f[i] = wa ? a / wa : 0; F[i] = wb ? b / wb : 0;
		}
	}
	field(fn) {   // smoothed a little over its neighbours, so shapes have calm edges
		const s = new Float32Array(this.n), o = new Float32Array(this.n);
		for (let i = 0; i < this.n; i++) s[i] = this.hide[i] ? fn(i) : 1;
		for (let i = 0; i < this.n; i++) { if (!this.hide[i]) { o[i] = 1; continue; } let a = 0, w = 0; const n = this.nor(i); for (const [j, d] of this.near(this.G, 0.02, this.p(i), 0.017)) { if (V.dot(n, this.nor(j)) < 0.1) continue; const k = Math.exp(-d * d / 0.00012); a += s[j] * k; w += k; } o[i] = w ? a / w : s[i]; }
		return o;
	}
	// what this field is here, which way it grows along the hide, and where the hide is
	feel(field, p, n) {
		let r = 0.026, l = []; for (let k = 0; k < 3 && l.length < 5; k++, r *= 1.5) l = this.near(this.G, 0.02, p, r).filter(([i]) => !n || V.dot(n, this.nor(i)) > 0.15);
		if (l.length < 4) return null;
		let w = 0, v = 0, c = [0, 0, 0], m = [0, 0, 0];
		for (const e of l) { const k = e[2] = Math.exp(-e[1] * e[1] / 0.00022) + 1e-6; w += k; v += field[e[0]] * k; c = V.add(c, V.mul(this.p(e[0]), k)); m = V.add(m, V.mul(this.nor(e[0]), k)); }
		v /= w; c = V.mul(c, 1 / w); m = V.norm(m);
		let g = [0, 0, 0], q = 0;
		for (const [i, , k] of l) { const d = V.sub(this.p(i), c); g = V.add(g, V.mul(d, k * (field[i] - v))); q += k * V.dot(d, d) * 0.5; }
		g = V.mul(g, 1 / Math.max(q, 1e-9)); g = V.sub(g, V.mul(m, V.dot(g, m)));
		return { v: v + V.dot(g, V.sub(p, c)), g, n: m, p: V.sub(p, V.mul(m, V.dot(V.sub(p, c), m))) };
	}

	sheet() {   // where every spot of the sheet is on him
		const { w, h } = this, own = this.own = new Int32Array(w * h).fill(-1), A = this.A = new Float32Array(w * h), B = this.B = new Float32Array(w * h);
		for (let t = 0; t < this.I.length; t += 3) {
			const [a, b, c] = [this.I[t], this.I[t + 1], this.I[t + 2]], u = [a, b, c].map(i => [this.U[i * 2] * w - 0.5, this.U[i * 2 + 1] * h - 0.5]);
			const D = (u[1][0] - u[0][0]) * (u[2][1] - u[0][1]) - (u[2][0] - u[0][0]) * (u[1][1] - u[0][1]); if (Math.abs(D) < 1e-9) continue;
			const x0 = Math.max(Math.floor(Math.min(u[0][0], u[1][0], u[2][0])) - 1, 0), x1 = Math.min(Math.ceil(Math.max(u[0][0], u[1][0], u[2][0])) + 1, w - 1), y0 = Math.max(Math.floor(Math.min(u[0][1], u[1][1], u[2][1])) - 1, 0), y1 = Math.min(Math.ceil(Math.max(u[0][1], u[1][1], u[2][1])) + 1, h - 1);
			for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
				const q = ((x - u[0][0]) * (u[2][1] - u[0][1]) - (u[2][0] - u[0][0]) * (y - u[0][1])) / D, r = ((u[1][0] - u[0][0]) * (y - u[0][1]) - (x - u[0][0]) * (u[1][1] - u[0][1])) / D, e = 1.2 / Math.sqrt(Math.abs(D) + 1);
				const in_ = q >= 0 && r >= 0 && q + r <= 1; if (!in_ && (own[y * w + x] >= 0 || q < -e || r < -e || q + r > 1 + e)) continue;
				own[y * w + x] = t; A[y * w + x] = q; B[y * w + x] = r;
			}
		}
		// the spots by where they are, to find those near a stroke
		const cell = this.cell = 0.012, keys = new Int32Array(w * h), M = 1 << 18, count = new Int32Array(M + 1);
		this.X = new Float32Array(w * h * 3);
		for (let i = 0; i < w * h; i++) { if (own[i] < 0) { keys[i] = -1; continue; } const p = this.lay(this.P, 3, i); this.X.set(p, i * 3); const k = keys[i] = this.key(Math.floor(p[0] / cell), Math.floor(p[1] / cell), Math.floor(p[2] / cell)); count[k + 1]++; }
		for (let i = 0; i < M; i++) count[i + 1] += count[i];
		this.from = count; const fill = count.slice(), list = this.list = new Int32Array(count[M]);
		for (let i = 0; i < w * h; i++) if (keys[i] >= 0) list[fill[keys[i]]++] = i;
		this.ink = new Float32Array(w * h).fill(-1);
		this.paint = new Float32Array(w * h).fill(0);   // (lighter or darker than its shape says)
	}
	key(x, y, z) { return ((x * 73856093 ^ y * 19349663 ^ z * 83492791) >>> 0) & 0x3ffff; }
	lay(a, c, i) { const t = this.own[i], q = this.A[i], r = this.B[i], s = 1 - q - r, o = []; for (let k = 0; k < c; k++) o.push(a[this.I[t] * c + k] * s + a[this.I[t + 1] * c + k] * q + a[this.I[t + 2] * c + k] * r); return o; }

	// One stroke of the brush along these points, this wide (half) at each.
	stroke(pts, wide, n, o = {}) {
		const cell = this.cell, to = o.to ?? this.ink;
		for (let s = 0; s + 1 < pts.length; s++) {
			const a = pts[s], b = pts[s + 1], d = V.sub(b, a), dd = V.dot(d, d) || 1e-12, wa = wide[s], wb = wide[s + 1], R = Math.max(wa, wb) + REACH, m = Array.isArray(n[0]) ? n[s] : n;
			const lo = [0, 1, 2].map(k => Math.floor((Math.min(a[k], b[k]) - R) / cell)), hi = [0, 1, 2].map(k => Math.floor((Math.max(a[k], b[k]) + R) / cell));
			const seen = new Set();
			for (let x = lo[0]; x <= hi[0]; x++) for (let y = lo[1]; y <= hi[1]; y++) for (let z = lo[2]; z <= hi[2]; z++) {
				const k = this.key(x, y, z); if (seen.has(k)) continue; seen.add(k);
				for (let l = this.from[k]; l < this.from[k + 1]; l++) {
					const i = this.list[l], px = this.X[i * 3] - a[0], py = this.X[i * 3 + 1] - a[1], pz = this.X[i * 3 + 2] - a[2];
					const t = clamp((px * d[0] + py * d[1] + pz * d[2]) / dd, 0, 1), dist = Math.hypot(px - d[0] * t, py - d[1] * t, pz - d[2] * t), v = wa + (wb - wa) * t - dist;
					if (v < -REACH || v <= to[i]) continue;
					const tr = this.own[i]; if (!this.hide[this.I[tr]] && !o.cords) continue;
					const c = this.I[tr] * 3; if (m && this.N[c] * m[0] + this.N[c + 1] * m[1] + this.N[c + 2] * m[2] < -0.05) continue;
					to[i] = v;
				}
			}
		}
	}
	// A stroke that finds its way over the hide: from p, going `way`, this long; it bends toward where the field grows if there is one.
	run(p, n, way, long, wide, o = {}) {
		const pts = [], w = [], ns = [], N = Math.max(Math.ceil(long / 0.004), 3); let d = V.norm(way), at = p, m = n;
		const bend = (rnd() - 0.5) * (o.bend ?? 0.5);
		for (let k = 0; k <= N; k++) {
			const f = this.feel(o.field ?? this.fold, at, m); if (!f) break;
			at = f.p; m = f.n; const t = k / N;
			pts.push(V.add(at, V.mul(m, 0.0004))); ns.push(m); w.push(wide * (o.shape ? o.shape(t) : Math.pow(1 - t, 0.8)));
			if (o.until !== undefined && f.v > o.until) { w[w.length - 1] = 0; break; }
			if (o.follow) { const g = V.norm(f.g); if (V.dot(g, d) > 0) d = V.norm(V.lerp(d, g, 0.35)); }
			d = V.sub(d, V.mul(m, V.dot(d, m))); const side = V.cross(m, d); d = V.norm(V.add(d, V.mul(side, bend / N)));
			at = V.add(at, V.mul(d, long / N));
		}
		if (pts.length > 1) this.stroke(pts, w, ns);
		return pts;
	}

	blacks(S, a, o = {}) {   // solid black where the field is under a, and the strokes that run out of it
		const { w, h } = this;
		const slope = new Float32Array(this.n); for (let i = 0; i < this.n; i++) if (this.hide[i]) { const f = this.feel(S, this.p(i), this.nor(i)); slope[i] = f ? V.len(f.g) : 1; } else slope[i] = 1;
		for (let i = 0; i < w * h; i++) {
			if (this.own[i] < 0 || !this.hide[this.I[this.own[i]]]) continue;
			const s = this.lay(S, 1, i)[0], g = Math.max(this.lay(slope, 1, i)[0], 1.5), x = this.X[i * 3], y = this.X[i * 3 + 1], z = this.X[i * 3 + 2];
			const v = (a - s + (noise(x * 90, y * 90, z * 90) - 0.5) * 0.05) / g;
			if (v > this.ink[i]) this.ink[i] = v;
		}
		// where the black ends, every few millimetres
		const apart = o.apart ?? 0.0075, taken = new Map(), K = p => p.map(x => Math.floor(x / apart)).join(); let made = 0;
		const order = Int32Array.from({ length: this.list.length }, (_, i) => this.list[i]); for (let i = order.length - 1; i > 0; i--) { const j = Math.floor(rnd() * (i + 1)); const t = order[i]; order[i] = order[j]; order[j] = t; }
		for (const i of order) {
			if (!this.hide[this.I[this.own[i]]]) continue;
			const s = this.lay(S, 1, i)[0]; if (Math.abs(s - a) > 0.02) continue;
			const p = [this.X[i * 3], this.X[i * 3 + 1], this.X[i * 3 + 2]], c = p.map(x => Math.floor(x / apart)); let free = true;
			for (let x = -1; x <= 1 && free; x++) for (let y = -1; y <= 1 && free; y++) for (let z = -1; z <= 1 && free; z++) for (const q of taken.get([c[0] + x, c[1] + y, c[2] + z].join()) ?? []) if (V.len(V.sub(p, q)) < apart) { free = false; break; }
			if (!free) continue;
			const k = K(p); if (!taken.has(k)) taken.set(k, []); taken.get(k).push(p);
			const n = V.norm(this.lay(this.N, 3, i)), f = this.feel(S, p, n); if (!f || V.len(f.g) < 0.6) continue;
			const g = V.norm(f.g), soft = clamp(6 / V.len(f.g), 0.35, 1.7), long = (o.long ?? 0.022) * soft * (0.45 + 1.1 * rnd() * rnd() + 0.35 * rnd());
			const back = V.sub(p, V.mul(g, 0.004));
			this.run(back, n, V.add(g, V.mul(V.cross(n, g), (rnd() - 0.5) * 0.25 + (o.slant ?? 0.18))), long + 0.004, apart * (0.30 + 0.16 * rnd()), { field: S, follow: true, until: o.until ?? 1.1, bend: 0.35, shape: t => Math.pow(1 - t, 0.75) });
			made++;
		}
		return made;
	}
	rings(at, how, long, axis = 1) {   // creases across a limb, by its joints
		for (let k = 0; k < how; k++) {
			const y = at + (k - how / 2) * 0.017 + (rnd() - 0.5) * 0.008, turn = rnd() * 6.28, p = axis === 1 ? [Math.sin(turn) * 0.2, y, Math.cos(turn) * 0.2] : [Math.sin(turn) * 0.2, Math.cos(turn) * 0.2, y];
			let best = null, bd = 1; for (let i = 0; i < this.n; i++) if (this.hide[i]) { const d = V.len(V.sub(this.p(i), p)); if (d < bd) { bd = d; best = i; } }
			if (best === null) continue;
			const n = this.nor(best), up = axis === 1 ? [0, 1, 0] : [0, 0, 1], way = V.cross(n, up);
			this.run(this.p(best), n, V.add(way, V.mul(up, (rnd() - 0.5) * 0.35)), long * (0.6 + rnd() * 0.7), 0.0021, { bend: 0.5, shape: t => Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7) });
		}
	}
	on(x, y, front = true) {   // the spot on the hide you see there, from the front or the back
		let z = 0, w = 0, n = [0, 0, 0];
		for (let i = 0; i < this.n; i++) { if (!this.hide[i] || (front ? this.N[i * 3 + 2] > -0.12 : this.N[i * 3 + 2] < 0.12)) continue; const d = Math.hypot(this.P[i * 3] - x, this.P[i * 3 + 1] - y); if (d > 0.03) continue; const k = Math.exp(-d * d / 0.00018); z += this.P[i * 3 + 2] * k; n = V.add(n, V.mul(this.nor(i), k)); w += k; }
		return w > 0.05 ? this.feel(this.fold, [x, y, z / w], V.norm(n)) : null;
	}
	// A line drawn by hand: through these places (seen from the front or the back), thickest in its middle, or where `shape` says.
	line(pts, wide, o = {}) {
		const fine = []; for (let i = 0; i + 1 < pts.length; i++) for (let k = 0; k < 8; k++) { const t = k / 8, a = pts[Math.max(i - 1, 0)], b = pts[i], c = pts[i + 1], d = pts[Math.min(i + 2, pts.length - 1)]; fine.push([0, 1].map(j => 0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t * t * t))); }
		fine.push(pts[pts.length - 1]);
		const P = [], W = [], N = [], shape = o.shape ?? (t => Math.pow(Math.sin(Math.PI * clamp(t, 0.01, 0.99)), 0.8));
		fine.forEach((p, i) => { const f = this.on(p[0] + (noise(p[1] * 22, 1, 5) - 0.5) * 0.004, p[1] + (noise(p[0] * 22, 9, 2) - 0.5) * 0.004, !o.back); if (f) { P.push(V.add(f.p, V.mul(f.n, 0.0004))); N.push(f.n); W.push(wide * shape(i / (fine.length - 1))); } });
		if (P.length > 1) this.stroke(P, W, N);
	}
	nicks(how, S, over) {   // small groups of short lines on what's flat: worn hide
		const ok = []; for (let i = 0; i < this.n; i++) if (this.hide[i] && S[i] > over && Math.abs(this.fold[i]) < 0.10) ok.push(i);
		for (let k = 0; k < how && ok.length; k++) {
			const i = ok[Math.floor(rnd() * ok.length)], n = this.nor(i), a = V.norm(V.cross(n, [0.3, 1, 0.2])), t = rnd() * 0.8 - 0.4, d = V.norm(V.add(V.mul(a, Math.cos(t)), V.mul(V.cross(n, a), Math.sin(t)))), s = V.cross(n, d), c = 2 + Math.floor(rnd() * 3);
			for (let j = 0; j < c; j++) this.run(V.add(this.p(i), V.add(V.mul(s, j * 0.0065), V.mul(d, rnd() * 0.006))), n, d, 0.008 + rnd() * 0.02, 0.0013, { bend: 0.3, shape: q => Math.pow(Math.sin(Math.PI * clamp(q, 0.03, 0.97)), 0.6) });
		}
	}
}

module.exports = { Piece, V, clamp, mix, step, noise, h3, rnd, start: text => { seed = [...text].reduce((s, c) => s * 31 + c.charCodeAt(0), 7) >>> 0; } };
