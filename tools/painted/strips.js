// Draws the long torn strips of the Blade's hide for the pixel look (docs/pixel_look.md): node tools/painted/strips.js
// blade_strips.png: five strips side by side, each 24 x 192 (64 pixels a metre); above their outside, below their raw inside. See-through where there's no hide.
// It can also be painted by hand: this file is only how it was first made, and running it again paints over yours.
const { png } = require('./png.js');
const hex = s => [0, 2, 4].map(i => parseInt(s.substr(i, 2), 16));
const R = { hide: '0c0b12 24222b 403e48 5f5c63 7f7b7c 9d9892 bab4a7 d6d0c0', cool: '0a0c12 1d2129 363c46 525a63 6e777d 8b9396 a8adaa c5c7be', warm: '0e090a 281d1c 463731 665348 867060 a58e79 c2ac90 dac7a8',
	blood: '090507 150b0c 22100f 311916 43261f', cord: '030305 09090d 14141b', meat: '080204 170508 2a080b 420d0f 5c1614 7b2a22 9c5744 b98f78' };
for (const k in R) R[k] = R[k].split(' ').map(hex);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t;
const hash = (x, y, k = 0) => { const h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };
const soft = (y, s, k) => { y /= s; const i = Math.floor(y), t = y - i; return mix(hash(i, 0, k), hash(i + 1, 0, k), t * t * (3 - 2 * t)); };
const W = 24, H = 192, N = 5, out = Buffer.alloc(W * N * H * 2 * 4);
for (let k = 0; k < N; k++) {
	const ramp = ['hide', 'cool', 'hide', 'warm', 'cool'][k], sewn = k % 2 === 0 ? (k === 2 ? -1 : 1) : 0;
	const mid = y => 11.5 + (soft(y, 34, k + 10) - 0.5) * 5 * Math.min(1, y / 30), split = 0.58 + 0.12 * hash(k, 3);
	const inside = (x, y) => {   // is there hide here? (torn: notches, a hole, two or three tails at the end)
		const u = y / H, half = mix(8.6, 3.4, Math.pow(u, 1.2)) + (soft(y, 9, k + 30) - 0.5) * 3.2, side = x < mid(y) ? 0 : 1, notch = hash(Math.floor(y / 4), side, k + 50) > 0.88 ? 1.5 + 2 * hash(Math.floor(y / 4), side, k + 60) : 0, d = Math.abs(x - mid(y));
		if (d > half - notch + (hash(x, y, k) - 0.5) * 0.9) return false;
		if (u > split) { const gap = mix(0, 2.6, (u - split) / (1 - split)) * (0.6 + 0.8 * soft(y, 12, k + 70)); if (Math.abs(x - mid(y) - (k % 2 ? 1.4 : -1.4)) < gap * 0.5) return false; if (x > mid(y) + (k % 2 ? 1.4 : -1.4) && u > 0.86 + 0.1 * hash(k, 5)) return false; }
		for (let h = 0; h < 1 + k % 2; h++) { const hy = H * (0.34 + 0.24 * h + 0.1 * hash(h, k, 80)), hx = mid(hy) + (hash(h, k, 81) - 0.5) * 6, r = 1.3 + 1.6 * hash(h, k, 82); if (((x - hx) / r) ** 2 + ((y - hy) / (r * 2.6)) ** 2 < 1) return false; }
		return u < 0.985 - 0.06 * hash(x, 1, k); };
	const put = (x, y, back, c) => { const i = ((y + back * H) * W * N + k * W + (back ? W - 1 - x : x)) * 4; out[i] = c[0]; out[i + 1] = c[1]; out[i + 2] = c[2]; out[i + 3] = 255; };
	const shade = (r, v, x, y, dot) => { const C = R[r]; return C[clamp(Math.round(clamp(v) * (C.length - 1) + ((x + y) & 1 ? dot : -dot)), 0, C.length - 1)]; };
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		if (!inside(x, y)) continue;
		const u = y / H, q = x - mid(y), rim = !inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1);
		const fold = Math.cos(q * 0.62 + 5 * soft(y, 40, k + 90)) * 0.5 + 0.5, wrinkle = hash(Math.floor((x + soft(y, 14, k) * 9) / 4), Math.floor(y / 3), k + 5);
		let v = 0.50 + 0.34 * fold - 0.10 * u + (wrinkle > 0.86 ? -0.22 : wrinkle < 0.10 ? 0.12 : 0), r = ramp, dot = 0.12;
		const old = (1 - u / 0.16) + (soft(y, 6, k + 7) - 0.5) + (soft(x * 3, 5, k + 8) - 0.5) * 0.5;   // (where it was torn off him)
		if (old > 0.35) { r = 'blood'; v = v * 0.9; } else if (hash(Math.floor(x / 3), Math.floor(y / 5), k + 40) > 0.93) { r = 'blood'; v *= 0.8; }
		if (rim) { r = 'meat'; v = 0.42; dot = 0; }
		put(x, y, 0, shade(r, v, x, y, dot));
		const fibre = hash(Math.floor(x + soft(y, 20, k + 3) * 4), Math.floor(y / 11), k + 6);
		put(x, y, 1, rim ? shade('meat', 0.2, x, y, 0) : shade('meat', 0.34 + 0.26 * fold + (fibre > 0.8 ? 0.26 : fibre < 0.25 ? -0.14 : 0) - 0.12 * u, x, y, 0.15));
	}
	if (sewn) for (let y = 14; y < H * 0.8; y++) {   // a seam in it: black thread, a stitch across it now and then
		const x = Math.round(mid(y) + sewn * (3.2 - 1.6 * y / H) + (soft(y, 10, k + 20) - 0.5) * 2); if (inside(x, y)) put(x, y, 0, R.cord[1]);
		if (y % 7 === 0) for (const d of [-2, -1, 1, 2]) if (inside(x + d, y + (d > 0 ? 1 : 0))) put(x + d, y + (d > 0 ? 1 : 0), 0, R.cord[1]); }
}
png('blade_strips.png', W * N, H * 2, out, 6);
