// Draws the Blade's hall for the pixel look (docs/pixel_look.md): node tools/painted/hall.js
// blade_hall_wall.png: all the way round, 2400 x 276 (12 pixels a metre). blade_hall_floor.png: 768 x 768. *_normal.png: how far things stick out (only the
// light uses it). The pictures can also be painted by hand: this file is only how they were first made, and running it again paints over yours.
const { png } = require('./png.js'), { hex, hash, blotch, clamp, mix, board } = require('./board.js');
const RAMP = {   // from dark to light; a dozen colours do most of it
	stone: '050609 0b0d13 14171f 1e232d 2c323d 3e4652 565f6b 7f8892'.split(' ').map(hex),
	hide: '070a11 121a26 212c3a 354353 4d5d6e 6d7d8c 97a4ac'.split(' ').map(hex),
	steel: '060a0f 12202b 253b48 42606d 6c8a93 a3b8ba'.split(' ').map(hex),
	cord: '020306 07090f 10141d'.split(' ').map(hex),
	brass: '0c0a0a 261c17 47331f 6e5230 97784a'.split(' ').map(hex),
	blood: '0b0305 1e070a 340d10 521418'.split(' ').map(hex)};
const { Board, NAMES, ID } = board(RAMP, { patchy: ['stone'], clean: ['steel'] });
let seed = 7; const rnd = () => { seed = (seed * 1103515245 + 12345) & 0x7fffffff; return seed / 0x7fffffff; };
// ------------------------------------------------------------------ pieces
// a row of stitches: one black cord to and fro over a gap, x0 to x1 at y
function laced(B, x0, x1, y, tall, z, step = 10) {
	for (let x = x0; x < x1; x++) B.put(x, y, z - 3, 'stone', -0.4);
	for (let x = x0; x < x1; x += step) { const up2 = Math.round(hash(x, y, 3) * 2); for (const [p, q] of [[[x, y + tall + 1], [x + step * 0.5, y - tall - up2]], [[x + step * 0.5, y - tall - up2], [x + step, y + tall + 1]]]) B.line(p, q, (px, py) => { for (const o of [0, 1, 2]) B.put(px, py + o, z + 3 - o, 'cord', o ? 0.1 : 0.5); }); } }
// a seam up a body: a dark line, short cords over it
function seam(B, points, step, wide) {
	let k = 0; for (let i = 0; i < points.length - 1; i++) B.line(points[i], points[i + 1], (x, y) => {
		const c = B.i(x, y); if (c < 0) return; const z = B.z[c]; B.put(x, y, z - 1.2, 'cord', -0.2);
		if (k++ % step === 0) { const s = (k / step | 0) % 2 ? 1 : -1; for (let d = -wide; d <= wide; d++) { const yy = y + Math.round(d * 0.5 * s), q = B.i(x + d, yy); if (q >= 0) B.put(x + d, yy, B.z[q] + 0.9, 'cord', 0.1); } } }); }
function sword(B, x, y0, y1, half, z, veins, m = 'steel') {   // point down
	for (let y = y0; y <= y1; y++) { const t = (y - y0) / (y1 - y0), wide = t < 0.86 ? half * (1 - 0.18 * t) : half * 0.85 * (1 - (t - 0.86) / 0.14); for (let d = -Math.ceil(half); d <= half; d++) { const q = Math.abs(d) / (wide + 0.01); if (q <= 1) B.over(x + d, y, z + (1 - q) * half * 0.55 + (Math.abs(d) < 1 ? -1.4 : 0), m, d < 0 ? 0.12 : -0.06); } }
	if (veins) for (const s of [-1, 1]) { let vx = x + s; for (let y = y0 + 4; y < y1 - 14; y++) { if (hash(y, s, x) > 0.66) vx += hash(y, s, 3) > 0.5 ? 1 : -1; vx = clamp(vx, x - half * 0.7, x + half * 0.7); B.put(vx, y, z + half * 0.35, 'steel', -0.35); } }
	// nicks in its edges
	for (let y = y0 + 6; y < y1 - 16; y += 5 + Math.floor(hash(y, x) * 9)) { const s = hash(y, x, 2) > 0.5 ? 1 : -1; B.put(x + s * Math.round(half * 0.95), y, z - 2, m, -0.4); } }
function hilt(B, x, y, half, z) {
	B.limb([x - half * 1.7, y + 3], [x, y], 1.6, 2.6, z, 'brass', 1); B.limb([x + half * 1.7, y + 3], [x, y], 1.6, 2.6, z, 'brass', 1);
	B.limb([x, y - 1], [x, y - 20], 2.1, 1.9, z + 1, 'cord', 1, 0.25); for (let k = 3; k < 20; k += 3) for (let d = -2; d <= 2; d++) B.tint(x + d, y - k, 0.35);
	B.egg(x, y - 22, 3.4, 3.4, z + 1, 'brass', 1); }

// the Blade himself, as a saint: sewn shut from crown to groin, one arm a blade
function saint(B, x, y, z, empty) {
	const p = (dx, dy) => [x + dx, y + dy], H = 'hide';
	for (const s of [-1, 1]) {   // legs
		B.limb(p(s * 4, 74), p(s * 6, 98), 4.6, 3.4, z, H); const an = empty ? 2.4 : 5, to = empty ? 3 : 6.5; B.limb(p(s * 6, 98), p(s * an, 122), 3.3, 2.2, z, H); B.limb(p(s * an, 122), p(s * to, 128), 2.3, 2.6, z, H); }
	B.egg(x, y + 70, 8, 6.5, z, H, 1.1); B.egg(x, y + 58, 5.8, 10, z, H, 1);
	B.egg(x, y + 42, 10.5, 14, z, H, 0.8, 0, (dx, dy) => dy > -5 && dy < 11 && Math.abs(dx) > 1.5 ? ((Math.round(dy + Math.abs(dx) * 0.45) % 4 + 4) % 4 === 0 ? -1.7 : 0.3) : 0);   // ribs
	B.limb(p(-10, 32), p(10, 32), 4.2, 4.2, z, H); B.limb(p(0, 24), p(0, 31), 2.6, 3, z, H);
	B.egg(x, y + 13, 6.6, 10.5, z + 1.5, H, 1.05, 0.06);
	if (empty) for (const s of [-1, 1]) { B.limb(p(s * 11.5, 33), p(s * 13.5, 12), 3, 2.6, z, H); B.limb(p(s * 13.5, 12), p(s * 10, -12), 2.5, 1.8, z, H); B.limb(p(s * 10, -12), p(s * 9, -17), 1.9, 1.2, z, H); }
	else {
		B.limb(p(-12, 33), p(-15, 54), 3.2, 2.7, z, H); B.limb(p(-15, 54), p(-13, 74), 2.6, 2, z, H); for (const f of [-2, 0, 2]) B.limb(p(-13 + f * 0.6, 75), p(-13 + f, 82), 1.1, 0.9, z, H);
		B.limb(p(12, 33), p(16, 52), 3.2, 3, z, H); sword(B, x + 17, y + 50, y + 126, 4.4, z + 1.5, true); for (let k = 0; k < 4; k++) B.limb(p(13 + k, 50 + k * 3), p(20 - k, 55 + k * 3), 1, 0.8, z + 3, H, 1, -0.05); } }
// a skin with nobody in it, hung by its feet: opened down the front, laced across
function skin(B, x, y, z) {
	const F = new Board(60, 170, false); F.z.fill(-99); saint(F, 30, 20, 0, true);
	for (let yy = 0; yy < 170; yy++) for (let xx = 0; xx < 60; xx++) { const i = yy * 60 + xx; if (F.z[i] > -50) B.over(x + xx - 30, y + 148 - yy, z + F.z[i], NAMES[F.m[i]], F.l[i] - 0.03); }
	for (let k = 0; k < 44; k++) { const w = 3.6 * Math.sin(Math.PI * clamp((k + 2) / 47)); for (let d = -Math.round(w); d <= w; d++) B.put(x + d, y + 62 + k, z - 2, 'blood', -0.15 + (Math.abs(d) < w - 1 ? -0.2 : 0.25)); if (k % 6 === 2) B.line([x - w - 3, y + 62 + k - 1], [x + w + 3, y + 62 + k + 1], (a, b) => B.put(a, b, z + 6, 'cord', 0.3)); }
	B.line([x, y + 105], [x, y + 125], (a, b, i) => { const q = B.i(a, b); B.put(a, b, B.z[q] - 1.2, 'cord', -0.2); if (i % 4 === 1) for (let d = -2; d <= 2; d++) B.put(a + d, b, z + 8, 'cord', 0.15); });
	for (let yy = -40; yy < 28; yy++) for (const o of [-1, 0]) B.over(x + o, y + yy, z + 3 + o, 'cord', 0.3);   // what it hangs from
	B.limb([x - 4, y + 7], [x + 4, y + 7], 1.8, 1.8, z + 2, 'cord', 1, 0.3); }

// ------------------------------------------------------------------ the wall
const KINDS = [2, 1, 4, 0, 3, 2, 4, 1, 0, 2, 4, 1, 0, 3, 2, 4, 0, 1, 2, 3, 4, 1, 0, 4];   // 0 saint, 1 sword and kneelers, 2 hung, 3 sword alone, 4 sewn shut
function wall() {
	const W = 2400, H = 276, BAY = 100, B = new Board(W, H, true), up = m => H - 1 - m;   // (up: pixels over the floor)
	// blocks, in courses that get lower going up; each its own shade; some broken
	const rows = []; for (let y = 0; y < H;) { const t = y < 18 ? 9 : y < 190 ? 16 : 14; rows.push([y, t]); y += t; }
	for (const [y0, t] of rows) { const long = 50, off = (rows.findIndex(r => r[0] === y0) % 2) * 25;
		for (let x = 0; x < W; x++) { const k = Math.floor((x + off) / long), a = (x + off) - k * long, own = hash(k % (W / long), y0);
			for (let q = 0; q < t; q++) { const y = up(y0 + q), joint = a < 1 || q < 1, near = a < 2 || q < 2 || a > long - 2 || q > t - 2;
				const chip = !joint && near && hash(x >> 1, y >> 1, 5) > 0.72;
				B.put(x, y, joint ? -2 : chip ? -1.2 : near ? -0.4 : 0.2 + own * 0.6, 'stone', (own - 0.5) * 0.16 - (hash(x >> 1, y, 9) > 0.93 ? 0.09 : 0)); } } }
	for (let b = 0; b < W / BAY; b++) {
		const cx = b * BAY + 50, kind = KINDS[b], half = 31, foot = 27, spring = 140;
		// a tall niche with a pointed top
		for (let m = foot; m < 190; m++) { let w = half; if (m > spring) { const t = (m - spring) / 44; if (t >= 1) continue; w = half * (1 - t * t * 0.72 - t * 0.28); }
			for (let d = -Math.floor(w) - 5; d <= w + 5; d++) { const q = Math.abs(d) - w; if (q > 0) B.put(cx + d, up(m), q < 2 ? 3.4 : q < 4 ? 2.2 : 4, 'stone', q < 2 ? 0.05 : -0.02);
				else { const back = -9 + 3 * (d / w) ** 2; B.put(cx + d, up(m), back - (m % 20 === 7 ? 0.8 : 0), 'stone', -0.2 - 0.1 * hash((d + 99) >> 2, m >> 3)); } } }
		for (let d = -half - 7; d <= half + 7; d++) for (let q = 0; q < 6; q++) B.put(cx + d, up(foot - 1 - q), 6 - (q > 3 ? 1.6 : 0) - (q === 0 ? 0.6 : 0), 'stone', q === 0 ? 0.12 : 0);
		if (kind % 2 === 1) {   // a blade as big as a tree, two of the sewn kneeling to it
			sword(B, cx, up(134), up(29), 9.5, -4, true); hilt(B, cx, up(135), 11, -3);
			if (kind === 1) for (const s of [-1, 1]) { const x = cx + s * 20, y = up(28); B.limb([x + s * 6, y - 5], [x + s * 3, y - 15], 4.6, 4.2, -5, 'hide', 1, -0.12); B.limb([x + s * 3, y - 15], [x - s * 3, y - 19], 4.2, 2.6, -5, 'hide', 1, -0.12); B.limb([x + s * 6, y - 2], [x - s * 6, y - 2], 3.2, 2.4, -5, 'hide', 1, -0.15); B.limb([x - s * 1, y - 16], [x - s * 3, y - 7], 1.8, 1.5, -3.5, 'hide', 1, -0.06); B.limb([x - s * 3, y - 7], [x - s * 10, y - 9], 1.5, 1.2, -3.5, 'hide', 1, -0.06); B.egg(x - s * 8, y - 18, 3.6, 5, -4, 'hide', 1, -0.02); }
		} else if (kind === 0) {   // himself, seven blades behind his head
			for (let k = -3; k <= 3; k++) { const a = k * 0.42, c = [cx, up(142)], r0 = 12, r1 = 31 - Math.abs(k) * 1.2; for (let r = r0; r < r1; r += 0.5) { const w = r > r1 - 6 ? (r1 - r) / 3 : 2.2; for (let e = -w; e <= w; e += 0.5) B.over(c[0] + Math.sin(a) * r + Math.cos(a) * e, c[1] - Math.cos(a) * r + Math.sin(a) * e, -7 + (2.2 - Math.abs(e)), 'steel', e < 0 ? 0.05 : -0.1); } }
			saint(B, cx, up(156), -5, false); seam(B, [[cx, up(154)], [cx, up(133)]], 4, 2); seam(B, [[cx, up(124)], [cx, up(84)]], 5, 3);
			B.egg(cx, up(28), 15, 4, -6, 'stone', 1);
		} else if (kind === 4) {
			for (let m = 27; m < 182; m++) { let w = 28; if (m > 140) { const q = (m - 140) / 44; w = 28 * (1 - q * q * 0.72 - q * 0.28); } for (let d = -Math.floor(w); d <= w; d++) B.put(cx + d, up(m), Math.abs(d) < 1 ? -7 : -4 + 2.5 * (Math.abs(d) / 28) - ((m + (d > 0 ? 9 : 0)) % 20 === 7 ? 1.4 : 0), 'stone', Math.abs(d) < 1 ? -0.4 : -0.12); }
			for (let m = 32, s = 1; m < 164; m += 9, s = -s) B.line([cx - s * 9, up(m)], [cx + s * 9, up(m + 9)], (x, y) => { for (const o of [0, 1, 2]) B.put(x, y + o, -0.6 - o * 0.5, 'cord', o ? 0.1 : 0.5); });
			for (let m = 32, s = 1; m < 172; m += 9, s = -s) for (const [d, e] of [[0, 0], [1, 0], [0, 1], [1, 1], [-1, 0], [0, -1]]) B.put(cx - s * 10 + d, up(m + e), -6.5, 'cord', -0.3);
		} else skin(B, cx, up(172), -5);
		// dried blood under what hangs, and out over the sill
		
		// between two niches: a rib up to the roof, a sword cut across some of them
		for (let m = 27; m < H; m++) for (let d = -5; d <= 5; d++) B.put(b * BAY + d, up(m), 3.5 - Math.abs(d) * 0.35 - (m % 34 === 0 ? 2.5 : 0), 'stone', (hash(b, m / 34 | 0, 8) - 0.5) * 0.1);
		if (hash(b, 1, 12) > 0.45) { const y = 60 + hash(b, 2) * 90, s = hash(b, 3) > 0.5 ? 1 : -1; B.line([b * BAY - 17, up(y - s * 11)], [b * BAY + 17, up(y + s * 11)], (x, yy, i, n) => { const w = i < 5 || i > n - 5 ? 0 : 1; for (let o = -w; o <= w; o++) B.put(x, yy + o, -5 + Math.abs(o), 'stone', o === 1 ? 0.25 : -0.3); }); }
		// over each niche: a narrow blind slit, corded shut
		for (let m = 206; m < 262; m++) { const w = m > 250 ? 6 * (1 - (m - 250) / 12) : 6; for (let d = -9; d <= 9; d++) { if (Math.abs(d) <= w) B.put(cx + d, up(m), -7, 'stone', -0.3); else if (Math.abs(d) <= w + 2) B.put(cx + d, up(m), 2.4, 'stone', 0); } }
		for (let m = 210; m < 250; m += 9) for (const s of [-1, 1]) B.line([cx - 8, up(m + s * 3)], [cx + 8, up(m - s * 3)], (x, y) => B.put(x, y, 3.2, 'cord', 0.35)); }
	// bands all the way round: the wall is sewn together
	for (const [m, t] of [[21, 6], [196, 6]]) { for (let x = 0; x < W; x++) for (let q = -t - 1; q <= t + 1; q++) { const i = B.i(x, up(m + q)); if (B.z[i] < 7) B.put(x, up(m + q), 3.6, 'stone', 0.1); } laced(B, 0, W, up(m), 4, 3.6, 24); }
	for (let b = 0; b < W / BAY; b++) { if (KINDS[b] !== 2) continue;   // (what bled out of the hung one: down the niche, over the sill)
		const cx = b * BAY + 50; for (let q = 0; q < 14; q++) { const x = cx - 8 + Math.round(q * 1.25), from = Math.abs(x - cx) < 4 ? 48 : 30 - Math.floor(hash(q, b, 6) * 6), to = Math.floor(hash(b, q, 4) * 20); for (let m = from; m > to; m--) { const i = B.i(x, up(m)); B.m[i] = ID.blood; B.l[i] = Math.max(B.l[i], 0); } } }
	// what ran down it
	for (let s = 0; s < 420; s++) { const x = Math.floor(rnd() * W), from = 40 + rnd() * 230, long = 14 + rnd() * 70, w = 1 + Math.floor(rnd() * 3); for (let m = 0; m < long; m++) for (let d = 0; d < w; d++) B.tint(x + d, up(from - m), -0.1 * (1 - m / long * 0.5)); }
	// darker going up, a little lighter where you are
	for (let y = 0; y < H; y++) { const m = up(y); for (let x = 0; x < W; x++) B.l[y * W + x] -= clamp((m - 120) / 156) * 0.2; }
	B.paint('blade_hall_wall', { relief: true, sun: [0.32, 0.62, 0.62], cast: [-0.45, -1], far: 13, steep: 0.75, dither: 0.42, soft: 3 });
}
// ------------------------------------------------------------------ the floor
function floor() {
	const N = 768, C = 383.5, M = 12, B = new Board(N, N, false);
	const polar = (x, y) => [Math.hypot(x - C, y - C), Math.atan2(x - C, -(y - C))];
	const rings = [[0, 7.6], [7.6, 8.6], [8.6, 15.2], [15.2, 16.4], [16.4, 19.8], [19.8, 23.2], [23.2, 26.4], [26.4, 29.2], [29.2, 30.8], [30.8, 34]].map(r => r.map(v => v * M));
	for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
		const [r, a] = polar(x, y), k = rings.findIndex(q => r >= q[0] && r < q[1]); if (k < 0) { B.put(x, y, 0, 'stone', -0.2); continue; }
		const [r0, r1] = rings[k]; let z = 0, l = 0;
		if ([2, 4, 5, 6, 7, 9].includes(k)) {   // slabs laid in rings
			const n = { 2: 24, 4: 28, 5: 34, 6: 40, 7: 46, 9: 52 }[k], t = (a / (Math.PI * 2) + 1 + hash(k, 77) / n) % 1 * n, s = Math.floor(t), f = (t - s) * (r * Math.PI * 2 / n), wide = r * Math.PI * 2 / n, own = hash(s, k);
			const e = Math.min(f, wide - f, r - r0, r1 - r); z = e < 0.8 ? -2.4 : e < 1.9 ? -0.3 : 0.3 + own * 0.9; l = e < 0.8 ? -0.2 : (own - 0.5) * 0.22;
			if (e >= 1.9 && own > 0.86) { z -= 1.6; l -= 0.06; }   // (some sunk)
			const cell = [x >> 3, y >> 3], g = hash(cell[0], cell[1], 3); if (e > 2 && g > 0.8 && blotch(x, y, 70, 9) > 0.62) { const px = (x & 7) - 2 - Math.floor(hash(cell[0], cell[1], 4) * 4), py = (y & 7) - 2 - Math.floor(hash(cell[0], cell[1], 5) * 4); if ((py === 0 && px >= 0 && px < 2 + g * 2) || (py === 1 && px === 1)) { z -= 0.9; l -= 0.07; } }
		} else if (k === 1 || k === 3 || k === 8) { const e = Math.min(r - r0, r1 - r); z = k !== 1 ? 0.6 : e < 1 ? -2 : e < 2.6 ? 2.6 : 1.2; l = k !== 1 ? 0 : e < 1 ? -0.2 : 0.03; }
		else { z = -1.5 - 1.5 * (1 - r / r1); l = -0.16 + 0.05 * (((r / 9) | 0) % 2); }
		B.put(x, y, z, 'stone', l); }
	// cracks from slab to slab
	for (let c = 0; c < 26; c++) { let a = rnd() * 6.283, r = (17 + rnd() * 11) * M, x = C + Math.sin(a) * r, y = C - Math.cos(a) * r, d = rnd() * 6.283; for (let i = 0; i < 26 + rnd() * 40; i++) { x += Math.cos(d); y += Math.sin(d); if (rnd() > 0.7) d += (rnd() - 0.5) * 1.5; B.put(x, y, -2.2, 'stone', -0.22); B.tint(x, y + 1, 0.07); } }
	// long straight cuts: he fought here before you
	for (let c = 0; c < 15; c++) { const a = rnd() * 6.283, r = (10 + rnd() * 17) * M, x = C + Math.sin(a) * r, y = C - Math.cos(a) * r, d = rnd() * 3.1416, long = 14 + rnd() * 26; B.line([x - Math.cos(d) * long, y - Math.sin(d) * long], [x + Math.cos(d) * long, y + Math.sin(d) * long], (px, py, i, n) => { const w = i < n * 0.18 || i > n * 0.82 ? 0 : 1; for (let o = -w; o <= w; o++) B.put(px, py + o, -4 + Math.abs(o), 'stone', o === 1 ? 0.22 : -0.3); }); }
	// a ring of sixteen swords, points out
	for (let s = 0; s < 16; s++) { const a = s * Math.PI / 8 + Math.PI / 16, long = 14.9 * M, r0 = 10.1 * M, half = 5.2, D = [Math.sin(a), -Math.cos(a)], S = [Math.cos(a), Math.sin(a)];
		for (let r = r0; r < long; r += 0.4) { const t = (r - r0) / (long - r0), w = t < 0.8 ? half * (1 - 0.2 * t) : half * 0.84 * (1 - (t - 0.8) / 0.2); for (let e = -w - 1; e <= w + 1; e += 0.4) { const q = Math.abs(e) / (w + 0.01); B.put(C + D[0] * r + S[0] * e, C + D[1] * r + S[1] * e, q > 1 ? -2 : 1 + (1 - q) * 2.6 - (Math.abs(e) < 0.6 ? 1.6 : 0), q > 1 ? 'stone' : 'steel', q > 1 ? -0.25 : e < 0 ? 0.02 : -0.12); } }
		const at = (r, e) => [C + D[0] * r + S[0] * e, C + D[1] * r + S[1] * e]; B.limb(at(r0, -11), at(r0, 11), 1.8, 1.8, 2, 'brass'); B.limb(at(r0 - 2, 0), at(r0 - 11, 0), 1.7, 1.7, 2, 'cord', 1, 0.3); B.egg(...at(r0 - 13, 0), 2.6, 2.6, 2, 'brass'); }
	// his face: no eyes, no mouth, sewn shut
	for (let y = -72; y <= 72; y++) { const t = y / 71, rx = 50 * Math.sqrt(Math.max(0, 1 - t * t)) * (t > 0 ? 1 - 0.34 * t : 1 + 0.06 * t); for (let x = -Math.ceil(rx); x <= rx; x++) { const q = (x / (rx + 0.01)) ** 2; if (q < 1) B.over(C + x, C - 2 + y, -2 + 47 * 0.26 * Math.sqrt(Math.max(0, (1 - q) * (1 - t * t))), 'hide', -0.05); } }
	for (const s of [-1, 1]) { for (let y = -10; y < 12; y++) for (let x = -13; x < 14; x++) { const q = (x / 13) ** 2 + (y / 10) ** 2; if (q < 1) { const i = B.i(C + s * 23 + x, C - 8 + y); B.z[i] -= 5.5 * (1 - q); B.l[i] -= 0.14 * (1 - q); } } }   // (where eyes would be)
	{ let p = [C, C - 71]; const pts = [p]; for (let y = -62; y <= 68; y += 9) pts.push([C + (hash(y, 4) - 0.5) * 7, C - 2 + y]); let k = 0; for (let i = 0; i < pts.length - 1; i++) B.line(pts[i], pts[i + 1], (x, y) => { for (const o of [-1, 0, 1]) B.put(x + o, y, o ? 5 : 2, o ? 'blood' : 'cord', o ? 0.1 : -0.3); k++; });
		for (let y = -62, s = 1; y < 62; y += 8, s = -s) B.line([C - 11, C + y - s * 4], [C + 11, C + y + s * 4], (x, yy, i, n) => { for (const o of [0, 1]) B.put(x, yy + o, 13 - o, 'cord', o ? 0.1 : 0.45); if (i < 2 || i > n - 2) B.put(x, yy, 4, 'blood', 0.2); }); }
	// two bands of stitches: round the swords, and where the whole floor is sewn to the wall
	const stitches = (r, n, tall) => { for (let q = 0; q < 6.2832; q += 0.35 / r) for (let o = -1; o <= 1; o++) B.put(C + Math.sin(q) * (r + o), C - Math.cos(q) * (r + o), -2.5 + Math.abs(o), 'stone', -0.3);
		for (let s = 0; s < n; s++) { const A = j => [j / n * 6.2832, r + (j % 2 ? 1 : -1) * tall * (0.75 + hash(j % n, n) * 0.5)], [a0, q0] = A(s), [a1, q1] = A(s + 1); B.line([C + Math.sin(a0) * q0, C - Math.cos(a0) * q0], [C + Math.sin(a1) * q1, C - Math.cos(a1) * q1], (x, y) => { for (const o of [0, 1, 2]) for (const e of [0, 1]) B.put(x + e, y + o, 5 - o, 'cord', o ? 0.1 : 0.5); }); } };
	stitches(15.8 * M, 90, 4.5); stitches(30 * M, 120, 7);
	B.paint('blade_hall_floor', { relief: true, sun: [0.28, 0.5, 0.78], cast: [-0.5, -1], far: 5, steep: 0.8, dither: 0.34, soft: 2, flat: true });
	// water lying on it: white = wet
	const noise = blotch;
	const wet = Buffer.alloc(N * N); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) { const v = noise(x, y, 90, 21) * 0.55 + noise(x, y, 34, 22) * 0.3 + noise(x, y, 12, 23) * 0.15 - B.z[y * N + x] * 0.022; wet[y * N + x] = v > 0.56 ? 255 : v > 0.52 ? 110 : 0; }
	png('blade_hall_floor_wet.png', N, N, wet, 0);
}
wall(); floor();
function roof() { const W = 96, B = new Board(W, W, true); for (let y = 0; y < W; y++) for (let x = 0; x < W; x++) { const row = Math.floor(y / 16), a = (x + (row % 2) * 16) % 32, k = Math.floor(((x + (row % 2) * 16) % W) / 32), own = hash(k, row, 6), e = Math.min(a, 32 - a, y % 16, 16 - y % 16); B.put(x, y, e < 1 ? -2 : e < 2 ? -0.4 : own * 0.7, 'stone', -0.3 + (own - 0.5) * 0.14); } B.paint('blade_hall_stone', { sun: [0.3, 0.6, 0.62], cast: [-0.5, -1], far: 2, steep: 0.8, dither: 0.5, soft: 1 }); }
roof();
