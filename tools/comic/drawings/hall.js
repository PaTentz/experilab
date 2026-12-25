// Draws the Blade's hall in ink, one big sheet for the floor and one that goes all the way round the wall and over into the roof.
//   node tools/comic/drawings/hall.js [floor] [wall]
// hall_<part>.png = the ink (how far inside a line: over a half is black, so an edge stays sharp however near you are); hall_<part>_tone.png = how light the
// paint is there; hall_strokes.png = the brush strokes light breaks up into at its edge (a tile of STROKE_TILE metres).
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const OUT = process.env.OUT, ONLY = process.argv.slice(2);
const REACH = 0.10;          // metres: how far from a line's edge the sheet still says how far
const FLOOR = 65.0;          // metres across the floor's sheet
const ROUND = 2 * Math.PI * 32, TALL = 33.51;   // metres round the wall; and up it, then on over the roof towards the middle
const clamp = (x, a, b) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let seed = 7; const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const h2 = (x, y) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
let LAP = 0;   // (the wall's: noise comes round to where it began)
function noise(x, y, per = 0) {
	const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, a = fx * fx * (3 - 2 * fx), b = fy * fy * (3 - 2 * fy), w = k => per ? ((k % per) + per) % per : k;
	const p = h2(w(i), j), q = h2(w(i + 1), j), r = h2(w(i), j + 1), s = h2(w(i + 1), j + 1);
	return p + (q - p) * a + (r - p) * b + (p - q - r + s) * a * b;
}
const rn = (x, y, f, g = f) => { const per = LAP ? Math.max(1, Math.round(LAP * f)) : 0; return noise(per ? x / LAP * per : x * f, y * g, per); };   // (f, g: how often a metre, along and up)

function png(file, w, h, grey) {
	const T = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
	const crc = b => { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = T[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
	const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length + 8); o.writeUInt32BE(d.length, 0); b.copy(o, 4); o.writeUInt32BE(crc(b), b.length + 4); return o; };
	const raw = Buffer.alloc((w + 1) * h);
	for (let y = 0; y < h; y++) { const o = y * (w + 1); raw[o] = 1; for (let x = 0; x < w; x++) raw[o + 1 + x] = (grey[y * w + x] - (x ? grey[y * w + x - 1] : 0)) & 255; }
	const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 0;
	fs.writeFileSync(path.join(OUT, file), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 5 })), chunk('IEND', Buffer.alloc(0))]));
}

class Sheet {
	constructor(w, h, wide, laps) { this.w = w; this.h = h; this.m = wide / w; this.laps = laps; this.d = new Float32Array(w * h).fill(-REACH); this.count = 0; }
	// A brush stroke through these places, `wide` = half of how thick it is at each. `out`: paint laid over the black instead.
	stroke(P, W, out = false) {
		this.count++;
		for (let i = 0; i + 1 < P.length; i++) {
			const [ax, ay] = P[i], [bx, by] = P[i + 1], wa = W[i], wb = W[i + 1], r = Math.max(wa, wb) + REACH, dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy + 1e-9, m = this.m;
			const x0 = Math.floor((Math.min(ax, bx) - r) / m), x1 = Math.ceil((Math.max(ax, bx) + r) / m), y0 = Math.max(0, Math.floor((Math.min(ay, by) - r) / m)), y1 = Math.min(this.h - 1, Math.ceil((Math.max(ay, by) + r) / m));
			for (let y = y0; y <= y1; y++) for (let x = x0; x <= x1; x++) {
				let xx = x; if (this.laps) xx = ((x % this.w) + this.w) % this.w; else if (x < 0 || x >= this.w) continue;
				const px = (x + 0.5) * m - ax, py = (y + 0.5) * m - ay, t = clamp((px * dx + py * dy) / l2, 0, 1), v = wa + (wb - wa) * t - Math.hypot(px - dx * t, py - dy * t), k = y * this.w + xx;
				if (out) { if (-v < this.d[k]) this.d[k] = -v; } else if (v > this.d[k]) this.d[k] = v;
			}
		}
	}
	// A stroke that runs out: thick where it starts, bent a little.
	flick(x, y, way, long, wide, o = {}) {
		const n = Math.max(3, Math.ceil(long / 0.25)), bend = (o.bend ?? 0.25) * (rnd() - 0.5) * 2, P = [], W = [];
		for (let i = 0; i <= n; i++) { const t = i / n, a = way + bend * t; P.push([x, y]); W.push(Math.max(0, wide * Math.pow(1 - t, o.shape ?? 0.75))); x += Math.cos(a) * long / n; y += Math.sin(a) * long / n; }
		this.stroke(P, W, o.out);
	}
	// A crack: wanders on, thins out, splits.
	crack(x, y, way, long, wide, o = {}) {
		const P = [[x, y]], W = [wide], to = way; let gone = 0;
		while (gone < long) {
			const s = (o.step ?? 0.30) * (0.4 + 1.2 * rnd()); way = mix(way, to, 0.45) + (rnd() - 0.5) * (o.jag ?? 1.5); x += Math.cos(way) * s; y += Math.sin(way) * s; gone += s;
			if (o.keep && !o.keep(x, y)) break;
			P.push([x, y]); W.push(Math.max(0.003, wide * Math.pow(Math.max(0, 1 - gone / long), 0.7) * (0.65 + 0.7 * rnd())));
			if ((o.deep ?? 0) < 2 && rnd() < (o.split ?? 0.13)) this.crack(x, y, way + (rnd() < 0.5 ? 1 : -1) * (0.5 + rnd() * 0.7), (long - gone) * (0.3 + rnd() * 0.4), W[W.length - 1] * 0.7, { ...o, deep: (o.deep ?? 0) + 1 });
		}
		this.stroke(P, W);
	}
	// Black where f(x, y) > 0 (f in metres, about), worked out on every second spot.
	black(f) {
		const s = 2, w = Math.ceil(this.w / s) + 1, h = Math.ceil(this.h / s) + 1, a = new Float32Array(w * h), m = this.m * s;
		for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) a[y * w + x] = f(x * m, y * m);
		for (let y = 0; y < this.h; y++) for (let x = 0; x < this.w; x++) {
			const u = (x + 0.5) / s, v = (y + 0.5) / s, i = Math.floor(u), j = Math.floor(v), k = j * w + i, fu = u - i, fv = v - j;
			const p = a[k], q = a[k + 1], r = a[k + w], t = a[k + w + 1], gx = ((q - p) * (1 - fv) + (t - r) * fv) / m, gy = ((r - p) * (1 - fu) + (t - q) * fu) / m;
			const d = (p + (q - p) * fu + (r - p) * fv + (p - q - r + t) * fu * fv) / Math.max(1, Math.hypot(gx, gy)), o = y * this.w + x;
			if (d > this.d[o]) this.d[o] = d;
		}
	}
	save(name) { const g = Buffer.alloc(this.w * this.h); let n = 0; for (let i = 0; i < g.length; i++) { g[i] = clamp(Math.round(127.5 + this.d[i] / REACH * 127.5), 0, 255); n += this.d[i] > 0; } png(name + '.png', this.w, this.h, g); return `${this.count} strokes, ${(100 * n / g.length).toFixed(1)}% black`; }
}
function tone(name, w, h, wide, f) { const g = Buffer.alloc(w * h), m = wide / w; for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) g[y * w + x] = clamp(Math.round(f((x + 0.5) * m, (y + 0.5) * m) * 255), 0, 255); png(name + (name.endsWith('strokes') ? '' : '_tone') + '.png', w, h, g); }

// ---------------------------------------------------------------- how light ends: brush strokes, a tile
const N = 512; let tile = null;
function strokes() {
	if (tile) return tile; const was = seed; seed = 7; const f = tile = new Float32Array(N * N);
	for (let k = 0; k < 520; k++) {
		const cx = rnd() * N, cy = rnd() * N, l = 60 + rnd() * 150, w = 3 + rnd() * 7, v = rnd();
		for (let y = -l; y <= l; y++) { const t = y / l, ww = w * Math.pow(1 - t * t, 0.6); for (let x = -Math.ceil(ww); x <= Math.ceil(ww); x++) { const a = clamp(ww - Math.abs(x), 0, 1), i = (((Math.round(cy + y) % N) + N) % N) * N + (((Math.round(cx + x + 5 * Math.sin(t * 2 + k)) % N) + N) % N); f[i] = mix(f[i], v, a * 0.85); } }
	}
	seed = was; return tile;
}
const brushed = (x, y) => { const f = strokes(), i = Math.floor(x), j = Math.floor(y), u = x - i, v = y - j, at = (a, b) => f[((b % N) + N) % N * N + ((a % N) + N) % N]; return mix(mix(at(i, j), at(i + 1, j), u), mix(at(i, j + 1), at(i + 1, j + 1), u), v); };

// ---------------------------------------------------------------- the floor: big worn slabs, as they already lie there (rows of 3 m, each shifted by half)
const DO = { strokes: () => { png('hall_strokes.png', N, N, Buffer.from(strokes().map(v => Math.round(v * 255)))); return 'tile'; } };
DO.floor = () => {
	const q = new Sheet(4096, 4096, FLOOR, false), C = FLOOR / 2, ROW = 3.0, LONG = ROW / 0.62, R = 32.0;
	const bent = (x, z) => [x + (rn(x, z, 0.6) - 0.5) * 0.30 + (rn(x + 40, z, 2.6) - 0.5) * 0.07, z + (rn(x, z + 70, 0.6) - 0.5) * 0.30 + (rn(x, z + 20, 2.6) - 0.5) * 0.07];
	const joint = (x0, z0, x1, z1) => {   // (thick and thin, as a brush leaves it)
		const n = Math.ceil(Math.hypot(x1 - x0, z1 - z0) / 0.12), P = [], W = [];
		for (let i = 0; i <= n; i++) { const x = mix(x0, x1, i / n), z = mix(z0, z1, i / n), p = bent(x, z), k = rn(x + 9, z, 0.55), s = rn(x, z + 33, 1.7); P.push([p[0] + C, p[1] + C]); W.push(0.017 + 0.020 * s + 0.055 * Math.pow(step(0.55, 0.95, k), 1.5)); }
		q.stroke(P, W);
	};
	const slabs = [];
	for (let row = -11; row <= 10; row++) {
		const shift = (((row % 2) + 2) % 2) * 0.5;
		joint(-R, row * ROW, R, row * ROW);
		for (let col = -8; col <= 8; col++) { const x = (col - shift) * LONG; joint(x, row * ROW, x, (row + 1) * ROW); slabs.push([x, row * ROW, row, col]); }
	}
	for (const [x, z] of slabs) {
		const mx = x + LONG / 2, mz = z + ROW / 2; if (Math.hypot(mx, mz) > R + 2) continue;
		const at = (u, v) => { const p = bent(x + u * LONG, z + v * ROW); return [p[0] + C, p[1] + C]; };
		if (rnd() < 0.30) {   // it lies lower than the next one: a black side, brushed out over it
			const sides = rnd() < 0.5 ? [[0, 1]] : [[1, 0]]; if (rnd() < 0.45) sides.push(sides[0][0] ? [0, 1] : [1, 0]);
			const deep = 0.05 + rnd() * 0.09;
			for (const [along, up] of sides) {
				const n = 30, P = [], W = []; for (let i = 0; i <= n; i++) { const t = i / n; P.push(along ? at(t, 0.02) : at(0.012, t)); W.push(deep * (0.4 + 0.9 * rn(P[i][0], P[i][1], 1.3)) * step(0, 0.08, t) * step(1, 0.85, t)); } q.stroke(P, W);
				const L = along ? LONG : ROW; for (let s = 0.1; s < L - 0.1; s += 0.06 + rnd() * 0.10) { const p = along ? at(s / L, 0.02) : at(0.012, s / L), big = rn(p[0], p[1], 0.9); q.flick(p[0], p[1], (along ? Math.PI / 2 : 0) + 0.35 + (rnd() - 0.5) * 0.3, 0.10 + 0.95 * rnd() * rnd() * big + deep, 0.024 + 0.022 * rnd()); }
			}
		}
		if (rnd() < 0.42) {   // cracked, from one of its sides
			const s = Math.floor(rnd() * 4), t = 0.15 + rnd() * 0.7, p = s === 0 ? at(t, 0) : s === 1 ? at(1, t) : s === 2 ? at(t, 1) : at(0, t), way = [Math.PI / 2, Math.PI, -Math.PI / 2, 0][s] + (rnd() - 0.5) * 1.2;
			q.crack(p[0], p[1], way, 1.2 + rnd() * 3.6, 0.030 + rnd() * 0.026);
		}
		for (const [u, v] of [[0, 0], [1, 0], [0, 1], [1, 1]]) if (rnd() < 0.22) { const p = at(u + (u ? -0.02 : 0.02), v + (v ? -0.03 : 0.03)), a = Math.atan2(v ? -1 : 1, u ? -1 : 1); const l = 0.15 + rnd() * 0.35, b = a + (rnd() - 0.5) * 0.5; for (let k = 0; k < 5; k++) { const t = k / 4, r = 0.03 + 0.02 * rnd(); q.stroke([[p[0] + Math.cos(b - 0.75) * l * (1 - t) * 0.9, p[1] + Math.sin(b - 0.75) * l * (1 - t) * 0.9], [p[0] + Math.cos(b + 0.75) * l * (1 - t), p[1] + Math.sin(b + 0.75) * l * (1 - t)]], [r, r]); } }   // a corner gone
		if (rnd() < 0.34) {   // a few strokes side by side, off one of its edges
			const u = 0.1 + rnd() * 0.6, v = rnd() < 0.5 ? 0.03 : 0.97, n = 5 + Math.floor(rnd() * 8), way = (v < 0.5 ? 1 : -1) * (1.15 + rnd() * 0.25), l = 0.35 + rnd() * 0.65;
			for (let k = 0; k < n; k++) { const p = at(u + k * (0.020 + rnd() * 0.008), v); q.flick(p[0], p[1], way, l * (0.45 + 0.55 * Math.sin(Math.PI * (k + 0.7) / n)) * (0.8 + rnd() * 0.4), 0.021, { bend: 0.12 }); }
		}
		for (let k = 0; k < 5; k++) if (rnd() < 0.5) { const p = at(0.1 + rnd() * 0.8, 0.1 + rnd() * 0.8); q.flick(p[0], p[1], rnd() * 6.28, 0.25 + rnd() * 0.55, 0.014 + rnd() * 0.010, { bend: 0.7 }); }   // chips
	}
	// the wall's foot: black all round, brushed in over the floor
	q.black((x, z) => { const dx = x - C, dz = z - C, r = Math.hypot(dx, dz), a = Math.atan2(dx, dz); return r - 31.55 + 0.9 * (noise(a * 9 + 60, 3) - 0.35); });
	for (let a = 0; a < 6.2832; a += (0.06 + rnd() * 0.16) / 31) { const big = noise(a * 5 + 30, 8), r = 31.8 - 0.6 * noise(a * 9 + 60, 3); q.flick(C + Math.sin(a) * r, C + Math.cos(a) * r, Math.atan2(-Math.cos(a), -Math.sin(a)) + 0.25, 0.3 + 3.4 * rnd() * rnd() * big, 0.035 + rnd() * 0.05); }
	const slab = (x, z) => { const b = bent(x, z), wx = 2 * x - b[0], wz = 2 * z - b[1], row = Math.floor(wz / ROW), col = Math.floor(wx / LONG + (((row % 2) + 2) % 2) * 0.5); return [h2(row * 7 + 3, col * 13 + 5), h2(row * 5 + 11, col * 3 + 17) * Math.PI]; };
	const turned = (x, z, a) => [x * Math.cos(a) + z * Math.sin(a), z * Math.cos(a) - x * Math.sin(a)];   // (every slab was worked, and is brushed, its own way: never one grain over the whole floor, that's wood)
	tone('hall_floor', 2048, 2048, FLOOR, (x, z) => {
		x -= C; z -= C; const [own, a] = slab(x, z), t = turned(x, z, a + 0.6);
		return clamp((own < 0.30 ? 0.20 : own < 0.80 ? 0.52 : 0.74) + (brushed(t[0] * N / 6.5 + own * 250, t[1] * N / 5.0 + own * 90) - 0.5) * 0.46 + (rn(x, z, 0.16) - 0.5) * 0.16, 0, 1);
	});
	tone('hall_floor_strokes', 2048, 2048, FLOOR, (x, z) => { x -= C; z -= C; const [own, a] = slab(x, z), t = turned(x, z, a); return brushed(t[0] * N / 9 + own * 300, t[1] * N / 4.2 + own * 170); });
	return q.save('hall_floor');
};

// ---------------------------------------------------------------- the wall: rock cut in tall faces, black pouring down it from the roof
DO.wall = () => {
	const q = new Sheet(12288, 2048, ROUND, true), COLS = 50, CW = ROUND / COLS, CH = 9.0, SQ = 0.36; LAP = ROUND;
	const seeds = (i, j) => { const c = ((i % COLS) + COLS) % COLS; return [(i + 0.5 + (h2(c * 3 + 1, j * 5 + 2) - 0.5) * 0.85) * CW, (j + 0.5 + (h2(c * 7 + 4, j * 3 + 9) - 0.5) * 0.9) * CH]; };
	const near = (x, y) => {   // the face it's in, the next one, and how much farther that one is
		const X = x + (rn(x, y, 0.22, 0.12) - 0.5) * 1.5 + (rn(x, y + 50, 0.9, 0.6) - 0.5) * 0.50, Y = y + (rn(x, y + 90, 0.3) - 0.5) * 1.6 + (rn(x, y + 20, 1.4) - 0.5) * 0.30, i0 = Math.floor(X / CW), j0 = Math.floor(Y / CH);
		let a = 1e9, b = 1e9, ia = 0, ja = 0;
		for (let j = j0 - 1; j <= j0 + 1; j++) for (let i = i0 - 2; i <= i0 + 2; i++) { const s = seeds(i, j), d = Math.hypot(X - s[0], (Y - s[1]) * SQ); if (d < a) { b = a; a = d; ia = i; ja = j; } else if (d < b) b = d; }
		return [((ia % COLS) + COLS) % COLS, ja, (b - a) * 0.5];
	};
	const own = (i, j) => h2(i * 11 + 3, j * 17 + 8), isBlack = (i, j) => own(i, j) < 0.24 && seeds(i, j)[1] > 13.0;   // (only high up, one with the black of the roof: lower down it looks like a way out)
	q.black((x, y) => {
		if (y > 25) return -1;
		const [i, j, e] = near(x, y), thick = 0.014 + 0.115 * Math.pow(step(0.40, 0.95, rn(x + 5, y, 0.45, 0.30)), 1.4) + 0.02 * rn(x, y, 2.2) - 0.05 * step(0.30, 0.16, rn(x + 77, y, 0.5, 0.25));
		let v = thick - e; if (isBlack(i, j)) v = Math.max(v, e - 0.16 - 0.55 * Math.pow(rn(x, y, 5.5, 0.30), 2));
		return v;
	});
	for (let i = 0; i < COLS; i++) for (let j = 0; j < 3; j++) {   // each face: strokes from its right and lower edge back over it
		const s = seeds(i, j), k0 = own(i, j); if (isBlack(i, j)) continue;
		if (k0 < 0.72) for (let a = -0.9; a < 1.15; a += 0.035 + rnd() * 0.04) {
			let x = s[0], y = s[1]; const cx = Math.cos(a) * 0.09, cy = -Math.sin(a) * 0.09 / SQ; const mine = near(x, y); let n = 0;
			while (n++ < 90) { const h = near(x + cx, y + cy); if (h[0] !== mine[0] || h[1] !== mine[1]) break; x += cx; y += cy; }
			const big = rn(x, y, 0.35, 0.25); if (big > 0.38) q.flick(x, y, Math.PI * (0.62 + 0.18 * rnd()), 0.25 + 2.4 * rnd() * rnd() * big, 0.030 + 0.034 * rnd(), { bend: 0.12 });
		}
		if (k0 > 0.45) {   // marks of the tools that cut it: a row of strokes straight down
			const n = 7 + Math.floor(rnd() * 11), x = s[0] + (rnd() - 0.7) * 1.6, y = s[1] + 1 + rnd() * 2, l = 0.9 + rnd() * 1.6;
			for (let k = 0; k < n; k++) q.flick(x + k * (0.13 + rnd() * 0.05), y + (rnd() - 0.5) * 0.4 - k * 0.05, -Math.PI / 2 - 0.08, l * (0.4 + 0.6 * Math.sin(Math.PI * (k + 0.6) / n)), 0.028 + rnd() * 0.012, { bend: 0.05 });
		}
	}
	for (let k = 0; k < 44; k++) { const x = (k + rnd() * 0.8) * ROUND / 44, up = rnd() < 0.45; q.crack(x, up ? 0.3 : 12 + rnd() * 7, up ? Math.PI / 2 : -Math.PI / 2, 3.5 + rnd() * 8, 0.06 + rnd() * 0.06, { step: 0.6, jag: 1.3, split: 0.14 }); }
	for (let k = 0; k < 1500; k++) {   // small work, for when you're right at it: long thin strokes (short ones are specks from afar), hair cracks
		const x = rnd() * ROUND, y = 0.5 + rnd() * 16.5, a = -Math.PI / 2 - 0.5 + rn(x, y + 40, 0.12) * 1.0;
		if (rnd() < 0.6) { const n = 2 + Math.floor(rnd() * 4), l = 0.7 + rnd() * 1.3; for (let i = 0; i < n; i++) q.flick(x + i * (0.09 + rnd() * 0.07), y + (rnd() - 0.5) * 0.4, a, l * (0.5 + rnd() * 0.7), 0.016 + rnd() * 0.008, { bend: 0.15 }); }
		else q.crack(x, y, rnd() * 6.28, 0.9 + rnd() * 2.2, 0.018 + rnd() * 0.010, { step: 0.22, jag: 1.7, split: 0.16 });
	}
	// the black from the roof, running down it
	const top = x => 17.2 + 5.0 * (rn(x, 3, 0.055) - 0.5) * 1.6 + 1.6 * (rn(x, 9, 0.35) - 0.5);
	q.black((x, y) => y - top(x));
	for (let x = 0; x < ROUND; x += 0.12 + rnd() * 0.30) { const big = Math.pow(rn(x, 21, 0.20), 1.5); q.flick(x, top(x) + 0.4, -Math.PI / 2 + (rnd() - 0.5) * 0.08, 0.6 + 2.0 * rnd() + 12 * rnd() * rnd() * big, 0.05 + 0.17 * rnd() * (0.4 + big), { bend: 0.04, shape: 0.85 }); }
	for (let k = 0; k < 420; k++) { const x = rnd() * ROUND; if (rn(x, 60, 0.12) > 0.45) q.flick(x, top(x) + 0.2 + rnd() * 1.2, Math.PI / 2 + (rnd() - 0.5) * 0.06, 0.5 + 2.6 * rnd() * rnd(), 0.018 + rnd() * 0.03, { out: true, bend: 0.04 }); }   // (the brush ran dry: paint shows through it)
	for (let k = 0; k < 260; k++) { const x = rnd() * ROUND; if (rn(x, 77, 0.08) > 0.5) q.flick(x, 23.6 + rnd() * 5, Math.PI / 2 + (rnd() - 0.5) * 0.5, 0.5 + 2.8 * rnd() * rnd(), 0.020 + rnd() * 0.035, { out: true }); }       // edges of rock in the dark of the roof
	// its foot
	const foot = x => 0.10 + 1.3 * Math.pow(rn(x, 5, 0.16), 2) + 0.35 * rn(x, 8, 0.9);
	q.black((x, y) => foot(x) - y);
	for (let x = 0; x < ROUND; x += 0.08 + rnd() * 0.20) { const big = rn(x, 31, 0.22); q.flick(x, foot(x) - 0.1, Math.PI / 2 + (rnd() - 0.5) * 0.35, 0.2 + 3.2 * rnd() * rnd() * big, 0.035 + rnd() * 0.06, { bend: 0.15 }); }
	tone('hall_wall', 6144, 1024, ROUND, (x, y) => {
		if (y > 26) return 0.5; const [i, j, e] = near(x, y), k = h2(i * 5 + 2, j * 9 + 1);
		return clamp((k < 0.35 ? 0.24 : k < 0.82 ? 0.52 : 0.74) + (brushed(x / ROUND * 23 * N + k * 300, y * N / 11 + k * 140) - 0.5) * 0.44 + (rn(x, y, 0.4, 0.14) - 0.5) * 0.22, 0, 1);
	});
	return q.save('hall_wall');
};

for (const k of ONLY.length ? ONLY : Object.keys(DO)) { const t = Date.now(); seed = 7; LAP = 0; console.log(k, DO[k](), ((Date.now() - t) / 1000).toFixed(1) + ' s'); }
