// Draws the Pit for the pixel look (docs/pixel_look.md): node tools/painted/pit.js [wall|rock|floor|pillar|flesh|deck], then materials.js
// 12 pixels a metre, as the Blade's hall. pit_wall and pit_pillar stand (64 and 32 m along, 48 m tall: once from the bottom of the Pit to its roof), the rest go
// on in every direction. *_normal.png: how far things stick out (only the light uses it). The pictures can also be painted by hand: this file is only how
// they were first made, and running it again paints over yours.
const { png } = require('./png.js'), { hex, hash, clamp, mix, board } = require('./board.js');
const RAMP = {   // from dark to light
	stone: '060405 100b0c 1b1415 292020 3a3130 4e4441 655a54 81766b'.split(' ').map(hex),
	bone: '0c0706 1c1310 33241c 4e3a2c 6d5642 8f7a60'.split(' ').map(hex),
	blood: '070203 160405 270709 3b0c0d'.split(' ').map(hex),
	meat: '0d0204 24060a 3f0b0f 5c1315 7b221e 9d4335 bd7a60'.split(' ').map(hex),
	iron: '060608 101013 1b1b1f 2a292d 3d3b3f 5a565a'.split(' ').map(hex),
	rust: '0e0806 1d100b 30190f 452616 5c3a22'.split(' ').map(hex)};
const { Board, NAMES, ID } = board(RAMP, { patchy: ['stone', 'rust'], clean: ['iron'] });
let seed = 11; const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
const M = 12, mod = (a, n) => ((a % n) + n) % n, smooth = t => t * t * (3 - 2 * t);
// noise that goes on without a seam round a board W x H: `sx`, `sy` = how big its spots are (they must fit in it)
const spots = (W, H) => (x, y, sx, sy, k) => { const nx = Math.round(W / sx), ny = Math.round(H / sy), X = Math.floor(x / sx), Y = Math.floor(y / sy), u = smooth(x / sx - X), v = smooth(y / sy - Y), h = (a, b) => hash(mod(a, nx), mod(b, ny), k); return mix(mix(h(X, Y), h(X + 1, Y), u), mix(h(X, Y + 1), h(X + 1, Y + 1), u), v); };

// broken rock: every face its own height and tilt, cracks between them. Two sizes: big lumps, and the chips in them.
function rock(B, o) {
	const { w: W, h: H } = B, S = spots(W, H);
	const faces = (cw, ch, k) => { const nx = Math.round(W / cw), ny = Math.round(H / ch); return (x, y) => { const X = Math.floor(x / cw), Y = Math.floor(y / ch); let a = 1e9, b = 1e9, who = null;
		for (let j = -1; j <= 1; j++) for (let i = -1; i <= 1; i++) { const cx = X + i, cy = Y + j, ix = mod(cx, nx), iy = mod(cy, ny), px = (cx + 0.15 + 0.7 * hash(ix, iy, k)) * cw, py = (cy + 0.15 + 0.7 * hash(ix, iy, k + 1)) * ch, d = Math.hypot((x - px) / cw, (y - py) / ch); if (d < a) { b = a; a = d; who = [ix, iy, x - px, y - py]; } else if (d < b) b = d; }
		return { gap: (b - a) * Math.min(cw, ch), own: hash(who[0], who[1], k + 2), dx: who[2], dy: who[3], tx: hash(who[0], who[1], k + 3) - 0.5, ty: hash(who[0], who[1], k + 4) - 0.5 }; }; };
	const big = faces(o.big[0], o.big[1], 40), small = faces(o.small[0], o.small[1], 50);
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const wx = x + (S(x, y, 16, 16, 1) - 0.5) * 9, wy = y + (S(x, y, 16, 16, 2) - 0.5) * 7;   // (no straight edges)
		const g = big(wx, wy), s = small(wx, wy), deep = g.gap < 1.3, split = s.gap < 0.8 && hash(s.own * 99, 3) > 0.45;
		const z = g.own * o.rough + g.dx * g.tx * 0.22 + g.dy * g.ty * 0.30 + s.own * o.chips + s.dx * s.tx * 0.25 + s.dy * s.ty * 0.3 - (deep ? 3 : split ? 1.3 : 0);
		B.put(x, y, z, 'stone', (g.own - 0.5) * 0.12 + (s.own - 0.5) * 0.10 - (deep ? 0.22 : split ? 0.08 : 0) + (S(x, y, 64, 48, 5) - 0.5) * 0.12); }
}
// what's stuck in it lies as deep as the rock round it: here and there a face of rock still covers it
function sunk(B, make, how = 0.36) {
	const F = new Board(B.w, B.h, B.wraps), S = spots(B.w, B.h); F.z.fill(-99); make(F);
	for (let y = 0; y < B.h; y++) for (let x = 0; x < B.w; x++) { const i = y * B.w + x; if (F.z[i] < -50) continue; if (S(x, y, 24, 20, 81) * 0.7 + S(x, y, 8, 8, 82) * 0.3 < how) { B.l[i] -= 0.06; continue; }
		const stain = S(x, y, 16, 24, 83); B.z[i] = Math.max(B.z[i] * 0.35, 0) + F.z[i]; B.m[i] = F.m[i]; B.l[i] = F.l[i] - (stain > 0.6 ? 0.16 : 0.03);
		for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const c = B.i(x + a, y + b); if (c >= 0 && F.z[c] < -50) { B.z[c] -= 2.5; B.l[c] -= 0.16; } } } }   // (a dark gap round it)
// what ran down it: from (x, y) this far
function run(B, x, y, long, wide, m = 'blood', dark = 0) { let q = x; for (let i = 0; i < long; i++) { if (hash(i, x, 7) > 0.93) q += hash(i, x, 8) > 0.5 ? 1 : -1; const w = wide * (1 - i / long * 0.6); for (let d = 0; d < Math.max(1, w); d++) { const c = B.i(q + d, y + i); if (c < 0) continue; if (m) B.m[c] = ID[m]; B.l[c] += dark; } } }
function claws(B, x, y, long, lean) { for (let f = 0; f < 4; f++) { const l = long * (f === 0 || f === 3 ? 0.75 : 1), x0 = x + f * 5, y0 = y + (f === 0 ? 5 : f === 3 ? 4 : 0); B.line([x0, y0], [x0 + lean * l, y0 + l], (a, b, i, n) => { const t = i / n, w = t < 0.12 || t > 0.8 ? 0 : 1; for (let o = 0; o <= w; o++) { const c = B.i(a + o, b); if (c >= 0) { B.z[c] -= 3; B.l[c] -= 0.18; } } const c = B.i(a + w + 1, b); if (c >= 0) B.l[c] += 0.16; }); } }
// half of something huge, ribs and back, sunk into the rock. Its back runs from a to b.
function ribs(B, x, y, tall, wide, side) {
	const n = 9, z = 1; for (let k = 0; k < n; k++) { const t = k / (n - 1), r = wide * Math.sin(Math.PI * (0.22 + 0.62 * t)), y0 = y + t * tall; for (const s of side ? [side] : [-1, 1]) { let p = [x + s * 3, y0]; for (let i = 1; i <= 10; i++) { const u = i / 10, q = [x + s * (3 + r * Math.sin(u * 2.0)), y0 + u * u * tall * 0.20 - 3 * Math.sin(u * 3)]; if (hash(k, s, x) > 0.86 && i > 5) break; B.limb(p, q, 3.0 - u * 1.1, 2.9 - u * 1.2, z + 2.5 * Math.sin(u * 2.4), 'bone', 1.1, -0.1 * u); p = q; } } }
	for (let k = 0; k <= 15; k++) { const yy = y - 6 + k * (tall + 14) / 15; B.egg(x, yy, 4.6, 3.1, z + 2, 'bone', 1, k % 2 ? -0.05 : 0.04); for (const s of [-1, 1]) B.limb([x + s * 3, yy], [x + s * 8, yy + 2], 1.5, 0.9, z + 1, 'bone', 1, -0.08); }
}
// the skull of something that lay here long before: seen from the side
function skull(B, x, y, s, k) {
	const p = (a, b) => [x + a * s * k, y + b * k]; B.egg(...p(0, 0), 21 * k, 16 * k, 1, 'bone', 0.75); B.limb(p(10, 5), p(46, 12), 11 * k, 6 * k, 1, 'bone', 0.8); B.limb(p(-6, 15), p(20, 27), 5 * k, 5 * k, 0, 'bone', 0.9, -0.1); B.limb(p(20, 27), p(44, 24), 5 * k, 3 * k, 0, 'bone', 0.9, -0.1);
	const hole = (a, b, rx, ry) => { const [cx, cy] = p(a, b); for (let yy = -ry * k; yy <= ry * k; yy++) for (let xx = -rx * k; xx <= rx * k; xx++) if ((xx / rx / k) ** 2 + (yy / ry / k) ** 2 < 1) { const c = B.i(cx + xx, cy + yy); if (c >= 0) { B.z[c] -= 9; B.l[c] -= 0.45; } } }; hole(13, -1, 6.5, 5.5); hole(43, 6, 3, 2.5); hole(-9, 3, 4, 6);
	for (let t = 0; t < 8; t++) { const [a, b] = p(17 + t * 4, 18 + t * 0.2); B.limb([a, b], [a + s * k, b + (5 + (t % 3 === 1 ? 4 : 0)) * k], 1.6 * k, 0.6, 4, 'bone', 1, 0.12); const [c, d] = p(19 + t * 3.4, 23); B.limb([c, d], [c, d - 5 * k], 1.4 * k, 0.6, 3, 'bone', 1, 0.05); } }
// an arm that comes out of a crack, fingers spread
function hand(B, x, y, a, k) {
	const at = (r, e) => [x + Math.cos(a) * r - Math.sin(a) * e, y + Math.sin(a) * r + Math.cos(a) * e];
	for (let r = -5; r < 4; r++) for (let e = -7; e <= 7; e++) { const c = B.i(...at(r * k, e * k)); if (c >= 0 && Math.hypot(r / 5, e / 7) < 1) { B.z[c] -= 5; B.l[c] -= 0.35; } }
	B.limb(at(0, 0), at(17 * k, 1), 3.4 * k, 2.4 * k, 2, 'stone', 1.2, 0.05); B.egg(...at(21 * k, 1), 4.2 * k, 4.2 * k, 3, 'stone', 1, 0.08);
	for (let f = 0; f < 5; f++) { const w = (f - 2) * 0.42, r0 = f === 0 ? 18 : 23, l = [7, 11, 12, 11, 8][f] * k, p = at(r0 * k, 1 + (f - 2) * 1.7 * k), q = [p[0] + Math.cos(a + w) * l * 0.55, p[1] + Math.sin(a + w) * l * 0.55], bend = w * 1.2 + (hash(f, x) - 0.3) * 0.9; B.limb(p, q, 1.5 * k, 1.3 * k, 3, 'stone', 1, 0.1); B.limb(q, [q[0] + Math.cos(a + bend) * l * 0.5, q[1] + Math.sin(a + bend) * l * 0.5], 1.3 * k, 0.8 * k, 3.4, 'stone', 1, 0.14); } }
const tooth = (B, x, y, a, l, w, z = 3) => B.limb([x, y], [x + Math.cos(a) * l, y + Math.sin(a) * l], w, 0.5, z, 'bone', 1, 0.08);

// ------------------------------------------------------------------ standing: the bottom of the Pit is the foot of the picture
function wall() {
	const W = 64 * M, H = 48 * M, B = new Board(W, H, true), up = m => H - 1 - m * M;
	rock(B, { big: [96, 60], small: [24, 16], rough: 13, chips: 2.8 });
	// layers: every few metres a ledge, bent, the rock under it eaten away
	for (const [at, thick] of [[7.5, 11], [13, 9], [19.5, 13], [26, 9], [32, 12], [38.5, 10], [44, 8]]) for (let x = 0; x < W; x++) { const S = spots(W, H), y0 = Math.round(up(at) + (S(x, 0, 96, 40, 61 + at) - 0.5) * 26 + (S(x, 0, 24, 40, 62 + at) - 0.5) * 8), broke = S(x, 0, 48, 40, 63 + at) > 0.72;
		if (broke) continue; for (let q = 0; q < thick; q++) { const c = B.i(x, y0 + q); if (c >= 0) { B.z[c] += 5.5 - (q > thick - 3 ? (q - thick + 3) * 1.2 : 0); B.l[c] += q === 0 ? 0.16 : q === 1 ? 0.07 : 0; } } for (let q = 0; q < 16; q++) { const c = B.i(x, y0 + thick + q); if (c >= 0) { B.z[c] -= 3 * (1 - q / 16); B.l[c] -= 0.14 * (1 - q / 16); } } }
	sunk(B, F => { ribs(F, 120, up(18), 104, 46, 0); ribs(F, 520, up(30), 130, 58, 0); ribs(F, 690, up(11.5), 84, 40, 0); }, 0.40);
	sunk(B, F => { skull(F, 300, up(10), 1, 2.3); skull(F, 620, up(23), -1, 1.7); }, 0.34);
	for (const [x, m, a, k] of [[222, 6.5, -1.35, 2.2], [420, 4.6, -1.7, 2.5], [588, 15.5, 1.2, 2.2], [20, 14.6, -1.45, 2.3], [352, 24, 1.75, 2.1]]) hand(B, x, up(m), a, k);
	for (const [x, m, l, s] of [[255, 14, 44, 0.3], [470, 10, 52, -0.25], [702, 17, 40, 0.35], [160, 27, 46, -0.3], [365, 30, 38, 0.2], [30, 8, 40, 0.2]]) claws(B, x, up(m), l, s);
	// old blood: out of the eyes, the hands, from the ledges down; and the line it once stood at
	for (let k = 0; k < 220; k++) { const x = Math.floor(rnd() * W), m = 3 + rnd() * 43; run(B, x, up(m), 14 + rnd() * 74, 1 + rnd() * 3.4, rnd() > 0.35 ? 'blood' : null, -0.05); }
	{ const S = spots(W, H); for (let x = 0; x < W; x++) { const line = up(2.2) + (S(x, 0, 32, 40, 71) - 0.5) * 14 - (hash(x >> 1, 72) > 0.8 ? 5 : 0); for (let y = Math.round(line); y < H; y++) { const c = B.i(x, y); if (ID.bone !== B.m[c] || y > line + 14) B.m[c] = ID.blood; B.l[c] += y < line + 2 ? -0.1 : 0.04; } } }
	B.paint('pit_wall', { relief: true, sun: [0.32, 0.62, 0.62], cast: [-0.45, -1], far: 10, steep: 0.75, dither: 0.42, soft: 3 });
}
function pillar() {   // paler: as if it had dripped down and gone hard, long folds one beside the other
	const W = 32 * M, H = 48 * M, B = new Board(W, H, true), S = spots(W, H), up = m => H - 1 - m * M;
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const wx = x + (S(x, y, 48, 60, 1) - 0.5) * 22 + (S(x, y, 12, 40, 2) - 0.5) * 5, f = mod(wx, W) / 24, k = Math.floor(f), t = f - k, own = hash(k, 3), fold = Math.sqrt(Math.max(0, Math.sin(Math.PI * t))), fine = Math.sin(Math.PI * mod(wx / 6 + own, 1)) * 1.1 * S(x, y, 32, 40, 7);
		const lip = mod(y + own * 70 + (S(x, y, 16, 20, 4) - 0.5) * 8, 60), drop = lip < 5 ? (5 - lip) * 0.6 : 0;   // (where it dripped on: a thick lip)
		B.put(x, y, fold * (5 + 4 * S(x, y, 32, 60, 8)) + fine + drop * 0.6 + own * 3, 'stone', 0.02 + (own - 0.5) * 0.16 - (t < 0.07 || t > 0.95 ? 0.14 : 0) + (S(x, y, 48, 48, 6) - 0.5) * 0.24); }
	for (let k = 0; k < 34; k++) { const x = rnd() * W, y = rnd() * H; let q = x; for (let i = 0; i < 14 + rnd() * 26; i++) { q += rnd() - 0.5 + (hash(k, 9) - 0.5) * 1.6; const c = B.i(q, y + i * 0.5); if (c >= 0) { B.z[c] -= 2.6; B.l[c] -= 0.2; } } }   // cracks
	hand(B, 90, up(6), -1.5, 2.2); hand(B, 290, up(15), 1.6, 2.0); claws(B, 180, up(12), 46, 0.2); claws(B, 330, up(20), 40, -0.2);
	for (let k = 0; k < 115; k++) run(B, Math.floor(rnd() * W), up(4 + rnd() * 43), 20 + rnd() * 100, 1 + rnd() * 3.6, rnd() > 0.3 ? 'blood' : null, -0.05);
	for (let x = 0; x < W; x++) { const line = up(2) + (S(x, 0, 32, 40, 71) - 0.5) * 12; for (let y = Math.round(line); y < H; y++) { const c = B.i(x, y); B.m[c] = ID.blood; B.l[c] += 0.04; } }
	B.paint('pit_pillar', { relief: true, sun: [0.42, 0.42, 0.66], cast: [-0.7, -0.8], far: 6, steep: 0.8, dither: 0.42, soft: 2 });
}
function flesh() {   // a wall of meat: long strands, white where they end, things in it that look at you
	const W = 32 * M, H = 32 * M, B = new Board(W, H, 'both'), S = spots(W, H);
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const wx = x + (S(x, y, 48, 96, 1) - 0.5) * 34 + (S(x, y, 16, 48, 2) - 0.5) * 8, f = mod(wx, W) / 12, k = Math.floor(f), t = f - k, own = hash(k, 5), strand = Math.floor(t * 4), g = hash(k * 4 + strand, Math.floor((y + own * 200) / 24), 6), end = S(x, y, 32, 64, 7);
		B.put(x, y, Math.sin(Math.PI * t) * 6 + own * 2.5 + (strand % 2) * 0.7, 'meat', (own - 0.5) * 0.14 + (g > 0.75 ? 0.12 : g < 0.25 ? -0.1 : 0) + (end > 0.72 ? 0.16 : 0) - (t < 0.09 ? 0.2 : 0)); }
	const eye = (x, y, r) => { B.egg(x, y, r * 1.7, r * 1.25, 4, 'meat', 1.1, 0.02); for (let q = -r; q <= r; q++) { const c = B.i(x + q * 1.4, y + Math.round((1 - (q / r) ** 2) * r * 0.35)); B.z[c] -= 5; B.l[c] -= 0.5; const d = B.i(x + q * 1.4, y + 1 + Math.round((1 - (q / r) ** 2) * r * 0.35)); B.l[d] += 0.15; } };   // (shut)
	const mouth = (x, y, l, a) => { for (let q = -l; q <= l; q++) { const w = 6 * Math.sqrt(1 - (q / l) ** 2), px = x + Math.cos(a) * q, py = y + Math.sin(a) * q; for (let e = -w; e <= w; e++) { const c = B.i(px - Math.sin(a) * e, py + Math.cos(a) * e); B.z[c] = -4; B.l[c] = -0.5; } if (Math.abs(q) % 5 < 1 && w > 3) for (const s of [-1, 1]) tooth(B, px - Math.sin(a) * w * s, py + Math.cos(a) * w * s, a - s * 1.57, 6.5, 1.7, 4); } };
	for (const [x, y, r] of [[60, 70, 7], [92, 88, 5], [250, 40, 8], [300, 230, 6], [130, 290, 7], [330, 330, 5], [40, 210, 5], [210, 190, 6]]) eye(x, y, r);
	mouth(170, 110, 30, 0.35); mouth(340, 130, 24, 1.2); mouth(70, 340, 26, -0.4); mouth(240, 300, 20, 1.7);
	for (let k = 0; k < 40; k++) run(B, Math.floor(rnd() * W), Math.floor(rnd() * H), 20 + rnd() * 60, 1 + rnd() * 2, 'blood', 0);
	B.paint('pit_flesh', { relief: true, sun: [0.42, 0.42, 0.66], cast: [-0.7, -0.8], far: 5, steep: 0.8, dither: 0.42, soft: 2, flat: true });
}

// ------------------------------------------------------------------ lying: seen from above, on and on in both directions
function lying() {   // rough rock: ramps, ledges, roofs
	const W = 32 * M, B = new Board(W, W, 'both'); rock(B, { big: [48, 48], small: [16, 12], rough: 5, chips: 2.4 });
	for (let k = 0; k < 5; k++) claws(B, rnd() * W, rnd() * W, 30 + rnd() * 20, rnd() - 0.5);
	for (let k = 0; k < 16; k++) { const x = rnd() * W, y = rnd() * W, r = 4 + rnd() * 12; for (let b = -r; b <= r; b++) for (let a = -r; a <= r; a++) if (Math.hypot(a, b * 1.3) < r * (0.65 + 0.5 * hash(Math.atan2(a, b) * 3 | 0, k))) { const c = B.i(x + a, y + b); B.m[c] = ID.blood; } }
	B.paint('pit_rock', { relief: true, sun: [0.28, 0.5, 0.78], cast: [-0.5, -1], far: 5, steep: 0.8, dither: 0.4, soft: 2 });
}
function floor() {   // slabs in rows, blood in the joints and in the channels cut for it
	const W = 48 * M, B = new Board(W, W, 'both'), S = spots(W, W), ROW = 36, cols = r => 9 + (r % 3 === 1 ? 1 : r % 3 === 2 ? 2 : 0);   // (rows of 3 m)
	for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const r = Math.floor(y / ROW), n = cols(r), wide = W / n, a = mod(x + hash(r, 1) * wide, W), k = Math.floor(a / wide), f = a - k * wide, q = y - r * ROW, own = hash(k, r, 2), wob = (S(x, y, 12, 12, 3) - 0.5) * 2.4, e = Math.min(f, wide - f, q, ROW - q) + wob * 0.7, sunk = own > 0.84 ? 2.2 : 0;
		let z = e < 1.1 ? -3 : e < 2.6 ? -0.5 : 0.4 + own * 1.1 - sunk + (f - wide / 2) * (hash(k, r, 4) - 0.5) * 0.05 + (q - 18) * (hash(k, r, 5) - 0.5) * 0.06;
		const lump = S(x, y, 16, 16, 6) * 0.6 + S(x, y, 8, 8, 7) * 0.4; if (e > 2.6) z += lump > 0.72 ? 0.7 : lump < 0.24 ? -0.7 : 0;
		B.put(x, y, z, 'stone', e < 1.1 ? -0.2 : (own - 0.5) * 0.2 - (sunk ? 0.06 : 0)); if (e < 1.1 && S(x, y, 48, 48, 8) > 0.42) B.m[B.i(x, y)] = ID.blood; }
	const crack = (x, y, d, l) => { for (let i = 0; i < l; i++) { x += Math.cos(d); y += Math.sin(d); if (rnd() > 0.7) d += (rnd() - 0.5) * 1.5; B.put(x, y, -2.4, 'stone', -0.22); B.tint(x, y + 1, 0.08); } };
	for (let c = 0; c < 30; c++) crack(rnd() * W, rnd() * W, rnd() * 6.28, 18 + rnd() * 40);
	// drains: a grate over a hole, channels that run to it
	for (const [x, y] of [[150, 126], [438, 414]]) { for (let l = 26; l < 96; l++) for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) for (let o = -3; o <= 3; o++) { const px = x + dx * l + (dy ? o : 0), py = y + dy * l + (dx ? o : 0); B.put(px, py, Math.abs(o) === 3 ? -0.8 : -3.4, Math.abs(o) === 3 ? 'stone' : 'blood', Math.abs(o) === 3 ? 0.05 : 0.02); }
		for (let b = -25; b <= 25; b++) for (let a = -25; a <= 25; a++) { const r = Math.hypot(a, b); if (r > 25) continue; const rim = r > 20, bar = mod(a + 100, 8) < 3 || Math.abs(b) < 2; B.put(x + a, y + b, rim ? 2.4 : bar ? 0.6 : -7, rim || bar ? (hash((a + 40) >> 2, (b + 40) >> 2, 5) > 0.55 ? 'rust' : 'iron') : 'blood', rim ? 0.02 : bar ? 0.05 : -0.4); }
		for (let k = 0; k < 8; k++) { const a = k * Math.PI / 4 + 0.39; B.egg(x + Math.cos(a) * 22.6, y + Math.sin(a) * 22.6, 1.7, 1.7, 3, 'iron', 1, 0.2); } }
	// what's left of who fell in: a few bones trodden into it, teeth, long scratches toward the edge
	for (const [x, y, a] of [[330, 90, 0.4], [60, 330, 2.2]]) { B.limb([x, y], [x + Math.cos(a) * 26, y + Math.sin(a) * 26], 2.6, 2.2, 0.5, 'bone', 0.9, -0.12); for (const s of [0, 26]) for (const e of [-2, 2]) B.egg(x + Math.cos(a) * s - Math.sin(a) * e, y + Math.sin(a) * s + Math.cos(a) * e, 3, 3, 0.5, 'bone', 0.9, -0.12); }
	for (let k = 0; k < 4; k++) claws(B, rnd() * W, rnd() * W, 26 + rnd() * 14, (rnd() - 0.5) * 1.4);
	for (let k = 0; k < 9; k++) { const x = rnd() * W, y = rnd() * W, r = 12 + rnd() * 26, long = 1.2 + rnd() * 1.4, up2 = rnd() > 0.5; for (let b = -r * 2; b <= r * 2; b++) for (let a = -r * 2; a <= r * 2; a++) { const v = Math.hypot(up2 ? a * long : a, up2 ? b : b * long) / r + (S(x + a, y + b, 24, 24, 9) - 0.5) * 1.3 + (S(x + a, y + b, 8, 8, 10) - 0.5) * 0.5; if (v < 0.75) { const c = B.i(x + a, y + b); if (B.m[c] === ID.stone) B.m[c] = ID.blood; } } }
	B.paint('pit_floor', { relief: true, sun: [0.28, 0.5, 0.78], cast: [-0.5, -1], far: 5, steep: 0.8, dither: 0.34, soft: 2, flat: true });
	const wet = Buffer.alloc(W * W); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const v = S(x, y, 96, 96, 21) * 0.55 + S(x, y, 32, 32, 22) * 0.3 + S(x, y, 12, 12, 23) * 0.15 - B.z[y * W + x] * 0.022; wet[y * W + x] = v > 0.60 ? 255 : v > 0.56 ? 110 : 0; }
	png('pit_floor_wet.png', W, W, wet, 0);
}
function deck() {   // iron plates, riveted, rust eating in from the joints
	const W = 24 * M, B = new Board(W, W, 'both'), S = spots(W, W), P = 24;
	for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const r = Math.floor(y / P), long = 72, a = mod(x + (r % 2) * 36, W), k = Math.floor(a / long), f = a - k * long, q = y - r * P, own = hash(k, r, 2), e = Math.min(f, long - f, q, P - q), old = S(x, y, 24, 24, 3) * 0.6 + S(x, y, 8, 8, 4) * 0.4 + (e < 5 ? 0.14 : 0);
		B.put(x, y, e < 1 ? -2.5 : own * 1.2 + (e < 2 ? 0.6 : 0), old > 0.60 ? 'rust' : 'iron', e < 1 ? -0.3 : (own - 0.5) * 0.22 - 0.1 + (old > 0.6 && old < 0.64 ? 0.12 : 0)); }
	for (let r = 0; r < W / P; r++) for (let k = 0; k < W / 72; k++) for (let i = 0; i < 6; i++) for (const q of [4, P - 4]) B.egg(k * 72 - (r % 2) * 36 + 6 + i * 12, r * P + q, 1.9, 1.9, 1, 'iron', 1, 0.16);
	for (let k = 0; k < 22; k++) { const x = rnd() * W, y = rnd() * W, d = rnd() * 0.8 - 0.4, l = 10 + rnd() * 34; B.line([x, y], [x + l * Math.cos(d), y + l * Math.sin(d)], (a, b) => B.tint(a, b, 0.22)); }
	for (let k = 0; k < 9; k++) { const x = rnd() * W, y = rnd() * W, r = 6 + rnd() * 12; for (let b = -r; b <= r; b++) for (let a = -r; a <= r; a++) if (Math.hypot(a, b) / r + (S(x + a, y + b, 8, 8, 9) - 0.5) * 0.9 < 0.8) B.as(x + a, y + b, 'blood'); }
	B.paint('pit_deck', { relief: true, sun: [0.28, 0.5, 0.78], cast: [-0.5, -1], far: 3, steep: 0.8, dither: 0.34, soft: 1, flat: true });
}
const ALL = { wall, pillar, flesh, rock: lying, floor, deck }, want = process.argv.slice(2);
for (const n in ALL) { seed = 11; if (!want.length || want.includes(n)) ALL[n](); }
