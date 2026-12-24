// The board places are painted on for the pixel look: hall.js, pit.js. A picture is built as heights and what each spot is made of; the light, the shadows
// and the dark corners are then painted in with few colours (paint()), and the same heights give the picture of slopes for the game's own light.
const { png } = require('./png.js');
const hex = s => [0, 2, 4].map(i => parseInt(s.substr(i, 2), 16));
const hash = (x, y, k = 0) => { let h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };
const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t;
const blotch = (x, y, s, k) => { const X = Math.floor(x / s), Y = Math.floor(y / s), u = x / s - X, v = y / s - Y, f = t => t * t * (3 - 2 * t), h = hash; return mix(mix(h(X, Y, k), h(X + 1, Y, k), f(u)), mix(h(X, Y + 1, k), h(X + 1, Y + 1, k), f(u)), f(v)); };

// Heights as the picture of slopes the light needs.
function normals(z, w, h, strong) {
	const out = Buffer.alloc(w * h * 3);
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
		const here = z[y * w + x] / 255, right = z[y * w + (x + 1) % w] / 255, below = z[(y + 1) % h * w + x] / 255;
		const nx = -(right - here) * strong, ny = -(here - below) * strong, l = Math.hypot(nx, ny, 1);
		[nx, ny, 1].forEach((v, k) => { out[(y * w + x) * 3 + k] = Math.floor(127.5 + v / l * 127.5); });
	}
	return out;
}

// RAMP: name -> its colours, from dark to light. how.patchy: lies in worn patches (stone), how.clean: smooth (steel); anything else gets a fine pattern.
function board(RAMP, how) {
	const NAMES = Object.keys(RAMP), ID = Object.fromEntries(NAMES.map((n, i) => [n, i])), patchy = new Set(how.patchy.map(n => ID[n])), clean = new Set(how.clean.map(n => ID[n]));
	class Board {   // height, what it's made of, how light by itself, wet. wraps: it goes on round its sides (true), or its top and foot too ('both')
		constructor(w, h, wraps) { this.w = w; this.h = h; this.wraps = wraps; this.z = new Float32Array(w * h); this.m = new Uint8Array(w * h); this.l = new Float32Array(w * h); this.wet = new Float32Array(w * h); this.top = new Float32Array(w * h); }
		i(x, y) { x = Math.round(x); y = Math.round(y); if (this.wraps) x = ((x % this.w) + this.w) % this.w; if (this.wraps === 'both') y = ((y % this.h) + this.h) % this.h; return x < 0 || y < 0 || x >= this.w || y >= this.h ? -1 : y * this.w + x; }
		put(x, y, z, m, l = 0) { const i = this.i(x, y); if (i < 0) return; this.z[i] = z; if (m !== undefined) this.m[i] = ID[m]; this.l[i] = l; }
		over(x, y, z, m, l = 0) { const i = this.i(x, y); if (i >= 0 && z > this.z[i]) { this.z[i] = z; this.m[i] = ID[m]; this.l[i] = l; } }
		tint(x, y, l) { const i = this.i(x, y); if (i >= 0) this.l[i] += l; }
		as(x, y, m) { const i = this.i(x, y); if (i >= 0) this.m[i] = ID[m]; }
		// a round limb from a to b, thick ra to rb, on a ground this high
		limb(a, b, ra, rb, ground, m, flat = 1, l = 0) {
			const r = Math.max(ra, rb) + 1, d = [b[0] - a[0], b[1] - a[1]], n = d[0] * d[0] + d[1] * d[1] || 1e-6;
			for (let y = Math.floor(Math.min(a[1], b[1]) - r); y <= Math.max(a[1], b[1]) + r; y++) for (let x = Math.floor(Math.min(a[0], b[0]) - r); x <= Math.max(a[0], b[0]) + r; x++) {
				const t = clamp(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / n), rr = mix(ra, rb, t), q = Math.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t) / rr;
				if (q < 1) this.over(x, y, ground + rr * Math.sqrt(1 - q * q) * flat, m, l); } }
		egg(cx, cy, rx, ry, ground, m, flat = 1, l = 0, also = null) {
			for (let y = Math.floor(cy - ry); y <= cy + ry; y++) for (let x = Math.floor(cx - rx); x <= cx + rx; x++) {
				const q = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2; if (q < 1) this.over(x, y, ground + Math.min(rx, ry) * Math.sqrt(1 - q) * flat + (also ? also(x - cx, y - cy) : 0), m, l); } }
		line(a, b, f) { const n = Math.max(1, Math.ceil(Math.max(Math.abs(b[0] - a[0]), Math.abs(b[1] - a[1])))); for (let i = 0; i <= n; i++) f(Math.round(mix(a[0], b[0], i / n)), Math.round(mix(a[1], b[1], i / n)), i, n); }
		// painted: the light comes from above (on a floor: from its far side), shadows fall down, corners are dark, edges catch light
		paint(file, o) {
			const { w, h } = this, all = this.wraps === 'both', Z = (x, y) => { const i = this.i(x, all ? y : clamp(y, 0, h - 1)); return i < 0 ? this.z[this.i(clamp(x, 0, w - 1), clamp(y, 0, h - 1))] : this.z[i]; };
			const out = Buffer.alloc(w * h * 3), used = {};
			for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
				const i = y * w + x, z = this.z[i], gx = (Z(x + 1, y) - Z(x - 1, y)) / 2, gy = (Z(x, y + 1) - Z(x, y - 1)) / 2, n = Math.hypot(gx, gy, 1.1);
				let v = (gx * o.sun[0] + gy * o.sun[1] + 1.1 * o.sun[2]) / n;
				let shade = 0; for (let k = 1; k <= o.far; k++) if (Z(x + o.cast[0] * k, y + o.cast[1] * k) > z + k * o.steep) { shade = 1 - (k - 1) / (o.far * 1.6); break; }
				let deep = 0; for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2], [4, 3], [-4, 3], [4, -3], [-4, -3]]) deep += clamp(Z(x + dx, y + dy) - z, 0, 4) / 32;
				v = v * (1 - 0.62 * shade) - deep * 0.55 + this.l[i];
				const R = RAMP[NAMES[this.m[i]]], d = patchy.has(this.m[i]) ? (blotch(x, y, 5, 31) * 0.7 + hash(x, y, 32) * 0.3 - 0.5) * o.dither * 1.7 : clean.has(this.m[i]) ? 0 : o.flat ? (blotch(x, y, 5, 31) * 0.7 + hash(x, y, 32) * 0.3 - 0.5) * 0.7 : (BAYER[(y & 3) * 4 + (x & 3)] / 16 - 0.47) * 0.5;   // (stone in worn patches, round things in a fine pattern)
				const k = clamp(Math.round(clamp(v) * (R.length - 1) + d), 0, R.length - 1), c = R[k];
				used[c] = (used[c] || 0) + 1; out[i * 3] = c[0]; out[i * 3 + 1] = c[1]; out[i * 3 + 2] = c[2]; }
			png(file + '.png', w, h, out, 2);
			const s = Object.values(used).sort((a, b) => b - a); let c = 0, n = 0; for (const u of s) { c += u; n++; if (c > w * h * 0.9) break; }
			console.log(file, w + 'x' + h, 'colours', s.length, 'that do 90%:', n);
			// how far it sticks out, softened: for the game's light
			let a = Float32Array.from(this.z); const g = (b, x, y) => { x = this.wraps ? (x + w) % w : clamp(x, 0, w - 1); return b[(all ? (y + h) % h : clamp(y, 0, h - 1)) * w + x]; };
			for (let p = 0; p < o.soft; p++) { const b = new Float32Array(w * h); for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) b[y * w + x] = (g(a, x - 1, y) + g(a, x + 1, y) + g(a, x, y - 1) + g(a, x, y + 1) + 2 * g(a, x, y)) / 6; a = b; }
			if (o.relief) png(file + '_normal.png', w, h, normals(Uint8Array.from(a.map(v => clamp(128 + v * 6, 0, 255))), w, h, 6), 2); }
	}
	return { Board, NAMES, ID };
}

module.exports = { hex, hash, blotch, clamp, mix, board };
