// Draws ink on what isn't raw flesh: stone, eels, an empty skin, brass, dead hands, old wood, wax, lace (things.json says which piece is what).
// Each stuff has its own hand: wood its long grain and its peeling paint, stone its cracks and chipped edges, wax its runs, cloth its folds.
//   node tools/comic/drawings/things.js <folder with unwrap_enemy.gd's raw numbers> <who> [piece ...]
// The sheets are as draw.js's (red = ink, green = strokes light breaks up into, blue = how light the paint is), but the empty skin's: green = the ink on its inside.
const fs = require('fs'), path = require('path');
const { Piece, V, clamp, mix, step, noise, rnd, start, png } = require('./draw.js');
const [RAW, WHO, ...ONLY] = process.argv.slice(2), OUT = path.join(process.env.OUT, 'enemies', WHO), IT = require('./things.json')[WHO];
const lens = t => Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7), REACH = 0.004;

class Thing extends Piece {
	constructor(name) {
		super(WHO + '_' + name, { raw: RAW, big: IT.big, all: true, out: OUT }); this.name = name;
		const b = fs.readFileSync(path.join(RAW, WHO + '_' + name + '.bin')), n = b.readUInt32LE(0), at = 16 + n * 12 * 4 + b.readUInt32LE(4) * 4;
		this.grain = new Float32Array(b.buffer.slice(b.byteOffset + at, b.byteOffset + at + n * 12)); this.along = new Float32Array(b.buffer.slice(b.byteOffset + at + n * 12, b.byteOffset + at + n * 20));   // (along: the UV the game's mesh has)
		this.big = IT.big; let a = 0; for (let t = 0; t < this.I.length; t += 3) { const [i, j, k] = [this.p(this.I[t]), this.p(this.I[t + 1]), this.p(this.I[t + 2])]; a += V.len(V.cross(V.sub(j, i), V.sub(k, i))) / 2; } this.area = a;
	}
	col(i, k) { return this.C[i * 4 + k]; }
	mask(k) { const B = new Float32Array(this.n); for (let i = 0; i < this.n; i++) B[i] = this.col(i, k); return B; }
	way(i) { return [this.grain[i * 3], this.grain[i * 3 + 1], this.grain[i * 3 + 2]]; }
	hollows(shut, o = {}) { return this.field(i => 1 - shut * step(o.open ?? 0.78, o.deep ?? 0.12, this.col(i, 1)) - (o.fold ?? 1.9) * Math.max(this.fold[i], 0) - (o.form ?? 1.7) * Math.max(this.form[i], 0) - (o.under ?? 0.12) * Math.max(-this.nor(i)[1], 0) - (o.more ? o.more(i) : 0)); }
	edge(of, level, wide, o = {}) {   // a line where this crosses `level`
		const slope = new Float32Array(this.n); for (let i = 0; i < this.n; i++) { const f = this.feel(of, this.p(i), this.nor(i)); slope[i] = f ? V.len(f.g) : 0; }
		for (let i = 0; i < this.w * this.h; i++) if (this.own[i] >= 0) { const g = this.lay(slope, 1, i)[0]; if (g < (o.steep ?? 4)) continue; const w = wide * (0.5 + noise(this.X[i * 3] * 30, this.X[i * 3 + 1] * 30, this.X[i * 3 + 2] * 30)); this.ink[i] = Math.max(this.ink[i], w - Math.abs(this.lay(of, 1, i)[0] - level) / g); }
	}
	some(ok) { const l = []; for (let i = 0; i < this.n; i++) if (ok(i)) l.push(i); return l; }
	// bundles of long lines the way `way` says, this many a square metre
	lines(many, from, way, o = {}) {
		let made = 0; if (!from.length) return 0;
		for (let k = 0; k < this.area * many * from.length / this.n; k++) {
			const i = from[Math.floor(rnd() * from.length)], n = this.nor(i); let d = way(i); if (!d || V.len(d) < 0.3) continue; d = V.sub(d, V.mul(n, V.dot(n, d))); if (V.len(d) < 0.2) continue; d = V.norm(d);
			const s = V.norm(V.cross(n, d)), set = 1 + Math.floor(rnd() * (o.set ?? 3.5)), long = (o.long ?? 0.10) * (0.4 + 0.5 * rnd() + 0.9 * rnd() * rnd());
			for (let j = 0; j < set; j++) { this.run(V.add(this.p(i), V.add(V.mul(s, j * (o.gap ?? 0.010) * (0.8 + 0.4 * rnd())), V.mul(d, (rnd() - 0.5) * 0.03))), n, o.one ? d : rnd() < 0.5 ? d : V.mul(d, -1), long * (0.6 + 0.6 * rnd()), (o.wide ?? 0.0019) * (0.7 + 0.7 * rnd()), { bend: o.bend ?? 0.25, shape: o.shape ?? lens }); made++; }
		}
		return made;
	}
	cracks(many, from, o = {}) {   // each turns as it goes, and splits now and then
		let made = 0; if (!from.length) return 0;
		const go = (p, n, d, w, left) => { for (let j = 0; j < left && w > 0.0005; j++) { const l = (o.long ?? 0.02) * (0.6 + 1.1 * rnd()), w2 = w * (o.thin ?? 0.72), pts = this.run(p, n, d, l, w, { bend: 0.1, shape: t => mix(1, w2 / w, t) }); if (pts.length < 2) return; p = pts[pts.length - 1]; const s = V.cross(n, d); if (rnd() < 0.25) go(p, n, V.norm(V.add(d, V.mul(s, rnd() < 0.5 ? 1.1 : -1.1))), w2 * 0.7, 2); d = V.norm(V.add(d, V.mul(s, (rnd() - 0.5) * 1.9))); w = w2; } };
		for (let k = 0; k < this.area * many * from.length / this.n; k++) { const i = from[Math.floor(rnd() * from.length)], n = this.nor(i); go(this.p(i), n, V.norm(V.cross(n, [rnd() - 0.5, rnd() - 0.5, rnd() - 0.5])), (o.wide ?? 0.0026) * (0.7 + 0.6 * rnd()), o.turns ?? 6); made++; }
		return made;
	}
	each(fn) { for (let i = 0; i < this.w * this.h; i++) if (this.own[i] >= 0) fn(i, this.X[i * 3], this.X[i * 3 + 1], this.X[i * 3 + 2]); }
}
const DOWN = () => [0, -1, 0], drip = t => t < 0.86 ? 0.55 + 0.25 * t : t < 0.95 ? 1.25 : 0.5;

const HOW = {
	stone(q) {
		const S = q.hollows(0.85, { under: 0.16 }), a = q.blacks(S, 0.52, { long: 0.024, apart: 0.011 }), bare = q.some(i => q.col(i, 2) < 0.3 && S[i] > 0.6), hatch = q.some(i => q.col(i, 2) < 0.3 && S[i] > 0.52 && S[i] < 0.75);
		q.edge(q.mask(2), 0.72, 0.0026); q.edge(q.mask(2), 0.34, 0.0022);
		const c = q.cracks(3.0, bare, { long: 0.030, wide: 0.0034, turns: 7 }), l = q.lines(26, bare, i => V.cross(q.nor(i), [rnd() - 0.5, 1, rnd() - 0.5]), { long: 0.030, set: 3, gap: 0.009, wide: 0.0016 }) + q.lines(60, hatch, i => V.cross(q.nor(i), [0.6, 1, 0.3]), { long: 0.045, set: 5, gap: 0.0095, wide: 0.0018 });   // (chisel marks, and hatching where it turns to the dark)
		const worn = q.mask(0); q.each((i, x, y, z) => { q.paint[i] += 0.32 * step(0.45, 0.85, q.lay(worn, 1, i)[0]) + (noise(x * 2.2, y * 9, z * 2.2) - 0.5) * 0.22; });
		q.save(S, { ridge: 0.8 }); return `strokes ${a}, cracks ${c}, marks ${l}`;
	},
	earth(q) {
		const S = q.hollows(0.7), a = q.blacks(S, 0.5, { long: 0.03, apart: 0.013 }), c = q.cracks(4, q.some(i => S[i] > 0.6), { long: 0.04, wide: 0.0036 });
		q.each((i, x, y, z) => { q.paint[i] += (noise(x * 3, y * 3, z * 3) - 0.5) * 0.5; }); q.save(S); return `strokes ${a}, cracks ${c}`;
	},
	eel(q) {
		const S = q.hollows(0.75), a = q.blacks(S, 0.52, { long: 0.026, apart: 0.010 }), ok = q.some(i => S[i] > 0.55 && q.col(i, 3) < 0.3 && q.col(i, 0) > 0.004), over = q.some(i => S[i] > 0.6 && q.col(i, 3) < 0.3 && q.nor(i)[1] < 0.2 && q.col(i, 0) > 0.004);
		q.edge(q.mask(3), 0.35, 0.0026);
		const l = q.lines(90, ok, i => q.way(i), { long: 0.13, set: 2.6, gap: 0.011, wide: 0.0019 }), r = q.lines(75, over, i => V.cross(q.nor(i), q.way(i)), { long: 0.026, set: 4.5, gap: 0.013, wide: 0.0018 });   // (long lines down its back, folds across its belly)
		q.each((i, x, y, z) => { q.paint[i] += (noise(x * 7, y * 7, z * 7) - 0.5) * 0.28; }); q.save(S, { ridge: 1.1 }); return `strokes ${a}, lines ${l}, folds ${r}`;
	},
	pale(q) {
		const S = q.hollows(0.72), a = q.blacks(S, 0.50, { long: 0.020, apart: 0.009 }), body = q.some(i => S[i] > 0.6 && q.col(i, 3) < 0.2);
		q.edge(q.mask(3), 0.35, 0.0022);
		const c = q.cracks(26, body, { long: 0.026, wide: 0.0017, turns: 6, thin: 0.8 }), l = q.lines(80, body, i => q.way(i), { long: 0.05, set: 3, gap: 0.008, wide: 0.0014 });   // (veins, and skin pulled tight)
		q.save(S, { ridge: 1.1 }); return `strokes ${a}, veins ${c}, lines ${l}`;
	},
	skin(q) {   // an empty skin: outside creased, with bristles the way it grew; inside, veins that split from its middle out
		const S = q.field(i => 1 - 0.55 * step(0.62, 0.95, q.col(i, 1)) - 0.25 * step(0.9, 0.55, q.col(i, 0))), a = q.blacks(S, 0.52, { long: 0.040, apart: 0.013, slant: 0.4 }), in_ = q.some(i => q.col(i, 0) > 0.65);
		const l = q.lines(95, in_, i => [q.p(i)[0] * 0.5, 0, 1], { long: 0.055, set: 4, gap: 0.010, wide: 0.0019, one: true, shape: t => Math.pow(1 - t, 0.8) }), c = q.lines(16, in_, () => [rnd() - 0.5, 0, rnd() - 0.5], { long: 0.22, set: 2, gap: 0.016, wide: 0.0030, bend: 1.2 });
		const outside = q.ink; q.ink = new Float32Array(q.w * q.h).fill(-1); let v = 0;
		const grow = (p, d, w, long) => { const pts = q.run(p, [0, 1, 0], d, long, w, { bend: 0.9, shape: t => 1 - 0.35 * t }); v++; if (pts.length < 3 || w < 0.0012) return; const e = pts[pts.length - 1]; for (const s of [-1, 1]) if (rnd() < 0.88) { const a = s * (0.25 + 0.55 * rnd()), c = Math.cos(a), n = Math.sin(a); grow(e, [d[0] * c - d[2] * n, 0, d[0] * n + d[2] * c], w * (0.62 + 0.16 * rnd()), long * (0.70 + 0.3 * rnd())); } };
		for (let k = 0; k < 13; k++) for (const s of [-1, 1]) grow([s * 0.02, 0, (-1.4 + k * 0.23) * q.big], V.norm([s, 0, (rnd() - 0.4) * 0.9]), 0.0052, 0.17);
		grow([0, 0, -1.5 * q.big], [0, 0, 1], 0.0062, 1.4);
		const inside = q.ink, rgb = Buffer.alloc(q.w * q.h * 3), far = x => clamp(Math.round((clamp(x / REACH, -1, 1) * 0.5 + 0.5) * 255), 0, 255);
		q.each((i, x, y, z) => { rgb[i * 3] = far(outside[i]); rgb[i * 3 + 1] = far(inside[i]); rgb[i * 3 + 2] = clamp(Math.round((0.5 + (q.lay(S, 1, i)[0] - 0.80) * 0.7 + (noise(x * 5, 1, z * 5) - 0.5) * 0.65 + (noise(x * 17, 5, z * 9) - 0.5) * 0.3) * 255), 0, 255); });
		png(path.join(OUT, q.name + '.png'), q.w, q.h, rgb); return `strokes ${a}, bristles ${l}, creases ${c}, veins ${v}`;
	},
	claw(q) {
		const S = q.hollows(0.6), a = q.blacks(S, 0.5, { long: 0.016, apart: 0.008 }), l = q.lines(220, q.some(i => S[i] > 0.55), i => q.way(i), { long: 0.045, set: 2, gap: 0.006, wide: 0.0013 });
		q.save(S); return `strokes ${a}, lines ${l}`;
	},
	brass(q) {
		const S = q.hollows(0.9, { open: 0.42, deep: 0.10, under: 0.10 }), a = q.blacks(S, 0.52, { long: 0.022, apart: 0.010 }), flat = q.some(i => S[i] > 0.62 && q.col(i, 0) < 0.85), worn = q.mask(0), rim = q.some(i => q.col(i, 0) > 0.8);
		const c = q.cracks(5.0, flat, { long: 0.022, wide: 0.0024, turns: 5 }), n = q.lines(26, rim, i => V.cross(q.nor(i), [rnd() - 0.5, rnd() - 0.5, rnd() - 0.5]), { long: 0.016, set: 2, gap: 0.008, wide: 0.0022, shape: t => 1 - t }), l = q.lines(30, flat, i => q.way(i), { long: 0.075, set: 4, gap: 0.010, wide: 0.0016 });
		const open = q.mask(1); q.each((i, x, y, z) => { q.paint[i] += 0.30 * step(0.55, 0.95, q.lay(worn, 1, i)[0]) - 0.12 - 0.42 * step(0.80, 0.55, q.lay(open, 1, i)[0]) + (noise(x * 5, y * 5, z * 5) - 0.5) * 0.26; }); q.save(S, { ridge: 0.9 }); return `strokes ${a}, cracks ${c}, nicks ${n}, lines ${l}`;
	},
	nerve(q) { const S = q.hollows(0.5), a = q.blacks(S, 0.4, { long: 0.014, apart: 0.009 }), l = q.lines(260, q.some(() => true), i => q.way(i), { long: 0.07, set: 2, gap: 0.006, wide: 0.0014 }); q.save(S); return `strokes ${a}, lines ${l}`; },
	dead(q) {   // a hand as big as you, long dead: every crease and every tendon of it
		const S = q.hollows(0.85, { open: 0.80, deep: 0.25 }), a = q.blacks(S, 0.53, { long: 0.026, apart: 0.009 }), ok = q.some(i => S[i] > 0.55);
		const l = q.lines(150, ok, i => q.way(i), { long: 0.075, set: 3.5, gap: 0.009, wide: 0.0017 }), r = q.lines(90, ok, i => V.cross(q.nor(i), q.way(i)), { long: 0.030, set: 3.5, gap: 0.010, wide: 0.0018 }), c = q.cracks(7, ok, { long: 0.022, wide: 0.0018 });
		q.each((i, x, y, z) => { q.paint[i] += (noise(x * 6, y * 6, z * 6) - 0.5) * 0.4; }); q.save(S, { ridge: 1.3 }); return `strokes ${a}, tendons ${l}, creases ${r}, veins ${c}`;
	},
	iron(q) {
		const S = q.hollows(0.8), a = q.blacks(S, 0.52, { long: 0.018, apart: 0.009 }), flat = q.some(i => S[i] > 0.6), c = q.cracks(9, flat, { long: 0.016, wide: 0.0022, turns: 4 }), l = q.lines(70, flat, i => V.cross(q.nor(i), [rnd() - 0.5, rnd() - 0.5, rnd() - 0.5]), { long: 0.02, set: 3, gap: 0.007, wide: 0.0015 });
		const worn = q.mask(0); q.each((i, x, y, z) => { q.paint[i] += 0.4 * step(0.5, 0.9, q.lay(worn, 1, i)[0]) - 0.1 + (noise(x * 7, y * 7, z * 7) - 0.5) * 0.4; }); q.save(S); return `strokes ${a}, cracks ${c}, marks ${l}`;
	},
	wood(q) {   // blue under a half: bare wood; over it: the paint that's left on it
		const S = q.hollows(0.85, { open: 0.90, deep: 0.35, under: 0 }), a = q.blacks(S, 0.52, { long: 0.034, apart: 0.012 }), worn = q.mask(0), up = i => [(rnd() - 0.5) * 0.06, 1, 0], ok = q.some(i => S[i] > 0.6);
		const left = (x, y, z, r) => { const h = y / q.big; return (WHO === 'knock' && q.name === 'leaf' ? 0.80 : 0.66) - r * 0.40 - (1 - step(0, 1.1, h)) * 0.45 + (noise(x * 2.6, y * 1.5, z * 2.6) - 0.5) * 0.95 + (noise(x * 9, y * 4.2, z * 9) - 0.5) * 0.42 + (noise(x * 34, y * 15, z * 34) - 0.5) * 0.16; }, M = new Float32Array(q.w * q.h);
		q.each((i, x, y, z) => { const r = q.lay(worn, 1, i)[0], e = 0.0022, m = M[i] = left(x, y, z, r) - 0.5, g = Math.hypot(left(x + e, y, z, r) - left(x - e, y, z, r), left(x, y + e, z, r) - left(x, y - e, z, r), left(x, y, z + e, r) - left(x, y, z - e, r)) / (2 * e); q.ink[i] = Math.max(q.ink[i], 0.0024 * (0.5 + noise(x * 20, y * 20, z * 20)) - Math.abs(m) / Math.max(g, 1.5)); });   // (a line round every flake)
		const l = q.lines(75, ok, up, { long: 0.30, set: 3.4, gap: 0.013, wide: 0.0018, bend: 0.10 }), c = q.lines(6, ok, up, { long: 0.42, set: 1.2, wide: 0.0046, bend: 0.12 });
		let knots = 0; for (let k = 0; k < q.area * 1.1; k++) { const i = ok[Math.floor(rnd() * ok.length)], n = q.nor(i), p = q.p(i), s = V.norm(V.cross(n, [0, 1, 0])); if (Math.abs(n[1]) > 0.4) continue; for (let r = 0.008; r < 0.034; r += 0.008) { const pts = []; for (let t = 0; t <= 20; t++) { const f = q.feel(q.fold, V.add(p, V.add(V.mul(s, Math.sin(t / 20 * 6.283) * r), V.mul([0, 1, 0], Math.cos(t / 20 * 6.283) * r * 1.9))), n); if (f) pts.push(f.p); } if (pts.length > 12) q.stroke(pts, pts.map((_, t) => 0.0009 + 0.0009 * Math.abs(Math.sin(t * 0.7 + r * 90))), n); } knots++; }
		q.save(S, { tone: (i, s) => { const x = q.X[i * 3], y = q.X[i * 3 + 1], z = q.X[i * 3 + 2], g = noise(x * 26, y * 1.6, z * 26) * 0.6 + noise(x * 70, y * 4, z * 70) * 0.4, t = clamp(0.5 + (s - 0.86) * 0.9 + (g - 0.5) * 0.75 - 0.5 * (1 - step(0, 0.9, y / q.big + (noise(x * 3, 1, z * 3) - 0.5) * 0.6)), 0.02, 0.98); return M[i] > 0 ? 0.5 + 0.5 * clamp(t + 0.10 * (noise(x * 3, y * 3, z * 3) - 0.5), 0.04, 1) : 0.5 * t * 0.96; } });
		return `strokes ${a}, grain ${l}, splits ${c}, knots ${knots}`;
	},
	mouth(q) {
		const S = q.hollows(0.0, { fold: 1.9, form: 1.6, under: 0.05, more: i => 0.55 * step(0.62, 1.0, q.col(i, 1)) }), a = q.blacks(S, 0.52, { long: 0.020, apart: 0.009 }), B = q.mask(0), gum = q.some(i => B[i] < 0.2 && S[i] > 0.55), tooth = q.some(i => B[i] > 0.8);
		q.edge(B, 0.5, 0.0034); const l = q.lines(150, tooth, i => [0, 1, 0], { long: 0.040, set: 2.5, gap: 0.007, wide: 0.0013 }), r = q.lines(70, gum, i => [0, 1, 0], { long: 0.05, set: 3, gap: 0.010, wide: 0.0018 }), c = q.cracks(20, tooth, { long: 0.012, wide: 0.0014, turns: 4 });
		q.save(S, { ridge: 1.1 }); return `strokes ${a}, lines ${l + r}, cracks ${c}`;
	},
	wax(q) {
		const S = q.hollows(0.78, { open: 0.72 }), a = q.blacks(S, 0.52, { long: 0.024, apart: 0.0095 }), bone = q.mask(0), linen = q.mask(2), cloth = q.mask(3), wax = q.some(i => cloth[i] < 0.4 && linen[i] < 0.25 && bone[i] < 0.4 && S[i] > 0.5), wool = q.some(i => cloth[i] > 0.6 && S[i] > 0.5);
		q.edge(bone, 0.5, 0.0024); q.edge(linen, 0.32, 0.0024); q.edge(cloth, 0.5, 0.0028);
		const l = q.lines(150, wax, DOWN, { long: 0.075, set: 2.6, gap: 0.008, wide: 0.0017, one: true, shape: drip, bend: 0.12 }), f = q.lines(95, wool, i => V.add(q.way(i), [0, 0.6, 0]), { long: 0.11, set: 2.4, gap: 0.013, wide: 0.0021, bend: 0.5 });   // (wax ran down it; cloth folds)
		q.each((i, x, y, z) => { q.paint[i] += (noise(x * 24, y * 2.6, z * 24) - 0.5) * 0.42 * (1 - q.lay(cloth, 1, i)[0] * 0.5); }); q.save(S, { ridge: 1.1 }); return `strokes ${a}, runs ${l}, folds ${f}`;
	},
	lace(q) {   // no holes: closed cloth with its flowers sewn on, in a lighter tone, and its long folds
		const S = q.hollows(0.62, { open: 0.70, deep: 0.05, under: 0 }), a = q.blacks(S, 0.50, { long: 0.034, apart: 0.012 }), ok = q.some(i => S[i] > 0.5), l = q.lines(42, ok, i => V.add(q.way(i), [0, 0.5, 0]), { long: 0.17, set: 2.2, gap: 0.014, wide: 0.0019, bend: 0.35 });
		const h = (a, b) => { const v = Math.sin(a * 127.1 + b * 311.7) * 43758.5453; return v - Math.floor(v); };
		q.each(i => { let [u, v] = q.lay(q.along, 2, i); u = (u + 17) * 4.2; v = (v + 17) * 4.2; u += 0.5 * (Math.floor(v) & 1); const a = Math.floor(u), b = Math.floor(v), x = u - a - 0.5 + (h(a + 3, b) - 0.5) * 0.3, y = v - b - 0.5 + (h(a, b + 5) - 0.5) * 0.3, r = Math.hypot(x, y) * (0.9 + 0.6 * h(a + 9, b)), ang = Math.atan2(y, x) + h(a, b) * 6.28, pet = 0.27 + 0.085 * Math.cos(ang * 5); q.paint[i] += r < 0.085 ? -0.22 : r < pet ? 0.26 : Math.abs(x + 0.16 * Math.sin(y * 6.28 + h(a, b) * 6)) < 0.035 ? 0.24 : -0.06; });
		q.save(S, { ridge: 1.0 }); return `strokes ${a}, folds ${l}`;
	},
	cloth(q) { const S = q.hollows(0.62, { open: 0.70, deep: 0.10, under: 0 }), a = q.blacks(S, 0.48, { long: 0.034, apart: 0.012 }), l = q.lines(60, q.some(i => S[i] > 0.5), i => V.add(q.way(i), [0, 0.5, 0]), { long: 0.18, set: 2.4, gap: 0.014, wide: 0.0022, bend: 0.35 }); q.each((i, x, y, z) => { q.paint[i] += (noise(x * 6, y * 2, z * 6) - 0.5) * 0.4; }); q.save(S, { ridge: 1.1 }); return `strokes ${a}, folds ${l}`; },
};
for (const name of Object.keys(IT.pieces)) {
	if ((ONLY.length && !ONLY.includes(name)) || !fs.existsSync(path.join(RAW, WHO + '_' + name + '.bin'))) continue;
	start(WHO + name.replace(/_[lr]$/, '')); const t = Date.now(), q = new Thing(name), said = HOW[IT.pieces[name]](q); console.log(`${name} (${IT.pieces[name]}) ${q.w}x${q.h} ${said} ${Date.now() - t} ms`);
}
