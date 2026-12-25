// Draws ink on an enemy of raw flesh: black in its hollows with strokes running out of it, the muscles as long lines the way
// they run, a line round every bone that shows, cracks in the bone.
//   node tools/comic/drawings/raw.js <folder with unwrap_enemy.gd's raw numbers> <who> [piece ...]
// The sheets are as draw.js's: red = ink, green = the strokes light breaks up into, blue = how light the paint is.
const fs = require('fs'), path = require('path');
const { Piece, V, clamp, mix, step, noise, rnd, start } = require('./draw.js');
const [RAW, WHO, ...ONLY] = process.argv.slice(2), OUT = path.join(process.env.OUT, 'enemies', WHO);
const BIG = { headsman: 0.62, beast: 0.85, reunion: 0.80, undertaker: 0.55 }[WHO] ?? 1;   // (a bigger enemy is drawn with a bigger brush)
const lens = t => Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7);

class Raw extends Piece {
	constructor(name) {
		super(WHO + '_' + name, { raw: RAW, big: BIG, all: true, out: OUT }); this.name = name;
		const b = fs.readFileSync(path.join(RAW, WHO + '_' + name + '.bin')), n = b.readUInt32LE(0), at = 16 + n * 12 * 4 + b.readUInt32LE(4) * 4;
		this.grain = new Float32Array(b.buffer.slice(b.byteOffset + at, b.byteOffset + at + n * 12)); this.along = new Float32Array(b.buffer.slice(b.byteOffset + at + n * 12, b.byteOffset + at + n * 20));   // (along: across its muscles, and up them)
	}
	bone(i) { return step(0.35, 0.65, this.C[i * 4]); }
	dark(i) { return step(0.2, 0.8, this.C[i * 4 + 3]); }
	way(i) { return [this.grain[i * 3], this.grain[i * 3 + 1], this.grain[i * 3 + 2]]; }
	edge(of, wide) {   // a line where this begins
		const slope = new Float32Array(this.n); for (let i = 0; i < this.n; i++) { const f = this.feel(of, this.p(i), this.nor(i)); slope[i] = f ? V.len(f.g) : 0; }
		for (let i = 0; i < this.w * this.h; i++) if (this.own[i] >= 0) { const g = this.lay(slope, 1, i)[0]; if (g < 4) continue; const w = wide * (0.55 + 0.9 * noise(this.X[i * 3] * 30, this.X[i * 3 + 1] * 30, this.X[i * 3 + 2] * 30)); this.ink[i] = Math.max(this.ink[i], w - Math.abs(this.lay(of, 1, i)[0] - 0.5) / g); }
	}
}
const area = q => { let a = 0; for (let t = 0; t < q.I.length; t += 3) { const [i, j, k] = [q.p(q.I[t]), q.p(q.I[t + 1]), q.p(q.I[t + 2])]; a += V.len(V.cross(V.sub(j, i), V.sub(k, i))) / 2; } return a; };

function draw(q) {
	const flat = q.name === 'blade', S = q.field(i => 1 - 0.80 * step(0.78, 0.12, q.C[i * 4 + 1]) - 1.9 * Math.max(q.fold[i], 0) - 1.7 * Math.max(q.form[i], 0) - 0.12 * Math.max(-q.nor(i)[1], 0) - 0.25 * q.dark(i) * (1 - q.bone(i)));
	const made = q.blacks(S, 0.52, { long: 0.030, apart: 0.011 }), all = area(q), B = new Float32Array(q.n), ok = [], bones = [];
	for (let i = 0; i < q.n; i++) { B[i] = q.bone(i); if (S[i] > 0.55) (B[i] > 0.6 ? bones : ok).push(i); }
	q.edge(B, 0.0030);
	// the muscles: bundles of long lines, close where it's hollow, few where it's full
	let lines = 0;
	for (let k = 0; k < all * 300 * ok.length / q.n; k++) {
		const i = ok[Math.floor(rnd() * ok.length)], d = q.way(i); if (V.len(d) < 0.5 || rnd() > 1.35 - S[i] + 0.25) continue;
		const n = q.nor(i), s = V.norm(V.cross(n, d)), many = 1 + Math.floor(rnd() * 3.5), long = 0.05 + 0.13 * rnd() * rnd() + 0.03 * rnd();
		for (let j = 0; j < many; j++) { q.run(V.add(q.p(i), V.add(V.mul(s, j * (0.009 + rnd() * 0.003)), V.mul(d, (rnd() - 0.5) * 0.03))), n, rnd() < 0.5 ? d : V.mul(d, -1), long * (0.6 + 0.6 * rnd()), 0.0017 + 0.0015 * rnd(), { bend: 0.25, shape: lens }); lines++; }
	}
	// the bones: a few cracks that turn as they go, and nicks
	let cracks = 0;
	for (let k = 0; k < all * (flat ? 50 : 34) * bones.length / q.n; k++) {
		const i = bones[Math.floor(rnd() * bones.length)]; let p = q.p(i), n = q.nor(i), d = V.norm(V.cross(n, [rnd() - 0.5, rnd() - 0.5, rnd() - 0.5])), w = 0.0022 + rnd() * 0.0014;
		for (let j = 0; j < 4 && w > 0.0006; j++) { const l = 0.012 + rnd() * 0.022, w2 = w * 0.6, pts = q.run(p, n, d, l, w, { bend: 0.1, shape: t => mix(1, 0.6, t) }); if (pts.length < 2) break; p = pts[pts.length - 1]; const s = V.cross(n, d); d = V.norm(V.add(d, V.mul(s, (rnd() - 0.5) * 2.2))); w = w2; }
		cracks++;
	}
	for (let i = 0; i < q.w * q.h; i++) if (q.own[i] >= 0) { const [u, v] = q.lay(q.along, 2, i); q.paint[i] += (noise(u * 17 + noise(u * 9, v * 4, 0.5), v * 1.5, 0.5) - 0.5) * 0.34; }   // the bundles, some lighter
	q.save(S, { ridge: 1.0 });
	return `strokes ${made}, muscle lines ${lines}, cracks ${cracks}, bone ${(bones.length / q.n).toFixed(2)}`;
}
for (const f of fs.readdirSync(RAW)) {
	const name = f.startsWith(WHO + '_') && f.endsWith('.bin') ? f.slice(WHO.length + 1, -4) : null; if (!name || name === 'eyes' || (ONLY.length && !ONLY.includes(name))) continue;
	start(name.replace(/_.$/, '')); const t = Date.now(), q = new Raw(name), said = draw(q); console.log(`${name} ${q.w}x${q.h} ${said} ${Date.now() - t} ms`);
}
