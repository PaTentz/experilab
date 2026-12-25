// The Blade's hall as in its painted pixel version (tools/painted: what stands where, how big, which colours, taken
// over number by number), but as a comic: every shape drawn again with a pen, solid black where no light gets, flat paint.
//   node tools/comic/drawings/arena.js [wall] [floor] [brick]
// arena_<part>.png = the ink (how far inside a line; over a half is black). arena_<part>_paint.png = the paint: its colour, and in alpha how light it is there.
// Lengths are in the pixels of those pictures: 12 to a metre.
const path = require('path'), fs = require('fs'), zlib = require('zlib');
const ONLY = process.argv.slice(2), K = 5.12, REACH = 1.2;   // K: dots of the sheet to one of those pixels. REACH: how far from a line's edge the sheet still says how far
const clamp = (x, a = 0, b = 1) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t); };
const hash = (x, y, k = 0) => { const h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };   // (theirs: the same stones come out broken)
let seed = 7; const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const h2 = (x, y) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
function noise(x, y, px = 0, py = 0) {
	const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, a = fx * fx * (3 - 2 * fx), b = fy * fy * (3 - 2 * fy), w = (k, p) => p ? ((k % p) + p) % p : k;
	const p = h2(w(i, px), w(j, py)), q = h2(w(i + 1, px), w(j, py)), r = h2(w(i, px), w(j + 1, py)), s = h2(w(i + 1, px), w(j + 1, py)); return p + (q - p) * a + (r - p) * b + (p - q - r + s) * a * b;
}
const PAINT = { stone: [66, 76, 97], floor: [95, 91, 112], hide: [104, 122, 143], steel: [80, 118, 130], brass: [150, 100, 40], blood: [74, 12, 17], cord: [38, 34, 45] }, NAMES = Object.keys(PAINT), ID = Object.fromEntries(NAMES.map((n, i) => [n, i]));

class Carving {
	constructor(W, H, o = {}) {
		this.W = W; this.H = H; this.o = o; this.w = Math.round(W * K); this.h = Math.round(H * K); const n = this.w * this.h;
		this.z = new Float32Array(n); this.l = new Float32Array(n); this.m = new Uint8Array(n); this.id = new Uint16Array(n); this.ink = new Float32Array(n).fill(-REACH);
		this.ids = [{ group: 0, line: 0 }]; this.late = []; this.map = p => p; this.sun = o.sun; this.count = 0;
	}
	new(group, line = 0.55) { this.ids.push({ group, line }); return this.ids.length - 1; }
	n(x, y, f, g = f) { const o = this.o; return noise(x * (o.x ? Math.max(1, Math.round(this.W * f)) / this.W : f), y * (o.y ? Math.max(1, Math.round(this.H * g)) / this.H : g), o.x ? Math.max(1, Math.round(this.W * f)) : 0, o.y ? Math.max(1, Math.round(this.H * g)) : 0); }
	each(x0, x1, y0, y1, f) {
		const { w, h, o } = this; let a = Math.floor((x0 + 0.5) * K), b = Math.ceil((x1 + 0.5) * K), c = Math.floor((y0 + 0.5) * K), d = Math.ceil((y1 + 0.5) * K); if (!o.x) { a = Math.max(a, 0); b = Math.min(b, w); } if (!o.y) { c = Math.max(c, 0); d = Math.min(d, h); }
		for (let y = c; y < d; y++) { const Y = (o.y ? ((y % h) + h) % h : y) * w; for (let x = a; x < b; x++) f(Y + (o.x ? ((x % w) + w) % w : x), (x + 0.5) / K - 0.5, (y + 0.5) / K - 0.5); }
	}
	set(k, z, m, l, id) { this.z[k] = z; this.m[k] = ID[m]; this.l[k] = l; if (this.id[k] !== id) { this.id[k] = id; this.ink[k] = -REACH; } }
	over(k, z, m, l, id) { if (z > this.z[k]) this.set(k, z, m, l, id); }
	limb(a, b, ra, rb, ground, m, l = 0, id) {
		[a, b] = [this.map(a), this.map(b)]; const r = Math.max(ra, rb), d = [b[0] - a[0], b[1] - a[1]], n = d[0] * d[0] + d[1] * d[1] || 1e-6;
		this.each(Math.min(a[0], b[0]) - r, Math.max(a[0], b[0]) + r, Math.min(a[1], b[1]) - r, Math.max(a[1], b[1]) + r, (k, x, y) => { const t = clamp(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / n), rr = mix(ra, rb, t), q = Math.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t) / rr; if (q < 1) this.over(k, ground + rr * Math.sqrt(1 - q * q), m, l, id); });
	}
	egg(cx, cy, rx, ry, ground, m, flat = 1, l = 0, id) { [cx, cy] = this.map([cx, cy]); this.each(cx - rx, cx + rx, cy - ry, cy + ry, (k, x, y) => { const q = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; if (q < 1) this.over(k, ground + Math.min(rx, ry) * Math.sqrt(1 - q) * flat, m, l, id); }); }
	// ---- the pen. W = half of how thick it is at each place. o.out: paint over the black. o.on: only on this thing. o.as: paint of this kind, no ink
	stroke(P, W, o = {}) {
		this.count++; if (!o.raw) P = P.map(this.map); const on = o.on, as = o.as === undefined ? -1 : ID[o.as], R = as >= 0 ? 0 : REACH;
		for (let i = 0; i + 1 < P.length; i++) {
			const [ax, ay] = P[i], [bx, by] = P[i + 1], wa = W[i], wb = W[i + 1], r = Math.max(wa, wb) + R, dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy + 1e-9;
			this.each(Math.min(ax, bx) - r, Math.max(ax, bx) + r, Math.min(ay, by) - r, Math.max(ay, by) + r, (k, x, y) => {
				if (on !== undefined && this.id[k] !== on) return; const t = clamp(((x - ax) * dx + (y - ay) * dy) / l2), v = wa + (wb - wa) * t - Math.hypot(x - ax - dx * t, y - ay - dy * t);
				if (as >= 0) { if (v > 0) { this.m[k] = as; this.l[k] = o.l ?? 0; } } else if (o.out) { if (-v < this.ink[k]) this.ink[k] = -v; if (v > 0) { this.m[k] = ID[o.out]; this.l[k] = o.l ?? 0; } } else if (v > this.ink[k]) this.ink[k] = v;
			});
		}
	}
	// by hand: a line from a to b that isn't quite straight and not everywhere as thick
	hand(a, b, wide, o = {}) { const L = Math.hypot(b[0] - a[0], b[1] - a[1]), n = Math.max(2, Math.ceil(L / (o.fine ?? 5))), P = [], W = [], s = rnd() * 99, nx = -(b[1] - a[1]) / (L || 1), ny = (b[0] - a[0]) / (L || 1); for (let i = 0; i <= n; i++) { const t = i / n, e = (noise(s + t * L * 0.10, 3) - 0.5) * (o.shake ?? 0.7); P.push([mix(a[0], b[0], t) + nx * e, mix(a[1], b[1], t) + ny * e]); W.push(wide * (0.45 + 1.1 * noise(s + t * L * 0.13, 9)) * (o.taper ? Math.pow(Math.sin(Math.PI * mix(0.04, 0.96, t)), 0.6) : 1)); } this.stroke(P, W, o); }
	flick(x, y, way, long, wide, o = {}) { const n = Math.max(3, Math.ceil(long / 3)), bend = (o.bend ?? 0.25) * (rnd() - 0.5) * 2, P = [], W = []; for (let i = 0; i <= n; i++) { const t = i / n, a = way + bend * t; P.push([x, y]); W.push(Math.max(0, wide * Math.pow(1 - t, o.shape ?? 0.75))); x += Math.cos(a) * long / n; y += Math.sin(a) * long / n; } this.stroke(P, W, o); }
	crack(x, y, way, long, wide, o = {}) { const P = [[x, y]], W = [wide], to = way; let gone = 0; while (gone < long) { const s = 3.4 * (0.4 + 1.2 * rnd()); way = mix(way, to, 0.45) + (rnd() - 0.5) * 1.5; x += Math.cos(way) * s; y += Math.sin(way) * s; gone += s; P.push([x, y]); W.push(Math.max(0.05, wide * Math.pow(Math.max(0, 1 - gone / long), 0.7) * (0.65 + 0.7 * rnd()))); if ((o.deep ?? 0) < 2 && rnd() < 0.13) this.crack(x, y, way + (rnd() < 0.5 ? 1 : -1) * (0.5 + rnd() * 0.7), (long - gone) * (0.3 + rnd() * 0.4), W[W.length - 1] * 0.7, { ...o, deep: (o.deep ?? 0) + 1 }); } this.stroke(P, W, o); }
	corner(p, a, b, big) { for (const [q, l] of [[a, 1], [b, 0.6]]) { const d = [q[0] - p[0], q[1] - p[1]], L = Math.hypot(...d) || 1, e = big * l * 2.6; this.stroke([p, [p[0] + d[0] / L * e, p[1] + d[1] / L * e]], [big * 0.34, 0]); } const m = [a[0] + b[0] - 2 * p[0], a[1] + b[1] - 2 * p[1]], L = Math.hypot(...m) || 1; this.stroke([p, [p[0] + m[0] / L * big * 0.9, p[1] + m[1] / L * big * 0.9]], [big * 0.3, 0]); }
	hatch(x, y, way, n, long, o = {}) { const d = [Math.cos(way), Math.sin(way)], s = [-d[1], d[0]]; for (let i = 0; i < n; i++) { const q = i * (1.5 + rnd() * 0.5); this.flick(x + s[0] * q, y + s[1] * q, way + (rnd() - 0.5) * 0.12, long * (0.5 + 0.7 * rnd()), 0.42, { ...o, bend: 0.1 }); } }
	// a cord: black, with its own dull colour down the middle (laid on last, over every shadow)
	cord(a, b, half, l = 0.1) { a = this.map(a); b = this.map(b); this.late.push([a, b, half, l]); }
	Z(x, y) { const { w, h, o } = this; x = o.x ? ((x % w) + w) % w : clamp(x, 0, w - 1); y = o.y ? ((y % h) + h) % h : clamp(y, 0, h - 1); return this.z[y * w + x]; }
	finish(name) {
		const { w, h, o } = this, N = w * h, T0 = Date.now(), wx = x => o.x ? ((x % w) + w) % w : x < 0 || x >= w ? -1 : x, wy = y => o.y ? ((y % h) + h) % h : y < 0 || y >= h ? -1 : y;
		// how much a side looks to the light; what stands between it and the light
		const V = new Float32Array(N), black = new Uint8Array(N), e = Math.round(K * 0.5), sun = o.sun, cast = o.cast, cl = Math.hypot(...cast), js = 0.6;
		for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
			const k = y * w + x, z = this.z[k], gx = (this.Z(x + e, y) - this.Z(x - e, y)) / (2 * e / K), gy = (this.Z(x, y + e) - this.Z(x, y - e)) / (2 * e / K), v = V[k] = (gx * sun[0] + gy * sun[1] + 1.1 * sun[2]) / Math.hypot(gx, gy, 1.1), X = x / K, Y = y / K;
			const across = (X * -cast[1] + Y * cast[0]) / cl, comb = this.o.x ? this.n(X + Y * 0.45, Y, 0.42, 0.02) : noise(across * 0.42, (X * cast[0] + Y * cast[1]) * 0.02), far = o.far * (0.45 + 0.95 * comb);   // (a shadow ends in strokes)
			let dark = false; for (let j = 0.8; j <= far; j += js) if (this.Z(x + Math.round(cast[0] * j * K), y + Math.round(cast[1] * j * K)) > z + j * o.steep + 0.35) { dark = true; break; }
			if (!dark && this.ids[this.id[k]].round) dark = v + this.l[k] * 0.6 + (this.n(X + Y * 0.3, Y, 0.10, 0.85) - 0.5) * 0.55 < 0.13;
			black[k] = dark ? 1 : 0;
		}
		// that black, as how far from its edge
		const D = new Float32Array(N).fill(REACH * K), R = Math.ceil(REACH * K);
		for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = y * w + x; for (const [ax, ay] of [[1, 0], [0, 1]]) { const X = wx(x + ax), Y = wy(y + ay); if (X < 0 || Y < 0 || black[Y * w + X] === black[k]) continue; const cx = x + ax / 2, cy = y + ay / 2; for (let j = -R; j <= R; j++) for (let i = -R; i <= R; i++) { const u = wx(x + i), v = wy(y + j); if (u < 0 || v < 0) continue; const d = Math.hypot(x + i - cx, y + j - cy), q = v * w + u; if (d < D[q]) D[q] = d; } } }
		let S = new Float32Array(N); for (let k = 0; k < N; k++) S[k] = (black[k] ? D[k] : -D[k]) / K;
		for (let p = 0; p < 3; p++) { const b = new Float32Array(N); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = y * w + x, l = wx(x - 1), r = wx(x + 1), u = wy(y - 1), d = wy(y + 1); b[k] = (S[k] * 2 + S[l < 0 ? k : y * w + l] + S[r < 0 ? k : y * w + r] + S[u < 0 ? k : u * w + x] + S[d < 0 ? k : d * w + x]) / 6; } S = b; }
		for (let k = 0; k < N; k++) if (S[k] > this.ink[k]) this.ink[k] = S[k];
		// a line round everything
		for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { const k = y * w + x; for (const [ax, ay] of [[1, 0], [0, 1]]) {
			const X = wx(x + ax), Y = wy(y + ay); if (X < 0 || Y < 0) continue; const q = Y * w + X, a = this.id[k], b = this.id[q]; if (a === b) continue; const A = this.ids[a], B = this.ids[b]; if (A.group === B.group && Math.abs(this.z[k] - this.z[q]) < 0.7) continue;
			const half = Math.max(A.line, B.line) * (A.group === B.group ? 0.6 : 1) * (0.55 + 0.9 * this.n(x / K, y / K, 0.11)); if (half <= 0) continue; const r = Math.ceil((half + REACH) * K), cx = x + ax / 2, cy = y + ay / 2;
			for (let j = -r; j <= r; j++) for (let i = -r; i <= r; i++) { const u = wx(x + i), v = wy(y + j); if (u < 0 || v < 0) continue; const d = half - Math.hypot(x + i - cx, y + j - cy) / K, m = v * w + u; if (d > this.ink[m]) this.ink[m] = d; } } }
		for (const [a, b, half, l] of this.late) { this.hand(a, b, half * 1.05, { raw: true, shake: 0.5 }); this.hand(a, b, half * 0.42, { raw: true, shake: 0.4, out: 'cord', l }); }
		o.last?.(this);
		const g = Buffer.alloc(N); let n = 0; for (let k = 0; k < N; k++) { g[k] = clamp(Math.round(127.5 + this.ink[k] / REACH * 127.5), 0, 255); n += this.ink[k] > 0; }
		png('arena_' + name + '.png', w, h, g, 1);
		const pw = w >> 1, ph = h >> 1, c = Buffer.alloc(pw * ph * 4);
		for (let y = 0; y < ph; y++) for (let x = 0; x < pw; x++) {
			const k = y * 2 * w + x * 2, X = x * 2 / K, Y = y * 2 / K, m = this.m[k], C = PAINT[NAMES[m]], rr = o.polar ? Math.hypot(X - 384, Y - 384) : 0, aa = o.polar ? Math.atan2(X - 384, Y - 384) * (30 + 40 * Math.round(rr / 80)) : 0, brush = o.polar ? noise(aa * 0.12, rr * 0.42) * 0.6 + noise(aa * 0.4, rr * 1.3) * 0.4 - 0.5 : this.n(X + Y * 0.2, Y, 0.035, 0.42) * 0.6 + this.n(X, Y, 0.12, 1.3) * 0.4 - 0.5, i = (y * pw + x) * 4;
			const flat = NAMES[m] === 'stone' || NAMES[m] === 'floor', t = 0.5 + (V[k] - o.sun[2] / 1) * (flat ? 0.35 : 0.75) + this.l[k] * 1.25 + brush * (flat ? 0.42 : 0.22);
			for (let q = 0; q < 3; q++) { let sum = 0; for (const [a, b] of [[0, 0], [1, 0], [0, 1], [1, 1], [-1, 0], [0, -1], [2, 1], [1, 2]]) { const u = o.x ? (x * 2 + a + w) % w : clamp(x * 2 + a, 0, w - 1), v = o.y ? (y * 2 + b + h) % h : clamp(y * 2 + b, 0, h - 1); sum += PAINT[NAMES[this.m[v * w + u]]][q]; } c[i + q] = Math.round(sum / 8); }   // (soft at its edge: no steps)
			c[i + 3] = clamp(Math.round(t * 255), 1, 255);
		}
		png('arena_' + name + '_paint.png', pw, ph, c, 4);
		console.log(name, w + 'x' + h, 'strokes', this.count, 'black', (n / N * 100).toFixed(0) + '%', Date.now() - T0, 'ms');
	}
}
function png(file, w, h, data, n) {
	const raw = Buffer.alloc((w * n + 1) * h); for (let y = 0; y < h; y++) { const o = y * (w * n + 1); raw[o] = 1; for (let x = 0; x < w * n; x++) raw[o + 1 + x] = (data[y * w * n + x] - (x >= n ? data[y * w * n + x - n] : 0)) & 255; }
	const chunk = (t, d) => { const b = Buffer.alloc(12 + d.length); b.writeUInt32BE(d.length, 0); b.write(t, 4, 'latin1'); d.copy(b, 8); b.writeUInt32BE(zlib.crc32(b.subarray(4, 8 + d.length)), 8 + d.length); return b; };
	const head = Buffer.alloc(13); head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = n === 1 ? 0 : 6;
	fs.writeFileSync(path.join(process.env.OUT, file), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 5 })), chunk('IEND', Buffer.alloc(0))]));
}

// ------------------------------------------------------------------ what's on it (sizes and places: theirs)
const round = (B, group, line = 0.5) => { const i = B.new(group, line); B.ids[i].round = true; return i; };
function sword(B, x, y0, y1, half, z, g, big) {
	const id = B.new(g, big ? 0.95 : 0.5), wide = y => { const t = (y - y0) / (y1 - y0); return t < 0.86 ? half * (1 - 0.18 * t) : half * 0.85 * (1 - (t - 0.86) / 0.14); };
	B.each(x - half, x + half, y0, y1, (k, ux, uy) => { const d = ux - x, w = wide(uy), q = Math.abs(d) / (w + 0.01); if (q <= 1) B.over(k, z + (1 - q) * half * 0.55, 'steel', d < 0 ? 0.10 : -0.16, id); });
	B.hand([x, y0 + 2], [x, y1 - 4], big ? 0.55 : 0.3, { on: id, shake: 0.4 });
	for (const s of [-1, 1]) for (let k = 0; k < (big ? 5 : 2); k++) { const y = mix(y0 + 6, y1 - 26, (k + rnd() * 0.8) / (big ? 5 : 2)); B.crack(x + s * half * (0.25 + 0.4 * rnd()), y, 1.57 + (rnd() - 0.5) * 0.4, big ? 13 + rnd() * 12 : 14, big ? 0.6 : 0.36, { on: id, deep: big ? 0 : 2 }); }
	for (let y = y0 + 6; y < y1 - 16; y += 7 + Math.floor(hash(y, x) * 14)) { const s = hash(y, x, 2) > 0.5 ? 1 : -1, w = wide(y), n = half * (0.16 + 0.2 * rnd()); B.stroke([[x + s * (w + 0.4), y], [x + s * (w - n), y + 1]], [big ? 1.3 : 0.7, 0], { on: id }); }
	if (big) for (let y = y0 + 3; y < y1 - 14; y += 2.2 + rnd() * 2) B.flick(x + wide(y), y, Math.PI - 0.35, half * (0.35 + 0.55 * rnd()), 0.6, { on: id, bend: 0.1 });   // (its far side: strokes in from the edge)
}
function hilt(B, x, y, half, z, g) {
	const a = round(B, g, 0.8), b = round(B, g, 0.8); B.limb([x - half * 1.7, y + 3], [x, y], 1.6, 2.6, z, 'brass', 0.1, a); B.limb([x + half * 1.7, y + 3], [x, y], 1.6, 2.6, z, 'brass', 0, a);
	B.limb([x, y - 1], [x, y - 20], 2.1, 1.9, z + 1, 'cord', 0.25, b); for (let k = 3; k < 20; k += 3) B.hand([x - 2.4, y - k + 0.6], [x + 2.4, y - k - 0.6], 0.42, { on: b }); B.egg(x, y - 22, 3.4, 3.4, z + 1, 'brass', 1, 0.08, round(B, g, 0.8));
}
function seam(B, P, gap, wide) { for (let i = 0; i + 1 < P.length; i++) { const [a, b] = [P[i], P[i + 1]], L = Math.hypot(b[0] - a[0], b[1] - a[1]); B.hand(a, b, 0.38, { shake: 0.8 }); for (let d = gap * 0.5, k = 0; d < L; d += gap, k++) { const x = mix(a[0], b[0], d / L), y = mix(a[1], b[1], d / L), s = k % 2 ? 0.5 : -0.5; B.hand([x - wide, y - wide * s], [x + wide, y + wide * s], 0.42, { shake: 0.3 }); } } }
// the Blade as a saint: sewn shut from crown to groin, one arm a blade
function saint(B, x, y, z, empty) {
	const p = (dx, dy) => [x + dx, y + dy], H = 'hide', g = B.ids.length + 5000, id = () => round(B, g, 0.62);
	for (const s of [-1, 1]) { const i = id(); B.limb(p(s * 4, 74), p(s * 6, 98), 4.6, 3.4, z, H, 0, i); const an = empty ? 2.4 : 5, to = empty ? 3 : 6.5; B.limb(p(s * 6, 98), p(s * an, 122), 3.3, 2.2, z, H, 0, i); B.limb(p(s * an, 122), p(s * to, 128), 2.3, 2.6, z, H, 0, i); if (!empty) { B.hand(p(s * 6 - 2, 97), p(s * 6 + 2, 98.5), 0.4, { on: i }); } }
	const body = id(); B.egg(...p(0, 70), 8, 6.5, z, H, 1.1, 0, body); B.egg(...p(0, 58), 5.8, 10, z, H, 1, 0, body); const chest = id(); B.egg(...p(0, 42), 10.5, 14, z, H, 0.8, 0, chest);
	for (const s of [-1, 1]) for (let r = -1; r <= 3; r++) { const y0 = 42 + r * 4 - 1; B.stroke([p(s * 1.8, y0 + 1.6), p(s * 5, y0 + 0.6), p(s * (9.2 - Math.abs(r - 0.5) * 0.7), y0 - 2.4)], [0.25, 0.62, 0.1], { on: chest }); }
	const sh = id(); B.limb(p(-10, 32), p(10, 32), 4.2, 4.2, z, H, 0, sh); B.limb(p(0, 24), p(0, 31), 2.6, 3, z, H, 0, sh); for (const s of [-1, 1]) B.stroke([p(s * 2, 33), p(s * 6, 31.4), p(s * 10, 32)], [0.2, 0.5, 0], { on: sh });
	B.egg(...p(0, 13), 6.6, 10.5, z + 1.5, H, 1.05, 0.08, id());
	if (empty) for (const s of [-1, 1]) { const i = id(); B.limb(p(s * 11.5, 33), p(s * 13.5, 12), 3, 2.6, z, H, 0, i); B.limb(p(s * 13.5, 12), p(s * 10, -12), 2.5, 1.8, z, H, 0, i); B.limb(p(s * 10, -12), p(s * 9, -17), 1.9, 1.2, z, H, 0, i); }
	else {
		const a = id(), b = id(); B.limb(p(-12, 33), p(-15, 54), 3.2, 2.7, z, H, 0, a); B.limb(p(-15, 54), p(-13, 74), 2.6, 2, z, H, 0, a); for (const f of [-2, 0, 2]) B.limb(p(-13 + f * 0.6, 75), p(-13 + f, 82), 1.1, 0.9, z, H, 0, a);
		B.limb(p(12, 33), p(16, 52), 3.2, 3, z, H, 0, b); sword(B, x + 17, y + 50, y + 126, 4.4, z + 1.5, g, false); for (let k = 0; k < 4; k++) B.hand(p(12.6, 50 + k * 3), p(21, 54.5 + k * 3), 0.5); }
}
// a skin with nobody in it, hung by its feet: opened down the front, laced across
function skin(B, x, y, z) {
	B.map = p => [x + p[0] - 30, y + 148 - p[1]]; saint(B, 30, 20, z, true); B.map = p => p; const was = B.ids.length;
	const P = [], W = [], w = k => 3.6 * Math.sin(Math.PI * clamp((k + 2) / 47)); for (let k = 0; k <= 44; k += 2) { P.push([x, y + 62 + k]); W.push(w(k)); } B.stroke(P, W, { as: 'blood', l: 0 }); B.stroke(P.slice(2, -2), W.slice(2, -2).map(v => Math.max(0.2, v - 1.5)));
	for (let k = 2; k < 44; k += 6) B.hand([x - w(k) - 3, y + 61 + k], [x + w(k) + 3, y + 63 + k], 0.55);
	seam(B, [[x, y + 107], [x, y + 125]], 4, 2.2);
	B.cord([x, y - 40], [x, y + 10], 1.15); B.cord([x - 4.6, y + 7], [x + 4.6, y + 7], 1.7);
}
// a zigzag of cord along a band
const laced = (B, W, y, tall, step) => { for (let x = 0; x < W; x += step) { const u = Math.round(hash(x, y, 3) * 2); B.cord([x, y + tall + 1], [x + step / 2, y - tall - u], 1.5); B.cord([x + step / 2, y - tall - u], [x + step, y + tall + 1], 1.5); } };

const KINDS = [2, 1, 4, 0, 3, 2, 4, 1, 0, 2, 4, 1, 0, 3, 2, 4, 0, 1, 2, 3, 4, 1, 0, 4];   // 0 saint, 1 sword and kneelers, 2 hung, 3 sword alone, 4 sewn shut
// blocks in courses, `long` wide; each its own shade; the pen goes round each: thick, thin, here and there not at all
function blocks(B, rows, long, up) {
	rows.forEach(([y0, t], r) => { const off = (r % 2) * 25, n = B.W / long;
		B.each(0, B.W - 0.7, up(y0 + t) + 0.5, up(y0) + 0.5, (k, x, y) => { const a = Math.floor((x + 0.5 + off) / long), own = hash(a % n, y0), f = x + 0.5 + off - a * long, q = up(y0) + 0.5 - y; B.set(k, 0.2 + own * 0.6, 'stone', (own - 0.5) * 0.26 + (t - q < 1.7 && hash(a, y0, 3) > 0.35 && f > 3 && f < long - 5 - own * 12 ? 0.22 : 0), 0); });
		for (let a = 0; a < n; a++) { const x0 = a * long - off, y = up(y0) + 0.5, yt = up(y0 + t) + 0.5, own = hash(a, y0, 6);
			if (own > 0.12) B.hand([x0 + (own > 0.7 ? 6 * own : 0), y], [x0 + long - (own < 0.3 ? 16 * own : 0), y], 0.62); if (hash(a, y0, 7) > 0.1) B.hand([x0, yt], [x0, y], 0.66);
			if (hash(a, y0, 11) > 0.62) { const s = hash(a, y0, 12) > 0.5 ? 1 : 0, c = [x0 + s * long, hash(a, y0, 13) > 0.5 ? y : yt], d = c[1] === y ? -1 : 1, q = s ? -1 : 1; B.corner(c, [c[0] + q * 9, c[1]], [c[0], c[1] + d * 9], 2.5 + 3 * rnd()); }   // a corner gone
			if (hash(a, y0, 14) > 0.66) B.hatch(x0 + long - 3, y - 1.5, Math.PI + 0.55, 3 + Math.floor(rnd() * 4), 8);
			if (hash(a, y0, 15) > 0.86) B.crack(x0 + long * rnd(), yt, 1.57 + (rnd() - 0.5), t * 1.3, 0.5); } });
}
function wall() {
	const W = 2400, H = 276, BAY = 100, up = m => H - 1 - m, B = new Carving(W, H, { x: true, sun: [0.32, 0.62, 0.62], cast: [-0.45, -1], far: 13, steep: 0.75, last });
	const rows = []; for (let y = 0; y < H;) { const t = y < 18 ? 9 : y < 190 ? 16 : 14; rows.push([y, t]); y += t; } blocks(B, rows, 50, up);
	for (let s = 0; s < 150; s++) B.flick(rnd() * W, up(196 + (rnd() < 0.5 ? 0 : 50 * rnd())), 1.57, 10 + rnd() * 34, 0.35 + rnd() * 0.5, { bend: 0.05 });   // what ran down it
	for (let b = 0; b < W / BAY; b++) {
		const cx = b * BAY + 50, kind = KINDS[b], half = 31, foot = 27, spring = 140, wide = m => { if (m <= spring) return half; const t = (m - spring) / 44; return t >= 1 ? -9 : half * (1 - t * t * 0.72 - t * 0.28); };
		// between two niches: a rib up to the roof
		const rib = B.new(-1, 0.7); B.each(b * BAY - 5, b * BAY + 5, 0, up(27), (k, x) => B.set(k, 3.5 - Math.abs(x - b * BAY) * 0.35, 'stone', (hash(b, 1, 8) - 0.5) * 0.1 + (x < b * BAY - 2.4 ? 0.2 : 0), rib)); for (let m = 34; m < H; m += 34) B.hand([b * BAY - 5, up(m)], [b * BAY + 5, up(m)], 0.7, { on: rib });
		// a tall niche with a pointed top, two mouldings round it
		const frame = B.new(-2 - b, 0.7), lip = B.new(-2 - b, 0.7), hole = B.new(900 + b, 1.0);
		B.each(cx - half - 6, cx + half + 6, up(190), up(foot - 0.5), (k, x, y) => { const m = up(y), d = x - cx, w = wide(m), q = (Math.abs(d) - w) * (m > spring ? 0.86 : 1); if (w < -5 || q > 5) return; if (q > 2) B.set(k, 4, 'stone', d < 0 ? 0.10 : -0.02, frame); else if (q > 0) B.set(k, 3.0, 'stone', d < 0 ? 0.2 : 0.02, lip); else B.set(k, -9 + 3 * (d / w) ** 2, 'stone', -0.24, hole); });
		for (let m = foot + 14; m < 184; m += 15) for (const s of [-1, 1]) { const w = wide(m); if (w > 3) B.hand([cx + s * (w + 2), up(m)], [cx + s * (w + 6), up(m + (m > spring ? 3 : 0))], 0.5, { on: frame }); }
		if (kind !== 4) for (let m = foot + 7; m < 170; m += 20) B.hand([cx - wide(m), up(m)], [cx + wide(m), up(m)], 0.45, { on: hole });
		const sill = B.new(-900, 0.8); B.each(cx - half - 7, cx + half + 7, up(foot - 0.5), up(foot - 6.5), (k, x, y) => B.set(k, 6, 'stone', y < up(foot - 2.4) ? 0.26 : 0, sill));
		if (kind % 2 === 1) {   // a blade as big as a tree, two of the sewn kneeling to it
			const g = 2000 + b; if (kind === 1) for (const s of [-1, 1]) { const x = cx + s * 20, y = up(28), i = round(B, g + 100 * (s + 2), 0.6), j = round(B, g + 100 * (s + 2), 0.6), h = round(B, g + 100 * (s + 2), 0.6), D = 'hide'; B.limb([x + s * 6, y - 5], [x + s * 3, y - 15], 4.6, 4.2, -5, D, -0.08, i); B.limb([x + s * 3, y - 15], [x - s * 3, y - 19], 4.2, 2.6, -5, D, -0.05, i); B.limb([x + s * 6, y - 2], [x - s * 6, y - 2], 3.2, 2.4, -5, D, -0.1, j); B.limb([x - s, y - 16], [x - s * 3, y - 7], 1.8, 1.5, -3.5, D, 0, h); B.limb([x - s * 3, y - 7], [x - s * 10, y - 9], 1.5, 1.2, -3.5, D, 0, h); B.egg(x - s * 8, y - 18, 3.6, 5, -4, D, 1, 0.03, round(B, g + 100 * (s + 2), 0.6)); for (let r = 0; r < 4; r++) B.hand([x + s * (7.5 - r), y - 8 - r * 2.6], [x + s * (3.5 - r * 0.6), y - 9.5 - r * 2.6], 0.4, { on: i }); }
			sword(B, cx, up(134), up(29), 9.5, -4, g, true); hilt(B, cx, up(135), 11, -3, g);
		} else if (kind === 0) {   // himself, seven blades behind his head
			for (let k = -3; k <= 3; k++) { const a = k * 0.42, c = [cx, up(142)], r1 = 31 - Math.abs(k) * 1.2, id = B.new(3000 + b * 10 + k, 0.6), D = [Math.sin(a), -Math.cos(a)], S = [Math.cos(a), Math.sin(a)]; B.each(cx - 32, cx + 32, c[1] - 32, c[1] + 4, (q, x, y) => { const X = x - c[0], Y = y - c[1], r = X * D[0] + Y * D[1], e = X * S[0] + Y * S[1], w = r > r1 - 6 ? (r1 - r) / 2.6 : 2.3; if (r > 11 && r < r1 && Math.abs(e) < w) B.over(q, -7 + (2.3 - Math.abs(e)), 'steel', e < 0 ? 0.12 : -0.16, id); }); }
			B.egg(cx, up(28), 15, 4, -6, 'stone', 1, 0, round(B, 3500 + b, 0.6)); saint(B, cx, up(156), -5, false); seam(B, [[cx, up(154)], [cx, up(133)]], 4, 2.2); seam(B, [[cx, up(124)], [cx, up(84)]], 5, 3);
		} else if (kind === 4) {
			for (const s of [-1, 1]) { const id = B.new(4000 + b, 0.9); B.each(cx - 28, cx + 28, up(182), up(27), (k, x, y) => { const m = up(y), d = x - cx, w = wide(m) - 3; if (d * s > 0.7 && Math.abs(d) < w) B.set(k, -4 + 2.5 * (Math.abs(d) / 28), 'stone', -0.1 + (s < 0 ? 0.04 : -0.03), id); }); for (let m = 34 + (s > 0 ? 9 : 0); m < 165; m += 20) B.hand([cx + s, up(m)], [cx + s * (wide(m) - 3), up(m)], 0.5, { on: id }); }
			for (let m = 32, s = 1; m < 164; m += 9, s = -s) { B.cord([cx - s * 9, up(m)], [cx + s * 9, up(m + 9)], 1.35); B.stroke([[cx - s * 10, up(m)], [cx - s * 10.2, up(m) + 0.2]], [1.5, 1.5]); }
		} else {
			skin(B, cx, up(172), -5);
			for (let q = 0; q < 14; q++) { const x = cx - 8 + q * 1.25, from = Math.abs(x - cx) < 4 ? 48 : 30 - hash(q, b, 6) * 6, to = hash(b, q, 4) * 20; B.stroke([[x, up(from)], [x + 0.3, up((from + to) / 2)], [x, up(to)]], [1.0, 0.85, 0.3], { as: 'blood', l: q % 3 ? 0 : 0.2 }); if (q % 4 === 1) B.hand([x, up(from - 4)], [x, up(to + 6)], 0.32); }   // (what bled out of the hung one: down the niche, over the sill)
		}
		// a sword's cut across the rib, some of them
		if (hash(b, 1, 12) > 0.45) { const y = 60 + hash(b, 2) * 90, s = hash(b, 3) > 0.5 ? 1 : -1, d = [17, s * 11]; B.late.push(() => { B.stroke([[b * BAY - d[0], up(y) + d[1]], [b * BAY, up(y)], [b * BAY + d[0], up(y) - d[1]]], [0, 1.5, 0]); B.stroke([[b * BAY - d[0] * 0.8, up(y) + d[1] * 0.8 + 2], [b * BAY + d[0] * 0.8, up(y) - d[1] * 0.8 + 2]], [0.1, 0.5], { as: 'stone', l: 0.4 }); }); }
		// over each niche: a narrow blind slit, corded shut
		const slot = B.new(5000 + b, 0.7), rim = B.new(5100 + b, 0.6), sw = m => m > 250 ? 6 * (1 - (m - 250) / 12) : 6; B.each(cx - 9, cx + 9, up(264), up(205), (k, x, y) => { const m = up(y), w = sw(m), d = Math.abs(x - cx); if (w > 0 && d < w && m > 206) B.set(k, -7, 'stone', -0.4, slot); else if (d < w + 2.4) B.set(k, 2.4, 'stone', x < cx ? 0.18 : 0, rim); });
		B.stroke([[cx, up(254)], [cx, up(210)]], [2, 5], { on: slot }); for (let m = 212; m < 250; m += 9) for (const s of [-1, 1]) B.cord([cx - 8, up(m + s * 3)], [cx + 8, up(m - s * 3)], 0.8, 0.3);
	}
	// bands all the way round: the wall is sewn together
	for (const m of [21, 196]) { const id = B.new(-901 - m, 0.8); B.each(0, W - 0.7, up(m + 7), up(m - 7), (k, x, y) => { if (B.z[k] < 5.5) B.set(k, 3.6, 'stone', y < up(m + 5.4) ? 0.3 : 0.06, id); }); laced(B, W, up(m), 4, 24); }
	for (let y = 0; y < B.h; y++) { const d = clamp((up(y / K) - 120) / 156) * 0.16; for (let x = 0; x < B.w; x++) B.l[y * B.w + x] -= d; }
	function last(B) {   // black pours down from the roof
		B.each(0, W - 0.7, -0.5, 11, (k) => B.ink[k] = REACH); for (let x = 0; x < W; x += 1.5) B.flick(x + rnd(), 8, 1.57, 8 + 46 * Math.pow(B.n(x, 5, 0.03), 2) + 26 * rnd() * rnd(), 1.5, { bend: 0.03, shape: 1 });
		for (let x = 0; x < W; x += 1.3) if (rnd() < 0.8) B.flick(x, H + 1, -1.57, 2 + 5 * rnd(), 0.9, { bend: 0.2 });   // (and it's dark where it meets the floor)
	}
	run(B); B.finish('wall');
}
function run(B) { const all = B.late; B.late = all.filter(x => Array.isArray(x)); const rest = all.filter(x => !Array.isArray(x)), was = B.o.last; B.o.last = b => { for (const f of rest) f(); was?.(b); }; }

function floor() {
	const N = 768, C = 383.5, M = 12, T = Math.PI * 2, B = new Carving(N, N, { polar: true, sun: [0.28, 0.5, 0.78], cast: [-0.5, -1], far: 6, steep: 0.8 }), pt = (r, a) => [C + Math.sin(a) * r, C - Math.cos(a) * r];
	const rings = [[0, 7.6], [7.6, 8.6], [8.6, 15.2], [15.2, 16.4], [16.4, 19.8], [19.8, 23.2], [23.2, 26.4], [26.4, 29.2], [29.2, 30.8], [30.8, 34]].map(r => r.map(v => v * M)), NUM = { 2: 24, 4: 28, 5: 34, 6: 40, 7: 46, 9: 52 };
	B.each(0, N, 0, N, (k, x, y) => {
		const r = Math.hypot(x - C, y - C), a = Math.atan2(x - C, -(y - C)), i = rings.findIndex(q => r >= q[0] && r < q[1]); if (i < 0) return B.set(k, 0, 'floor', -0.2, 0); const [r0, r1] = rings[i];
		if (NUM[i]) { const n = NUM[i], t = (a / T + 1 + hash(i, 77) / n) % 1 * n, s = Math.floor(t), own = hash(s, i), f = (t - s) * (r * T / n), wide = r * T / n, low = own > 0.86; B.set(k, 0.3 + own * 0.9 - (low ? 1.9 : 0), 'floor', (own - 0.5) * 0.34 - (low ? 0.06 : 0) + (!low && r1 - r < 2.4 && r1 - r > 0.8 && y < C && f > 5 && f < wide - 7 - own * 14 ? 0.16 : 0), 0); }
		else if (i === 1 || i === 3 || i === 8) B.set(k, i === 1 ? 2.2 : 0.6, 'floor', i === 1 ? 0.06 : -0.04, 0); else B.set(k, -1.5 - 1.5 * (1 - r / r1), 'floor', -0.18 + 0.06 * (((r / 9) | 0) % 2), 0); });
	const arc = (r, a0, a1, wide) => { const n = Math.max(2, Math.ceil(r * Math.abs(a1 - a0) / 5)), P = [], W = [], s = rnd() * 99; for (let i = 0; i <= n; i++) { const a = mix(a0, a1, i / n); P.push(pt(r + (noise(s + i * 0.5, 2) - 0.5) * 0.8, a)); W.push(wide * (0.4 + 1.2 * noise(s + i * 0.6, 7))); } B.stroke(P, W); };
	for (const i of Object.keys(NUM).map(Number)) { const n = NUM[i], [r0, r1] = rings[i]; for (let s = 0; s < n; s++) {
		const a0 = (s - hash(i, 77)) / n * T, a1 = a0 + T / n, own = hash(s, i, 6); B.hand(pt(r0, a0), pt(r1, a0), 0.75); if (own > 0.08) arc(r1, a0 + (own > 0.75 ? 0.02 : 0), a1 - (own < 0.3 ? own * 0.12 : 0), 0.75);
		if (hash(s, i, 11) > 0.6) { const o = hash(s, i, 13) > 0.5, r = o ? r1 : r0; B.corner(pt(r, a0), pt(r, mix(a0, a1, 0.3)), pt(o ? r - 9 : r + 9, a0), 3 + 4 * rnd()); }
		if (hash(s, i, 14) > 0.7) { const p = pt(mix(r0, r1, 0.12 + 0.2 * rnd()), a1 - 0.2 / n); B.hatch(p[0], p[1], a1 + Math.PI + (rnd() - 0.5) * 0.5, 4 + Math.floor(rnd() * 5), 11); } } }
	for (const r of [7.6, 8.6, 15.2, 16.4, 29.2, 30.8]) for (let k = 0; k < 24; k++) arc(r * M, k / 24 * T, (k + 1) / 24 * T, r < 9 ? 1.0 : 0.6); arc(7.85 * M, 0, T, 0.5); for (const r of [2.2, 4, 5.6, 6.8]) for (let k = 0; k < 9; k++) if (rnd() < 0.7) arc(r * M, k / 9 * T, (k + 0.4 + 0.5 * rnd()) / 9 * T, 0.5);
	for (let c = 0; c < 26; c++) { const p = pt((17 + rnd() * 11) * M, rnd() * T); B.crack(p[0], p[1], rnd() * T, 30 + rnd() * 46, 0.85); }
	for (let c = 0; c < 15; c++) { const p = pt((10 + rnd() * 17) * M, rnd() * T), d = rnd() * Math.PI, L = 14 + rnd() * 26, D = [Math.cos(d) * L, Math.sin(d) * L]; B.stroke([[p[0] - D[0], p[1] - D[1]], p, [p[0] + D[0], p[1] + D[1]]], [0, 1.4, 0]); B.stroke([[p[0] - D[0] * 0.8, p[1] - D[1] * 0.8 + 2], [p[0] + D[0] * 0.8, p[1] + D[1] * 0.8 + 2]], [0.1, 0.5], { as: 'floor', l: 0.4 }); }   // long straight cuts: he fought here before you
	// a ring of sixteen swords, points out
	for (let s = 0; s < 16; s++) { const a = s * Math.PI / 8 + Math.PI / 16, long = 14.9 * M, r0 = 10.1 * M, half = 5.2, D = [Math.sin(a), -Math.cos(a)], S = [Math.cos(a), Math.sin(a)], at = (r, e) => [C + D[0] * r + S[0] * e, C + D[1] * r + S[1] * e], g = 100 + s, id = B.new(g, 0.75), m = at((r0 + long) / 2, 0);
		B.each(m[0] - 31, m[0] + 31, m[1] - 31, m[1] + 31, (k, x, y) => { const X = x - C, Y = y - C, r = X * D[0] + Y * D[1], e = X * S[0] + Y * S[1], t = (r - r0) / (long - r0); if (t < 0 || t > 1) return; const w = t < 0.8 ? half * (1 - 0.2 * t) : half * 0.84 * (1 - (t - 0.8) / 0.2), q = Math.abs(e) / (w + 0.01); if (q < 1) B.set(k, 1 + (1 - q) * 2.6, 'steel', e * (S[0] * 0.5 + S[1]) < 0 ? 0.12 : -0.14, id); });
		B.hand(at(r0 + 2, 0), at(long - 3, 0), 0.45, { on: id }); for (let k = 0; k < 3; k++) B.crack(...at(r0 + 8 + 12 * k + 6 * rnd(), (rnd() - 0.5) * 6), a - 1.57, 10, 0.45, { on: id }); for (let k = 0; k < 3; k++) { const r = mix(r0 + 5, long - 14, rnd()), e = rnd() < 0.5 ? -1 : 1; B.stroke([at(r, e * half), at(r + 1, e * half * 0.55)], [1, 0], { on: id }); }
		B.limb(at(r0, -11), at(r0, 11), 1.8, 1.8, 2, 'brass', 0.05, round(B, g, 0.75)); const i = round(B, g, 0.75); B.limb(at(r0 - 2, 0), at(r0 - 11, 0), 1.7, 1.7, 2, 'cord', 0.3, i); for (let k = 3; k < 11; k += 2.6) B.hand(at(r0 - k, -2), at(r0 - k - 0.8, 2), 0.4, { on: i }); B.egg(...at(r0 - 13, 0), 2.6, 2.6, 2, 'brass', 1, 0.1, round(B, g, 0.75)); }
	// his face: no eyes, no mouth, sewn shut
	const face = B.new(50, 1.5); B.ids[face].round = true; B.each(C - 54, C + 54, C - 75, C + 71, (k, x, y) => { const t = (y - C + 2) / 71; if (Math.abs(t) >= 1) return; const rx = 50 * Math.sqrt(1 - t * t) * (t > 0 ? 1 - 0.34 * t : 1 + 0.06 * t), q = ((x - C) / rx) ** 2; if (q >= 1) return; let z = -2 + 47 * 0.26 * Math.sqrt((1 - q) * (1 - t * t)), l = 0.02; for (const s of [-1, 1]) { const e = ((x - C - s * 23) / 13) ** 2 + ((y - C + 8) / 10) ** 2; if (e < 1) { z -= 5.5 * (1 - e); l -= 0.2 * (1 - e); } } B.set(k, z, 'hide', l, face); });
	for (const s of [-1, 1]) { const x = C + s * 23, y = C - 8; B.stroke([[x - 12, y + 1], [x - 7, y - 1.5], [x, y - 2], [x + 7, y - 1.5], [x + 12, y + 1]], [0.3, 4.6, 6.4, 4.8, 0.3], { on: face }); for (let k = 0; k < 6; k++) B.flick(x + s * (-6 + k * 2.6), y + 1, 1.57 - s * 0.5, 7 + 4 * rnd(), 1.2, { on: face, bend: 0.1 }); B.stroke([[x - 9, y - 11], [x, y - 13.5], [x + 9, y - 10]], [0.1, 0.7, 0.1], { on: face }); for (let k = 0; k < 7; k++) B.flick(C + s * (30 - k), C + 26 + k * 6, s > 0 ? Math.PI - 0.5 : 0.5, 6 + 7 * rnd(), 0.6, { on: face }); }
	const pts = [[C, C - 71]]; for (let y = -62; y <= 68; y += 9) pts.push([C + (hash(y, 4) - 0.5) * 7, C - 2 + y]); B.stroke(pts, pts.map(() => 2.4), { as: 'blood' }); for (let i = 0; i + 1 < pts.length; i++) B.hand(pts[i], pts[i + 1], 1.1); for (let y = -62, s = 1; y < 62; y += 8, s = -s) B.cord([C - 11, C + y - s * 4], [C + 11, C + y + s * 4], 1.5);
	const stitches = (r, n, tall) => { for (let s = 0; s < n; s++) { const A = j => pt(r + (j % 2 ? 1 : -1) * tall * (0.75 + hash(j % n, n) * 0.5), j / n * T); B.cord(A(s), A(s + 1), 1.4); } }; stitches(15.8 * M, 90, 4.5); stitches(30 * M, 120, 7);
	B.finish('floor');
}
function brick() { const B = new Carving(200, 192, { x: true, y: true, sun: [0.32, 0.62, 0.62], cast: [-0.45, -1], far: 3, steep: 0.75 }), rows = []; for (let y = 0; y < 192; y += 16) rows.push([y, 16]); blocks(B, rows, 50, m => 191 - m); for (let s = 0; s < 14; s++) B.flick(rnd() * 200, rnd() * 192, 1.57, 14 + rnd() * 40, 0.4 + rnd() * 0.5, { bend: 0.05 }); B.finish('brick'); }
const ALL = { wall, floor, brick }; for (const n of ONLY.length ? ONLY : Object.keys(ALL)) { seed = 7; const t = Date.now(); ALL[n](); console.log(n, Date.now() - t, 'ms in all'); }
