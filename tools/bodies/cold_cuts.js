// Cold Cuts: something from a place with more directions than ours. What of it is in our world right now are slices: slabs of meat and bone. Each slice is flat, lies in the plane of
// x and y, its middle at 0, its two faces along -Z and +Z. A face is drawn here by hand, as flat shapes laid on each other; both faces show the same cut. Metres.
//   bash tools/comic/make.sh cold_cuts
const { V, join, clamp, mix } = require('../comic/kit.js');
const { noise } = require('../comic/brush.js');
const MEAT = 0, FAT = 1, BONE = 2, GUT = 3, SKIN = 4, WHITE = 5, ICE = 6, HOLE = 7;
const T = 0.058;                 // half as thick as a slice
const SUN = [-0.55, 0.835];      // where the light comes from on every face
const FAR = 0.07, STEP = 0.005;  // how far round a shape its distances are known, and how finely
let seed = 7; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };

// ---------------------------------------------------------------- flat shapes
const spline = (a, b, c, d, t) => [0, 1].map(k => 0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t * t * t));
// a closed line, rounded, through these points
const round = (p, n = 4) => p.flatMap((_, i) => Array.from({ length: n }, (_, k) => spline(p[(i + p.length - 1) % p.length], p[i], p[(i + 1) % p.length], p[(i + 2) % p.length], k / n)));
// an open one
const curve = (p, n = 6) => { const at = i => p[clamp(i, 0, p.length - 1)], o = []; for (let i = 0; i + 1 < p.length; i++) for (let k = 0; k < n; k++) o.push(spline(at(i - 1), p[i], p[i + 1], at(i + 2), k / n)); o.push(p[p.length - 1]); return o; };
const oval = (x, y, rx, ry = rx, turn = 0, n = 22, lumps = 0) => Array.from({ length: n }, (_, i) => { const a = i / n * Math.PI * 2, k = 1 + lumps * (Math.sin(a * 3 + x * 9) * 0.6 + Math.sin(a * 5 + y * 7) * 0.4), u = Math.cos(a) * rx * k, v = Math.sin(a) * ry * k; return [x + u * Math.cos(turn) - v * Math.sin(turn), y + u * Math.sin(turn) + v * Math.cos(turn)]; });
const area = p => p.reduce((s, a, i) => { const b = p[(i + 1) % p.length]; return s + a[0] * b[1] - b[0] * a[1]; }, 0) / 2;
const turned = p => area(p) < 0 ? p.slice().reverse() : p;
const out = p => p.map((_, i) => { const a = p[(i + p.length - 1) % p.length], b = p[(i + 1) % p.length], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1; return [(b[1] - a[1]) / l, -(b[0] - a[0]) / l]; });   // (each point's way outward)
const grown = (p, d) => { p = turned(p); const n = out(p); return p.map((q, i) => [q[0] + n[i][0] * d, q[1] + n[i][1] * d]); };
// a band along an open line, w half wide (a number, or t => number)
const ribbon = (pts, w, n = 6) => { const c = curve(pts, n), r = t => typeof w === 'function' ? w(t) : w, L = [], R = []; c.forEach((p, i) => { const a = c[Math.max(i - 1, 0)], b = c[Math.min(i + 1, c.length - 1)], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, k = r(i / (c.length - 1)), m = [-(b[1] - a[1]) / l * k, (b[0] - a[0]) / l * k]; L.push([p[0] + m[0], p[1] + m[1]]); R.push([p[0] - m[0], p[1] - m[1]]); }); return L.concat(R.reverse()); };
const leaf = (pts, w) => ribbon(pts, t => w * Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7) + 0.0015, 5);
const near = (p, x, y) => { let best = 1e9, inside = false; for (let i = 0, j = p.length - 1; i < p.length; j = i++) { const a = p[j], b = p[i], dx = b[0] - a[0], dy = b[1] - a[1], t = clamp(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy || 1e-12), 0, 1), d = (x - a[0] - dx * t) ** 2 + (y - a[1] - dy * t) ** 2; if (d < best) best = d; if ((a[1] > y) !== (b[1] > y) && x < (b[0] - a[0]) * (y - a[1]) / (b[1] - a[1]) + a[0]) inside = !inside; } return Math.sqrt(best) * (inside ? 1 : -1); };

// One flat shape lying on a face. m: what it's made of, up: how far it stands out, hole: a shape that isn't there, line: how thick its outline is (times), shade: how wide the shadow in it is,
// edge: it slopes down at its rim, tooth: it goes all the way through the slab and sticks out of it.
class Shape {
	constructor(p, m, o = {}) {
		Object.assign(this, { up: 0.012, line: 1, shade: 0.045, shine: 0.030, cast: 0.022, edge: true }, o); this.p = turned(p); this.m = m; this.seed = rnd() * 50;
		const xs = this.p.map(q => q[0]), ys = this.p.map(q => q[1]); this.x = Math.min(...xs) - FAR; this.y = Math.min(...ys) - FAR; this.w = Math.ceil((Math.max(...xs) + FAR - this.x) / STEP) + 1; this.h = Math.ceil((Math.max(...ys) + FAR - this.y) / STEP) + 1;
	}
	d(x, y) {   // how far inside it (metres; below 0: outside)
		if (!this.D) { this.D = new Float32Array(this.w * this.h); for (let j = 0; j < this.h; j++) for (let i = 0; i < this.w; i++) { const a = this.x + i * STEP, b = this.y + j * STEP; let v = near(this.p, a, b); if (this.hole) v = Math.min(v, -near(this.hole, a, b)); this.D[j * this.w + i] = v; } }
		const u = (x - this.x) / STEP, v = (y - this.y) / STEP, i = Math.floor(u), j = Math.floor(v); if (i < 0 || j < 0 || i >= this.w - 1 || j >= this.h - 1) return -FAR;
		const a = u - i, b = v - j, k = j * this.w + i, D = this.D; return (D[k] * (1 - a) + D[k + 1] * a) * (1 - b) + (D[k + this.w] * (1 - a) + D[k + this.w + 1] * a) * b;
	}
	dark(x, y) { const e = 0.006, gx = this.d(x + e, y) - this.d(x - e, y), gy = this.d(x, y + e) - this.d(x, y - e), l = Math.hypot(gx, gy) || 1; return Math.max((gx * SUN[0] + gy * SUN[1]) / l, 0); }   // (how much its rim here looks away from the light)
}
// ---------------------------------------------------------------- strokes
const taper = (pts, w, o = {}) => { const c = curve(pts, o.n ?? 6); return { of: o.of, pts: c, w: c.map((_, i) => { const t = i / (c.length - 1); return w * (o.both ? Math.pow(Math.sin(Math.PI * clamp(t, 0, 1)), 0.8) : Math.pow(1 - t, 0.8)); }) }; };
// strokes that run from its dark rim into it
function feather(f, o = {}) {
	const p = f.p, n = out(p), s = []; let run = 0, next = 0;
	for (let i = 0; i < p.length; i++) {
		const b = p[(i + 1) % p.length], l = Math.hypot(b[0] - p[i][0], b[1] - p[i][1]);
		for (; next < run + l; next += (o.gap ?? 0.026) * (0.7 + 0.6 * rnd())) {
			const t = (next - run) / l, q = [mix(p[i][0], b[0], t), mix(p[i][1], b[1], t)], k = -(n[i][0] * SUN[0] + n[i][1] * SUN[1]); if (k < (o.from ?? 0.05)) continue;
			const a = Math.atan2(-n[i][1], -n[i][0]) + (o.slant ?? 0.5) + (rnd() - 0.5) * 0.3, L = (o.long ?? 0.075) * (0.35 + 0.65 * k) * (0.45 + 0.8 * rnd());
			s.push(taper([[q[0], q[1]], [q[0] + Math.cos(a) * L * 0.5, q[1] + Math.sin(a) * L * 0.5], [q[0] + Math.cos(a + 0.35) * L, q[1] + Math.sin(a + 0.35) * L]], (o.w ?? 0.0085) * (0.7 + 0.5 * rnd()), { n: 3, of: f }));
		}
		run += l;
	}
	return s;
}
// lines that go round in it, `deep` in from its rim, broken
function rings(f, deep, o = {}) {
	const p = grown(f.p, -deep), s = []; let i = Math.floor(rnd() * 5);
	while (i < p.length) { const long = Math.floor((o.min ?? 3) + rnd() * (o.more ?? 6)); const c = []; for (let k = 0; k <= long; k++) c.push(p[(i + k) % p.length]); if (c.every(q => f.d(q[0], q[1]) > deep * 0.7)) s.push(taper(c, o.w ?? 0.005, { both: true, n: 2, of: f.free ? undefined : f })); i += long + 1 + Math.floor(rnd() * (o.gap ?? 4)); }
	return s;
}
const lay = (list, x, y, top) => { let best = -1; for (const s of list) { if (s.of ? s.of !== top : top.tooth) continue; if (!s.box) { const m = Math.max(...s.w) + 0.012, xs = s.pts.map(p => p[0]), ys = s.pts.map(p => p[1]); s.box = [Math.min(...xs) - m, Math.min(...ys) - m, Math.max(...xs) + m, Math.max(...ys) + m]; } const b = s.box; if (x < b[0] || y < b[1] || x > b[2] || y > b[3]) continue; for (let i = 0; i + 1 < s.pts.length; i++) { const a = s.pts[i], c = s.pts[i + 1], dx = c[0] - a[0], dy = c[1] - a[1], t = clamp(((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy || 1e-12), 0, 1), v = mix(s.w[i], s.w[i + 1], t) - Math.hypot(x - a[0] - dx * t, y - a[1] - dy * t); if (v > best) best = v; } } return best; };

// ---------------------------------------------------------------- a slice: its outline, what lies on it, and strokes (ink, light, dark)
class Slice {
	constructor(outline, o = {}) { this.base = new Shape(outline, o.m ?? FAT, { up: 0, line: 0, shade: 0.05, shine: 0.028 }); this.on = []; this.ink = []; this.light = []; this.dark = []; }
	add(p, m, o) { const f = new Shape(p, m, o); this.on.push(f); return f; }
	meat(p, o = {}) { const f = this.add(p, o.m ?? MEAT, { up: 0.014, ...o }); this.ink.push(...feather(f, o)); if (o.grain !== 0) { this.dark.push(...rings(f, 0.055, { w: 0.0055 })); this.dark.push(...rings(f, 0.095, { w: 0.0045 })); } return f; }
	hollow(p, o = {}) { return this.add(p, HOLE, { up: 0.003, line: 1.2, shade: 0, shine: 0, edge: false, cast: 0, black: true, ...o }); }   // (a hole in it: black)
	blood(p, o = {}) { return this.add(p, HOLE, { up: 0.004, line: 0.7, shade: 0.012, shine: 0.012, edge: false, cast: 0, ...o }); }
	vein(pts, w = 0.010) { return this.add(leaf(pts, w), FAT, { up: 0.004, line: 0.45, shade: 0.004, shine: 0, cast: 0.0, edge: false, thin: true }); }
	bone(p, hole, o = {}) { const f = this.add(p, BONE, { up: 0.024, hole, shade: 0.022, shine: 0.014, line: 1.15, ...o }); return f; }
	// what is seen at x, y: [what it's made of, how far inside a line of ink (metres), how light it is painted 0..1]
	at(x, y) {
		let top = this.base, k = -1, ink = -1; const v = this.on.map(f => f.d(x, y)); v.forEach((d, i) => { if (d > 0) { top = this.on[i]; k = i; } });
		this.on.forEach((f, i) => { if (Math.abs(v[i]) > 0.03 || k > i) return; ink = Math.max(ink, f.line * (0.0048 + 0.0112 * Math.pow(f.dark(x, y), 1.2)) * (0.75 + 0.5 * noise(x * 13, y * 13, f.seed)) - Math.abs(v[i])); });
		const e = this.base.d(x, y); if (e < 0.03 && !top.tooth && !top.in) ink = Math.max(ink, 0.012 * (0.8 + 0.5 * noise(x * 9, y * 9, 3)) - e);
		if (!top.thin) ink = Math.max(ink, lay(this.ink, x, y, top));
				let dark = -(top.shade > 0 ? top.d(x - SUN[0] * top.shade, y - SUN[1] * top.shade) : 1) + (noise(x * 16, y * 16, top.seed) - 0.5) * 0.016;
		this.on.forEach((f, i) => { if (i > k && f.cast > 0) dark = Math.max(dark, f.d(x + SUN[0] * f.cast, y + SUN[1] * f.cast)); });
		dark = Math.max(dark, lay(this.dark, x, y, top)); const d = top.d(x, y), g = 0.020;
		let light = top.shine > 0 ? Math.min(d - g, g - top.d(x + SUN[0] * top.shine, y + SUN[1] * top.shine), (noise(x * 7, y * 7, top.seed + 9) - 0.36) * 0.07) : -1; light = Math.max(light, lay(this.light, x, y, top));
		if (top.black) return [top.m, ink, 0.2];
		let tone = Math.max(0.51, Math.min(0.66 + light * 14, 0.9)); if (dark > -0.011) tone = Math.min(tone, Math.max(0.36 - dark * 14, 0.1));
		return [top.m, ink, tone];
	}
	mesh() {
		const m = { P: [], N: [], UV: [], C: [], idx: [] }, put = (p, n, id) => { m.P.push(p); m.N.push(n); m.UV.push([0, 0]); m.C.push([0, 1, 0, id / 10]); return m.P.length - 1; };
		const tri = (a, b, c) => m.idx.push(a, b, c);
		const plate = (p, hole, z, id) => { const [pts, t] = ears(p, hole); for (const s of [1, -1]) { const at = pts.map(q => put([q[0], q[1], s * z], [0, 0, s], id)); for (const [a, b, c] of t) s > 0 ? tri(at[a], at[c], at[b]) : tri(at[a], at[b], at[c]); } };
		const wall = (p, prof, id) => { const n = out(p), N = p.length; prof.forEach(([d0, z0], k) => { if (!k) return; const [d1, z1] = prof[k - 1], nz = -(d0 - d1), nd = z0 - z1, l = Math.hypot(nz, nd) || 1; const row = (d, z) => p.map((q, i) => put([q[0] + n[i][0] * d, q[1] + n[i][1] * d, z], [n[i][0] * nd / l, n[i][1] * nd / l, nz / l], id)), a = row(d1, z1), b = row(d0, z0); for (let i = 0; i < N; i++) { const j = (i + 1) % N; tri(a[i], b[j], a[j]); tri(a[i], b[i], b[j]); } }); };
		plate(this.base.p, null, T, FAT); wall(this.base.p, [[0, -T], [0.024, -T * 0.40]], FAT); wall(this.base.p, [[0.024, -T * 0.40], [0.034, 0], [0.024, T * 0.40]], SKIN); wall(this.base.p, [[0.024, T * 0.40], [0, T]], FAT);   // (its edge: rind, and the line where it goes through our world)
		for (const f of this.on) {
			if (f.tooth) { const z = T + f.up; plate(f.p, null, z, f.m); wall(f.p, [[0, -z], [0, z]], f.m); continue; }
			const under = this.on.slice(0, this.on.indexOf(f)).filter(g => !g.tooth && g.d(...middle(f.p)) > 0 && f.p.every(q => g.d(q[0], q[1]) > -0.004)).pop(), z = T + f.up + (under ? under.z - T : 0); f.z = z;
			plate(f.p, f.hole, z, f.m); if (f.edge) { const low = under ? under.z : T; for (const s of [1, -1]) { wall(f.p, s > 0 ? [[0.007, low], [0, z]] : [[0, -z], [0.007, -low]], f.m); if (f.hole) wall(turned(f.hole).slice().reverse(), s > 0 ? [[0, z - 0.012], [0, z]] : [[0, -z], [0, -z + 0.012]], f.m); } }
		}
		return m;
	}
}
const middle = p => { const s = p.reduce((a, q) => [a[0] + q[0], a[1] + q[1]], [0, 0]); return [s[0] / p.length, s[1] / p.length]; };
// A flat shape in triangles (with a hole: a cut joins it to the outside).
function ears(p, hole) {
	p = turned(p); if (hole) { const h = turned(hole).slice().reverse(); let best = 1e9, a = 0, b = 0; p.forEach((q, i) => h.forEach((r, j) => { const d = Math.hypot(q[0] - r[0], q[1] - r[1]); if (d < best) { best = d; a = i; b = j; } })); p = [...p.slice(0, a + 1), ...h.slice(b), ...h.slice(0, b + 1), ...p.slice(a)]; }
	const I = p.map((_, i) => i), t = [], cr = (a, b, c) => (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]);
	while (I.length > 3) { let cut = -1, most = -1; for (let i = 0; i < I.length; i++) { const a = p[I[(i + I.length - 1) % I.length]], b = p[I[i]], c = p[I[(i + 1) % I.length]], k = cr(a, b, c); if (k <= 1e-9) continue; if (I.some(j => { const q = p[j]; return q !== a && q !== b && q !== c && cr(a, b, q) > 1e-9 && cr(b, c, q) > 1e-9 && cr(c, a, q) > 1e-9; })) continue; const s = k / (Math.hypot(c[0] - a[0], c[1] - a[1]) ** 2 + (Math.hypot(b[0] - a[0], b[1] - a[1]) ** 2) + 1e-9); if (s > most) { most = s; cut = i; } } if (cut < 0) cut = 0; t.push([I[(cut + I.length - 1) % I.length], I[cut], I[(cut + 1) % I.length]]); I.splice(cut, 1); }
	t.push(I); return [p, t];
}

// ---------------------------------------------------------------- the slices
const CUTS = {
	ham() {   // a thigh: muscles round one bone, a thick coat of fat on one side
		const s = new Slice(round([[-0.66, 0.08], [-0.60, 0.30], [-0.46, 0.53], [-0.16, 0.66], [0.10, 0.65], [0.36, 0.60], [0.63, 0.31], [0.69, 0.02], [0.64, -0.26], [0.45, -0.54], [0.18, -0.63], [-0.06, -0.69], [-0.40, -0.56], [-0.56, -0.36], [-0.67, -0.16]]));
		s.meat(round([[-0.50, 0.12], [-0.46, 0.28], [-0.30, 0.45], [-0.08, 0.52], [0.05, 0.50], [0.06, 0.34], [-0.04, 0.18], [-0.12, 0.08], [-0.34, 0.03]]));
		s.meat(round([[0.12, 0.54], [0.36, 0.51], [0.55, 0.28], [0.60, 0.06], [0.46, 0.03], [0.30, 0.09], [0.20, 0.22], [0.12, 0.34]]));
		s.meat(round([[0.28, -0.02], [0.46, -0.04], [0.60, -0.05], [0.56, -0.26], [0.40, -0.47], [0.18, -0.56], [0.09, -0.40], [0.11, -0.18]]));
		s.meat(round([[-0.09, -0.05], [0.02, -0.20], [0.03, -0.40], [0.10, -0.57], [-0.08, -0.62], [-0.35, -0.50], [-0.50, -0.32], [-0.58, -0.10], [-0.46, -0.03], [-0.26, -0.05]]));
		s.meat(round([[-0.02, 0.23], [0.05, 0.30], [0.10, 0.28], [0.15, 0.20], [0.08, 0.17]], 4), { grain: 0, long: 0.02 });
		s.vein([[-0.42, 0.18], [-0.27, 0.22], [-0.12, 0.38]]); s.vein([[-0.24, 0.10], [-0.14, 0.18], [-0.05, 0.30]], 0.008); s.vein([[0.51, 0.12], [0.40, 0.24], [0.24, 0.42]], 0.011); s.vein([[0.46, -0.16], [0.33, -0.24], [0.21, -0.44]], 0.012); s.vein([[-0.48, -0.10], [-0.30, -0.20], [-0.10, -0.50]], 0.014); s.vein([[-0.24, -0.09], [-0.14, -0.17], [-0.05, -0.36]], 0.008); s.vein([[-0.40, -0.30], [-0.31, -0.33], [-0.24, -0.43]], 0.007);
		ring(s, 0.10, 0.06, 0.150, 0.088);
		s.ink.push(...skinfolds(s, 0.055)); return s;
	},
	chop() {   // a loin chop: the round eye of meat, the bone bent under it, a tail
		const s = new Slice(round([[-0.74, 0.10], [-0.66, 0.36], [-0.50, 0.54], [-0.22, 0.63], [0.02, 0.60], [0.26, 0.56], [0.52, 0.32], [0.68, 0.0], [0.82, -0.40], [0.79, -0.66], [0.66, -0.76], [0.50, -0.68], [0.42, -0.44], [0.24, -0.34], [-0.10, -0.38], [-0.46, -0.41], [-0.68, -0.22]]));
		s.meat(round([[-0.65, 0.10], [-0.57, 0.32], [-0.40, 0.48], [-0.16, 0.55], [0.04, 0.48], [0.11, 0.30], [0.09, 0.12], [-0.02, 0.03], [-0.30, 0.0], [-0.56, 0.0]]), { long: 0.11 });
		s.meat(round([[0.29, 0.46], [0.46, 0.29], [0.60, 0.02], [0.63, -0.16], [0.50, -0.20], [0.36, -0.14], [0.31, 0.10]]));
		s.meat(round([[0.50, -0.27], [0.66, -0.22], [0.74, -0.42], [0.73, -0.62], [0.65, -0.69], [0.56, -0.62], [0.49, -0.42]]), { long: 0.05 });
		s.meat(round([[-0.56, -0.28], [-0.36, -0.25], [-0.10, -0.24], [0.18, -0.22], [0.24, -0.27], [-0.10, -0.33], [-0.44, -0.35]]), { grain: 0, long: 0.03, shade: 0.02 });
		const b = round([[-0.67, -0.13], [-0.60, -0.20], [-0.40, -0.21], [0.0, -0.19], [0.20, -0.17], [0.29, -0.02], [0.27, 0.26], [0.25, 0.46], [0.19, 0.51], [0.14, 0.44], [0.155, 0.22], [0.12, 0.06], [0.0, -0.04], [-0.30, -0.055], [-0.60, -0.04]]);
		const f = s.bone(b, null, { shade: 0.034, line: 1.4 }); sponge(s, f, 40); s.blood(leaf([[-0.46, -0.13], [-0.10, -0.12], [0.13, -0.09], [0.21, 0.06], [0.205, 0.30]], 0.020), { up: 0.003, line: 0.8 });
		s.vein([[-0.55, 0.20], [-0.36, 0.23], [-0.20, 0.43]], 0.013); s.vein([[-0.34, 0.06], [-0.16, 0.15], [0.02, 0.38]], 0.011); s.vein([[-0.12, 0.05], [-0.02, 0.11], [0.05, 0.20]], 0.007); s.vein([[0.54, -0.08], [0.45, 0.10], [0.36, 0.32]], 0.010); s.vein([[0.60, -0.32], [0.64, -0.46], [0.65, -0.60]], 0.008);
		s.ink.push(...skinfolds(s, 0.05)); return s;
	},
	chest() {   // a chest: ribs all round, two lungs, the heart, the spine below
		const s = new Slice(round([[-0.82, 0.02], [-0.70, 0.36], [-0.36, 0.55], [0.0, 0.50], [0.36, 0.55], [0.70, 0.36], [0.82, 0.02], [0.70, -0.34], [0.36, -0.54], [0.0, -0.60], [-0.36, -0.54], [-0.70, -0.34]]));
		const wall = round([[-0.74, 0.02], [-0.63, 0.31], [-0.34, 0.47], [0.0, 0.42], [0.34, 0.47], [0.63, 0.31], [0.74, 0.02], [0.63, -0.30], [0.34, -0.46], [0.0, -0.52], [-0.34, -0.46], [-0.63, -0.30]]);
		s.meat(wall, { hole: grown(wall, -0.115), grain: 0, long: 0.05, shade: 0.03 });
		for (const k of [-1, 1]) {
			const l = s.meat(round([[0.12 * k, 0.24], [0.26 * k, 0.32], [0.48 * k, 0.22], [0.58 * k, 0.0], [0.50 * k, -0.22], [0.30 * k, -0.34], [0.15 * k, -0.26], [0.22 * k, -0.04]]), { m: GUT, grain: 0, up: 0.006 });
			for (const [x, y, r] of [[0.40, 0.08, 0.034], [0.34, -0.16, 0.028], [0.46, -0.08, 0.022], [0.30, 0.20, 0.022]]) { s.add(oval(x * k, y, r), FAT, { up: 0.006, line: 0.7, shade: 0.01, shine: 0, edge: false }); s.hollow(oval(x * k, y, r * 0.55), { line: 0 }); }
			s.light.push(taper([[0.52 * k, 0.04], [0.48 * k, 0.12], [0.40 * k, 0.17]], 0.007, { both: true }), taper([[0.42 * k, -0.24], [0.34 * k, -0.27], [0.27 * k, -0.24]], 0.006, { both: true }));
		}
		s.meat(round([[-0.20, 0.22], [-0.05, 0.31], [0.12, 0.26], [0.20, 0.10], [0.14, -0.06], [0.0, -0.14], [-0.16, -0.06], [-0.23, 0.08]]), { up: 0.022, long: 0.05, line: 1.3 });
		s.hollow(round([[-0.14, 0.12], [-0.06, 0.20], [0.0, 0.14], [-0.02, 0.0], [-0.09, -0.02], [-0.15, 0.04]]), { line: 1.2 }); s.hollow(round([[0.05, 0.16], [0.12, 0.13], [0.13, 0.03], [0.07, -0.02], [0.04, 0.06]]), { line: 1.2 });
		for (const a of [18, 48, 76, 104, 132, 162, 200, 228, 312, 340]) { const r = a * Math.PI / 180, x = Math.cos(r) * 0.675, y = Math.sin(r) * 0.415 - 0.02 * Math.cos(2 * r), t = Math.atan2(Math.cos(r) * 0.415, -Math.sin(r) * 0.675); const p = oval(x, y, 0.078, 0.036, t, 12); s.bone(p, null, { shade: 0.014 }); s.add(grown(p, -0.014), GUT, { up: -0.004, line: 0.4, shade: 0.012, shine: 0, cast: 0, edge: false }); }
		const v = round([[0.0, -0.20], [0.12, -0.24], [0.13, -0.34], [0.25, -0.38], [0.24, -0.43], [0.09, -0.43], [0.035, -0.54], [-0.035, -0.54], [-0.09, -0.43], [-0.24, -0.43], [-0.25, -0.38], [-0.13, -0.34], [-0.12, -0.24]], 4);
		s.bone(v, null, { up: 0.030, shade: 0.03, line: 1.3 }); s.hollow(oval(0, -0.385, 0.045, 0.036), { line: 1.1 }); s.add(oval(0, -0.385, 0.022, 0.018), WHITE, { up: 0.002, line: 0.5, shade: 0, shine: 0, edge: false });
		s.dark.push(...rings({ p: oval(0, -0.275, 0.085, 0.06), d: () => 1, free: true }, 0.0, { w: 0.004 })); s.ink.push(...skinfolds(s, 0.035)); return s;
	},
	gut() {   // a belly: whole loops of gut bulging out of it, and some cut through
		const s = new Slice(round([[-0.62, 0.14], [-0.56, 0.36], [-0.40, 0.55], [-0.14, 0.61], [0.10, 0.65], [0.34, 0.58], [0.58, 0.38], [0.69, 0.06], [0.64, -0.22], [0.52, -0.42], [0.22, -0.60], [-0.02, -0.62], [-0.28, -0.60], [-0.54, -0.42], [-0.67, -0.12]]));
		s.meat(grown(s.base.p, -0.055), { grain: 0, long: 0.05, up: 0.010 }); s.blood(grown(s.base.p, -0.105), { up: 0.002, line: 1.4, shade: 0.06, shine: 0 });
		const loop = (pts, r, up) => { const p = ribbon(pts, t => r * Math.sqrt(Math.max(1 - Math.pow(Math.abs(t * 2 - 1), 9), 0.05)) * (1 + 0.09 * Math.sin(t * pts.length * 5.5)), 6), f = s.meat(p, { grain: 0, long: r * 0.55, gap: 0.040, w: 0.009, shade: r * 0.62, shine: r * 0.42, up, line: 1.35, cast: 0.035 }); s.ink.push(...folds(pts, r * 0.96).map(k => ({ ...k, of: f }))); return f; };
		const hoop = (x, y, r, up = 0.034) => { s.meat(oval(x, y, r, r * 0.92, 0.4, 22, 0.05), { grain: 0, long: 0.03, gap: 0.034, shade: 0.026, up, line: 1.4, cast: 0.03 }); s.hollow(star(x, y, r * 0.62, r * 0.34, 7), { line: 0.9 }); s.dark.push(...rings({ p: oval(x, y, r * 0.78), d: () => 1, free: true }, 0.0, { w: 0.005, min: 2, more: 3 })); };
		loop([[-0.42, -0.30], [-0.45, -0.08], [-0.40, 0.16], [-0.22, 0.24], [-0.10, 0.10], [-0.16, -0.08]], 0.092, 0.022);
		loop([[-0.34, 0.40], [-0.10, 0.45], [0.12, 0.42], [0.20, 0.26], [0.10, 0.12]], 0.094, 0.026);
		loop([[0.32, 0.42], [0.48, 0.26], [0.54, 0.04], [0.42, -0.10], [0.24, -0.02]], 0.090, 0.022);
		loop([[-0.30, -0.44], [-0.08, -0.38], [0.02, -0.22], [0.16, -0.20], [0.28, -0.30]], 0.094, 0.028);
		hoop(-0.22, -0.18, 0.108); hoop(0.30, 0.16, 0.098); hoop(0.08, -0.44, 0.100); hoop(0.40, -0.30, 0.108); hoop(-0.03, -0.03, 0.092);
		s.ink.push(...skinfolds(s, 0.03)); return s;
	},
	head() {   // a head cut lengthwise, its mouth wide open, looking along -X
		const s = new Slice(round([[0.10, 0.70], [-0.22, 0.63], [-0.42, 0.45], [-0.47, 0.27], [-0.46, 0.17], [-0.60, 0.02], [-0.61, -0.05], [-0.52, -0.09], [-0.56, -0.15], [-0.50, -0.20], [-0.30, -0.17], [-0.13, -0.19], [-0.05, -0.29], [-0.12, -0.38], [-0.30, -0.42], [-0.45, -0.49], [-0.54, -0.48], [-0.56, -0.56], [-0.51, -0.70], [-0.36, -0.77], [-0.14, -0.68], [-0.06, -0.74], [-0.04, -0.88], [0.40, -0.88], [0.40, -0.58], [0.47, -0.32], [0.58, -0.06], [0.62, 0.24], [0.46, 0.55]], 4));
		const cap = round([[0.10, 0.63], [-0.19, 0.56], [-0.36, 0.40], [-0.405, 0.26], [-0.33, 0.13], [-0.15, 0.09], [0.02, 0.0], [0.17, -0.10], [0.36, -0.17], [0.50, -0.05], [0.55, 0.23], [0.41, 0.49]], 5);
		const inside = grown(cap, -0.052); s.bone(cap, inside, { shade: 0.024 });
		const brain = s.meat(grown(cap, -0.060), { grain: 0, long: 0.05, up: 0.012 });
		for (const w of [[[-0.30, 0.20], [-0.26, 0.25], [-0.29, 0.31]], [[0.40, 0.36], [0.42, 0.43], [0.36, 0.47]], [[0.02, 0.60], [0.04, 0.53], [0.10, 0.50]], [[-0.28, 0.32], [-0.20, 0.40], [-0.14, 0.33], [-0.06, 0.42], [-0.02, 0.50]], [[-0.24, 0.22], [-0.14, 0.24], [-0.08, 0.31], [0.02, 0.28], [0.06, 0.37], [0.14, 0.40], [0.12, 0.50]], [[-0.10, 0.15], [0.0, 0.18], [0.08, 0.26], [0.18, 0.24], [0.22, 0.33], [0.32, 0.34], [0.30, 0.44]], [[0.05, 0.08], [0.16, 0.14], [0.28, 0.16], [0.30, 0.25], [0.42, 0.27]], [[0.34, 0.12], [0.42, 0.17], [0.47, 0.13]], [[0.22, 0.52], [0.21, 0.44], [0.26, 0.40]]]) s.ink.push(taper(w, 0.0125, { both: true, of: brain }));
		s.meat(round([[0.22, 0.02], [0.32, -0.08], [0.43, -0.06], [0.47, 0.03], [0.40, 0.09], [0.28, 0.08]]), { m: GUT, grain: 0, long: 0.03, up: 0.006 }); for (const y of [0.05, 0.01, -0.03]) s.light.push(taper([[0.27, y + 0.01], [0.35, y - 0.012], [0.43, y + 0.01]], 0.005, { both: true, n: 3 }));
		// its spine, and the cord that comes down out of the brain
		s.add(ribbon([[0.14, 0.04], [0.20, -0.12], [0.23, -0.40], [0.22, -0.84]], 0.030, 6), WHITE, { up: 0.012, line: 1.0, shade: 0.016, shine: 0 });
		for (let i = 0; i < 4; i++) { const y = -0.25 - i * 0.155; const p = round([[0.02, y + 0.05], [0.10, y + 0.06], [0.155, y + 0.045], [0.15, y - 0.055], [0.08, y - 0.065], [0.015, y - 0.05]], 4); s.bone(p, null, { shade: 0.02 }); s.add(round([[0.29, y + 0.02], [0.38, y - 0.02], [0.37, y - 0.07], [0.28, y - 0.05]], 4), BONE, { up: 0.02, shade: 0.015, shine: 0.01 }); }
		// nose, palate, tongue, throat
		s.hollow(round([[-0.50, 0.00], [-0.36, 0.03], [-0.20, 0.03], [-0.10, -0.06], [-0.14, -0.13], [-0.32, -0.10], [-0.50, -0.06]]), { line: 1.2 });
		for (const y of [0.0, -0.055]) s.meat(ribbon([[-0.40, y - 0.02], [-0.28, y + 0.004], [-0.17, y - 0.035]], t => 0.021 * Math.pow(Math.sin(Math.PI * clamp(t + 0.1, 0.05, 0.95)), 0.5), 5), { grain: 0, long: 0.012, up: 0.012, shade: 0.012, shine: 0.008, line: 0.8 });
		s.meat(round([[0.42, -0.34], [0.46, -0.22], [0.52, -0.10], [0.46, -0.12], [0.36, -0.20], [0.30, -0.19], [0.27, -0.24], [0.38, -0.28]], 3), { grain: 0, long: 0.03 }); s.meat(ribbon([[0.40, -0.36], [0.365, -0.55], [0.365, -0.86]], t => 0.020), { grain: 0, long: 0.02, line: 0.8 });
		s.meat(round([[-0.17, 0.02], [-0.05, -0.02], [0.05, -0.09], [0.12, -0.16], [0.0, -0.18], [-0.05, -0.10]], 4), { grain: 0, long: 0.03 }); s.meat(round([[-0.13, -0.53], [-0.09, -0.62], [-0.10, -0.68], [-0.18, -0.64], [-0.34, -0.72], [-0.40, -0.70], [-0.36, -0.66], [-0.24, -0.63]], 4), { grain: 0, long: 0.02 });
		s.meat(round([[-0.44, -0.545], [-0.34, -0.47], [-0.18, -0.43], [-0.10, -0.47], [-0.12, -0.60], [-0.24, -0.66], [-0.38, -0.62]]), { up: 0.016 });
		s.hollow(ribbon([[-0.06, -0.12], [-0.02, -0.26], [-0.055, -0.46], [-0.03, -0.64], [0.0, -0.86]], t => 0.022 + 0.010 * Math.sin(t * 9), 5), { line: 1.1 });
		const jaw = round([[-0.52, -0.56], [-0.44, -0.58], [-0.42, -0.68], [-0.46, -0.72], [-0.505, -0.66]], 4); s.bone(jaw, null, { shade: 0.02 }); s.bone(ribbon([[-0.52, -0.135], [-0.34, -0.135], [-0.17, -0.155]], t => 0.024 * (1 - t * 0.55), 5), null, { shade: 0.015 });
		for (const [x, y, l, w] of [[-0.495, -0.145, 0.190, 0.042], [-0.395, -0.135, 0.235, 0.050], [-0.290, -0.130, 0.165, 0.046], [-0.190, -0.140, 0.140, 0.042]]) tooth(s, x, y, -Math.PI / 2 + (x + 0.35) * 0.5, l, w);
		for (const [x, y, l, w] of [[-0.488, -0.575, 0.190, 0.042], [-0.388, -0.565, 0.220, 0.048], [-0.285, -0.53, 0.150, 0.042]]) tooth(s, x, y, Math.PI / 2 - (x + 0.35) * 0.4, l, w);
		// its eye, cut through
		s.add(ribbon([[-0.30, 0.135], [-0.20, 0.10], [-0.06, 0.085]], t => 0.020 - 0.008 * t, 5), WHITE, { up: 0.026, line: 0.9, shade: 0.010, shine: 0 });
		s.add(oval(-0.375, 0.155, 0.098, 0.092, 0, 24), WHITE, { up: 0.032, line: 1.5, shade: 0.03, shine: 0 }); s.add(oval(-0.430, 0.155, 0.034, 0.058, 0.1, 18), ICE, { up: 0.004, line: 1.1, shade: 0.02, shine: 0, edge: false }); s.hollow(oval(-0.443, 0.155, 0.014, 0.028, 0.1, 12), { line: 0.6 });
		s.ink.push(...skinfolds(s, 0.04)); return s;
	},
	eye() {   // an eye as big as a plate, cut right through, with the muscles that turned it
		const s = new Slice(round([[-0.58, 0.16], [-0.46, 0.48], [-0.10, 0.58], [0.30, 0.56], [0.56, 0.30], [0.62, -0.06], [0.48, -0.42], [0.14, -0.58], [-0.26, -0.54], [-0.54, -0.30]]));
		const o = round([[-0.49, 0.12], [-0.38, 0.39], [-0.08, 0.48], [0.26, 0.46], [0.47, 0.24], [0.52, -0.06], [0.40, -0.35], [0.11, -0.48], [-0.22, -0.45], [-0.46, -0.24]]);
		const cuts_ = [20, 74, 122, 178, 236, 304, 380], reach = a => { let k = 0.36; while (k < 0.6 && near(o, Math.cos(a) * k, Math.sin(a) * k) > 0) k += 0.01; return k; };
		for (let i = 0; i < 6; i++) { const a = (cuts_[i] + 3.2) * Math.PI / 180, b = (cuts_[i + 1] - 3.2) * Math.PI / 180, p = []; for (let k = 0; k <= 5; k++) { const c = mix(a, b, k / 5) + 0.10, r = reach(c); p.push([Math.cos(c) * r, Math.sin(c) * r]); } for (let k = 5; k >= 0; k--) { const c = mix(a, b, k / 5); p.push([Math.cos(c) * 0.33, Math.sin(c) * 0.33]); } s.meat(round(p, 2), { grain: 0, long: 0.075 }); const m = mix(a, b, 0.5), q = (k, d) => [Math.cos(m + d) * k, Math.sin(m + d) * k]; for (const d of [-0.22, 0, 0.22]) s.dark.push(taper([q(0.36, d), q(0.41, d + 0.04), q(0.47, d + 0.10)], 0.006, { both: true, n: 3 })); }
		s.blood(oval(0, 0, 0.372, 0.362, 0, 40), { up: 0.016, line: 0.8 });
		s.add(oval(0, 0, 0.338, 0.328, 0, 40), WHITE, { up: 0.030, line: 1.5, shade: 0.085, shine: 0.0, cast: 0 });
		for (let i = 0; i < 19; i++) { const a = i / 19 * Math.PI * 2 + rnd() * 0.2, l = 0.05 + rnd() * 0.07, q = (k, d) => [Math.cos(a + d) * k, Math.sin(a + d) * k * 0.97]; s.dark.push(taper([q(0.335, 0), q(0.335 - l * 0.5, 0.06 * (rnd() - 0.5) * 4), q(0.335 - l, (rnd() - 0.5) * 0.3)], 0.0085)); }
		s.add(oval(0.0, 0.0, 0.205, 0.205, 0, 32), ICE, { up: 0.006, line: 1.9, shade: 0.05, shine: 0.0, cast: 0, edge: false });
		for (let i = 0; i < 30; i++) { const a = i / 30 * Math.PI * 2 + rnd() * 0.1, l = 0.045 + rnd() * 0.05, q = k => [Math.cos(a) * k, Math.sin(a) * k]; (i % 3 ? s.ink : s.light).push(taper([q(0.200), q(0.200 - l * 0.5), q(0.200 - l)], i % 3 ? 0.0055 : 0.0095, { n: 2 })); }
		s.hollow(oval(0.0, 0.0, 0.092, 0.098, 0, 24), { line: 0.5, up: 0.004 }); s.add(oval(-0.055, 0.075, 0.034, 0.028, 0.5, 14), WHITE, { up: 0.004, line: 0, shade: 0, shine: 0, cast: 0, edge: false });
		s.ink.push(...skinfolds(s, 0.05)); return s;
	},
	shank() {   // a forearm or a shin: two bones, small muscles packed round them
		const s = new Slice(round([[-0.47, 0.06], [-0.42, 0.26], [-0.26, 0.42], [-0.02, 0.45], [0.24, 0.43], [0.42, 0.24], [0.48, 0.0], [0.42, -0.24], [0.22, -0.43], [-0.04, -0.46], [-0.26, -0.40], [-0.42, -0.22]]));
		for (const p of [[[-0.41, 0.07], [-0.36, 0.24], [-0.22, 0.37], [-0.06, 0.39], [-0.02, 0.26], [-0.10, 0.13], [-0.24, 0.05]], [[0.01, 0.39], [0.22, 0.37], [0.36, 0.22], [0.40, 0.08], [0.28, 0.10], [0.12, 0.15], [0.03, 0.26]], [[0.27, 0.03], [0.41, 0.01], [0.37, -0.20], [0.20, -0.37], [0.12, -0.26], [0.19, -0.13]], [[0.12, -0.38], [-0.04, -0.40], [-0.23, -0.35], [-0.35, -0.20], [-0.26, -0.13], [-0.08, -0.17], [0.08, -0.22]], [[-0.41, 0.01], [-0.38, -0.13], [-0.27, -0.08], [-0.21, -0.01]]]) s.meat(round(p), { grain: 0, long: 0.06 });
		s.add(ribbon([[-0.10, 0.0], [0.02, -0.01], [0.10, 0.0]], 0.014), WHITE, { up: 0.014, line: 0.9, shade: 0.006, shine: 0 }); ring(s, -0.12, 0.0, 0.106, 0.056); ring(s, 0.13, -0.005, 0.120, 0.064, 0.3);
		s.vein([[-0.34, 0.13], [-0.20, 0.18], [-0.08, 0.33]], 0.010); s.vein([[0.10, 0.31], [0.20, 0.25], [0.31, 0.16]], 0.009); s.vein([[0.34, -0.06], [0.30, -0.18], [0.21, -0.29]], 0.009); s.vein([[-0.26, -0.21], [-0.08, -0.29], [0.05, -0.31]], 0.010);
		s.ink.push(...skinfolds(s, 0.04)); return s;
	},
	jaw() {   // half a ring of jaw, its teeth cut lengthwise; another one turned round under it makes the mouth
		const arc = (r, k, from = 180, to = 0, n = 13) => Array.from({ length: n }, (_, i) => { const a = (from + (to - from) * i / (n - 1)) * Math.PI / 180; return [Math.cos(a) * r, Math.sin(a) * r * k]; });
		const s = new Slice(round([[-1.0, -0.10], ...arc(1.0, 0.92, 172, 8, 11), [1.0, -0.10], [0.82, -0.20], [0.66, -0.10], ...arc(0.62, 0.86, 8, 172, 9), [-0.66, -0.10], [-0.82, -0.20]], 3));
		const gum = round([[-0.90, -0.04], ...arc(0.89, 0.90, 170, 10, 11), [0.90, -0.04], [0.80, -0.11], [0.71, -0.03], ...arc(0.69, 0.88, 10, 170, 9), [-0.71, -0.03], [-0.80, -0.11]], 2); s.meat(gum, { grain: 0, long: 0.05, gap: 0.034 });
		const b = round([...arc(0.845, 0.90, 168, 12, 13), ...arc(0.735, 0.89, 14, 166, 11)], 2); const f = s.bone(b, null, { shade: 0.025 }); sponge(s, f, 46);
		for (const [a, l, w] of [[164, 0.40, 0.088], [138, 0.60, 0.112], [113, 0.42, 0.098], [90, 0.37, 0.088], [68, 0.42, 0.096], [42, 0.58, 0.112], [16, 0.40, 0.088]]) { const r = a * Math.PI / 180; tooth(s, Math.cos(r) * 0.80, Math.sin(r) * 0.80 * 0.9, r + Math.PI + (90 - a) * 0.0022, l, w); }
		s.ink.push(...skinfolds(s, 0.04)); return s;
	},
};
// a round bone with its marrow
function ring(s, x, y, r, hole, turn = 0) {
	const p = oval(x, y, r, r * 0.92, turn, 26, 0.035), q = oval(x + 0.006, y - 0.004, hole, hole * 0.94, turn, 20, 0.05); s.bone(p, q); s.add(q, GUT, { up: 0.006, line: 1.2, shade: 0.024, shine: 0, cast: 0, edge: false });
	s.light.push(taper([[x - hole * 0.5, y + hole * 0.1], [x - hole * 0.2, y + hole * 0.45], [x + hole * 0.3, y + hole * 0.5]], 0.006, { both: true }));
	for (let i = 0; i < 9; i++) { const a = i / 9 * 6.283 + rnd() * 0.4, m = mix(hole, r, 0.3 + 0.4 * rnd()); s.dark.push(taper([[x + Math.cos(a) * m, y + Math.sin(a) * m * 0.92], [x + Math.cos(a + 0.25) * m, y + Math.sin(a + 0.25) * m * 0.92], [x + Math.cos(a + 0.45) * m, y + Math.sin(a + 0.45) * m * 0.92]], 0.004, { both: true, n: 3 })); }
}
// the open mesh inside a flat bone: short dark strokes, all one way
function sponge(s, f, n) { let tries = 0; for (let i = 0; i < n && tries < 4000; tries++) { const x = f.x + FAR + rnd() * (f.w * STEP - 2 * FAR), y = f.y + FAR + rnd() * (f.h * STEP - 2 * FAR); if (f.d(x, y) < 0.030) continue; i++; const a = -0.9 + (rnd() - 0.5) * 0.9, l = 0.016 + rnd() * 0.02; s.dark.push(taper([[x - Math.cos(a) * l, y - Math.sin(a) * l], [x, y + 0.003], [x + Math.cos(a) * l, y + Math.sin(a) * l]], 0.0055, { both: true, n: 2 })); } }
// a few short strokes from the rim of the slab into its fat
function skinfolds(s, long) { return feather(s.base, { long, gap: 0.075, w: 0.010, from: -0.35, slant: 0.3 }); }
const star = (x, y, r, q, n) => round(Array.from({ length: n * 2 }, (_, i) => { const a = i / n * Math.PI + x * 5, k = i % 2 ? q : r * (0.85 + 0.3 * rnd()); return [x + Math.cos(a) * k, y + Math.sin(a) * k]; }), 2);
const folds = (pts, r) => { const c = curve(pts, 5), o = []; for (let i = 2; i < c.length - 2; i += 2) { const a = c[i - 1], b = c[i + 1], l = Math.hypot(b[0] - a[0], b[1] - a[1]) || 1, m = [-(b[1] - a[1]) / l * r, (b[0] - a[0]) / l * r], k = i % 4 ? 1 : -1; o.push(taper([[c[i][0] + m[0] * k, c[i][1] + m[1] * k], [c[i][0] + m[0] * k * 0.4, c[i][1] + m[1] * k * 0.4 + 0.004], [c[i][0] - m[0] * k * 0.2, c[i][1] - m[1] * k * 0.2]], 0.010, { n: 3 })); } return o; };
// a tooth cut lengthwise: from its root at x, y along `a` (radians); it goes through the whole slab
function tooth(s, x, y, a, l, w) {
	const at = (u, v) => [x + Math.cos(a) * u * l - Math.sin(a) * v * w, y + Math.sin(a) * u * l + Math.cos(a) * v * w];
	const f = s.add(round([at(-0.26, 0.10), at(-0.12, 0.44), at(0.10, 0.60), at(0.27, 0.72), at(0.36, 1.0), at(0.52, 0.94), at(0.72, 0.62), at(0.90, 0.24), at(0.985, 0.05), at(0.985, -0.05), at(0.90, -0.24), at(0.72, -0.62), at(0.52, -0.94), at(0.36, -1.0), at(0.27, -0.72), at(0.10, -0.60), at(-0.12, -0.44), at(-0.26, -0.10)], 2), WHITE, { tooth: true, up: 0.016, line: 1.35, shade: w * 0.55, shine: 0, cast: 0.03 });
	s.dark.push(taper([at(0.30, 0.8), at(0.37, 0.0), at(0.30, -0.8)], w * 0.10, { both: true, of: f }));
	s.add(leaf([at(-0.14, 0), at(0.16, 0.05), at(0.50, 0)], w * 0.24), GUT, { up: 0.018, line: 0.8, shade: 0.01, shine: 0, cast: 0, edge: false, thin: true });
}

exports.cuts = CUTS;
// the line a slice opens out of, a metre to each side: nothing but its skin
const line = () => { const m = { P: [], N: [], UV: [], C: [], idx: [] }, at = [[-1, 0.1], [-0.6, 0.8], [0, 1], [0.6, 0.8], [1, 0.1]], N = 6;
	at.forEach(([x, r], k) => { for (let i = 0; i < N; i++) { const a = i / N * 2 * Math.PI; m.P.push([x, Math.cos(a) * r * 0.055, Math.sin(a) * r * 0.055]); m.N.push([0, Math.cos(a), Math.sin(a)]); m.UV.push([0, 0]); m.C.push([0, 1, 0, SKIN / 10]); if (k) { const j = (i + 1) % N, u = (k - 1) * N, v = k * N; m.idx.push(u + i, v + i, v + j, u + i, v + j, u + j); } } });
	return m; };
exports.build = () => ({ ...Object.fromEntries(Object.entries(CUTS).map(([k, f]) => { seed = 7 + k.length * 31; return [k, f().mesh()]; })), line: line() });
const drawn = {};
exports.comic = {
	big: 0.5, texel: 0.0032,
	ink: {
		axis: 2,   // (the strokes light breaks up into: along the edge they'd be fine stripes on a big flat face)
		shut: 0, folds: 0, forms: 0, under: 0, nicks: 0, black: 0.2, blotch: 0, ridge: 0,
		hand(q) {
			if (q.name === 'line') { q.ink.fill(-1); q.paint.fill(0.02); return; }
			const s = drawn[q.name] ??= (seed = 7 + q.name.length * 31, CUTS[q.name]()), big = 0.5;
			for (let i = 0; i < q.w * q.h; i++) {
				const t = q.own[i]; if (t < 0) continue; const c = q.I[t], x = q.X[i * 3] / big, y = q.X[i * 3 + 1] / big, z = Math.abs(q.X[i * 3 + 2]) / big;
				const id = Math.round(q.C[c * 4 + 3] * 10);
				if (id === SKIN) { q.ink[i] = (z - T * 0.34) * big; q.paint[i] = 0.02; continue; }
				if (id === FAT && z < T - 0.002) { q.ink[i] = Math.max(z - T * 0.84, T * 0.50 - z) * big; q.paint[i] = -0.02; continue; }
				const [, ink, tone] = s.at(x, y); q.ink[i] = ink * big; q.paint[i] = tone - 0.5;
				if (Math.abs(q.N[c * 3 + 2]) < 0.5 && z < T - 0.002) q.ink[i] = -1;   // (the side of a tooth)
			}
		},
		mats: Object.fromEntries(Array.from({ length: 8 }, (_, i) => [i, { tone: null }])),
	},
	pieces: {},
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['8f3f5f', 'e0839a', 'f7b9c0'], ['b9808f', 'f0ddd4', 'fff8f0'], ['a28c84', 'e9dabf', 'fdf5e2'], ['471a35', '8b3d5f', 'c0718c'], ['a6e9f5', 'd9fbff', 'ffffff', 0.9], ['a5b3c0', 'f3f4ee', 'ffffff'], ['1c6680', '4fbdd4', 'b5f0fa', 0.25], ['0a0508', '4b1222', '7f3040']],
};
