// Draws the stone of the comic's places in ink: a floor of big worn slabs and a wall of blocks, each a tile that repeats every 16 metres.
//   node tools/comic/stone.js          writes assets/textures/comic/stone_floor.png and stone_wall.png
// Red = ink (how far inside a line: over a half is black), green = the strokes light breaks up into, blue = how light the paint is. Shader: assets/shaders/comic/drawn_stone.gdshader
const path = require('path'), { png } = require('./sheet.js');
const OUT = path.join(__dirname, '../../assets/textures/comic'), SIZE = 1024, TILE = 16, M = TILE / SIZE, REACH = 0.07;
const clamp = (x, a, b) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t;
let seed = 7; const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const h2 = (x, y) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
function noise(x, y, per) { const w = k => ((k % per) + per) % per, i = Math.floor(x), j = Math.floor(y), a = x - i, b = y - j, s = t => t * t * (3 - 2 * t); return mix(mix(h2(w(i), w(j)), h2(w(i + 1), w(j)), s(a)), mix(h2(w(i), w(j + 1)), h2(w(i + 1), w(j + 1)), s(a)), s(b)); }

class Tile {
	constructor() { this.d = new Float32Array(SIZE * SIZE).fill(-REACH); this.tone = new Float32Array(SIZE * SIZE); }
	stroke(P, W) {
		for (let i = 0; i + 1 < P.length; i++) {
			const [ax, ay] = P[i], [bx, by] = P[i + 1], r = Math.max(W[i], W[i + 1]) + REACH, dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy + 1e-9;
			for (let y = Math.floor((Math.min(ay, by) - r) / M); y <= (Math.max(ay, by) + r) / M; y++) for (let x = Math.floor((Math.min(ax, bx) - r) / M); x <= (Math.max(ax, bx) + r) / M; x++) {
				const px = (x + 0.5) * M - ax, py = (y + 0.5) * M - ay, t = clamp((px * dx + py * dy) / l, 0, 1), v = mix(W[i], W[i + 1], t) - Math.hypot(px - dx * t, py - dy * t), k = (((y % SIZE) + SIZE) % SIZE) * SIZE + (((x % SIZE) + SIZE) % SIZE);
				if (v > this.d[k]) this.d[k] = v;
			}
		}
	}
	// by hand: it wavers, presses harder here and there, and lets go for a moment
	line(a, b, w) { const L = Math.hypot(b[0] - a[0], b[1] - a[1]), n = Math.max(2, Math.ceil(L / 0.25)), P = [], W = [], o = rnd() * 99; for (let i = 0; i <= n; i++) { const t = i / n, j = (noise(t * L * 1.3 + o, 3, 64) - 0.5) * 0.07; P.push([mix(a[0], b[0], t) + j * (b[1] - a[1]) / L, mix(a[1], b[1], t) + j * (b[0] - a[0]) / L]); W.push(w * clamp(noise(t * L * 0.9 + o, 9, 64) * 1.9 - 0.12, 0, 1.25)); } this.stroke(P, W); }
	flick(x, y, way, long, w) { const P = [], W = []; const bend = (rnd() - 0.5) * 0.6; for (let i = 0; i <= 5; i++) { const t = i / 5; P.push([x, y]); W.push(w * Math.pow(1 - t, 0.75)); x += Math.cos(way + bend * t) * long / 5; y += Math.sin(way + bend * t) * long / 5; } this.stroke(P, W); }
	crack(x, y, way, long, w, deep = 0) { const P = [[x, y]], W = [w], to = way; let gone = 0; while (gone < long) { const s = 0.28 * (0.4 + 1.2 * rnd()); way = mix(way, to, 0.45) + (rnd() - 0.5) * 1.5; x += Math.cos(way) * s; y += Math.sin(way) * s; gone += s; P.push([x, y]); W.push(Math.max(0.004, w * Math.pow(Math.max(0, 1 - gone / long), 0.7) * (0.6 + 0.8 * rnd()))); if (deep < 2 && rnd() < 0.15) this.crack(x, y, way + (rnd() < 0.5 ? 1 : -1) * (0.5 + rnd() * 0.7), (long - gone) * 0.5, W[W.length - 1] * 0.7, deep + 1); } this.stroke(P, W); }
	// a block of stone: its joints, a shadow of flicks in one corner, a chip, its own paint
	block(x, y, w, h, thick, paint) {
		this.line([x, y], [x + w, y], thick); this.line([x, y], [x, y + h], thick * 0.9);
		if (rnd() < 0.55) { const n = 3 + Math.floor(rnd() * 5); for (let i = 0; i < n; i++) this.flick(x + w - 0.03 - i * 0.02, y + h - 0.12 - i * (0.10 + rnd() * 0.05), Math.PI + 0.5, 0.25 + rnd() * 0.45, 0.022 + rnd() * 0.012); }
		if (rnd() < 0.35) { const s = 0.12 + rnd() * 0.22; this.stroke([[x, y + s], [x + s * 0.4, y + s * 0.5], [x + s, y]], [0.02, 0.05, 0.02]); this.stroke([[x, y], [x + s * 0.4, y + s * 0.3]], [0.06, 0.02]); }
		const x0 = Math.round(x / M), x1 = Math.round((x + w) / M), y0 = Math.round(y / M), y1 = Math.round((y + h) / M); for (let j = y0; j < y1; j++) for (let i = x0; i < x1; i++) this.tone[(((j % SIZE) + SIZE) % SIZE) * SIZE + (((i % SIZE) + SIZE) % SIZE)] = paint;
	}
	save(name, down) {
		const rgb = Buffer.alloc(SIZE * SIZE * 3); let black = 0;
		for (let y = 0; y < SIZE; y++) for (let x = 0; x < SIZE; x++) {
			const k = y * SIZE + x, X = x * M, Y = y * M, wear = noise(X * 0.5, Y * 0.5, 8) * 0.6 + noise(X * 2, Y * 2, 32) * 0.4; black += this.d[k] > 0;
			rgb[k * 3] = clamp(Math.round((clamp(this.d[k] / REACH, -1, 1) * 0.5 + 0.5) * 255), 0, 255);
// (the strokes: dabs of a brush, each its own strength, 12 cm wide, 60 to 80 long; down the wall, slanting over the floor)
			const j = (noise(X, Y, 16) - 0.5) * 0.5, q = ((down ? X : (X + Y) * 0.5) + j) / 0.125, row = Math.floor(q), rows = down ? 128 : 64, R = ((row % rows) + rows) % rows, along = (down ? Y / 0.8 : (Y - X) * 0.5 / 0.8) + h2(R, 3) * 5, cells = down ? 20 : 10, c0 = Math.floor(along), C = i => h2(R * 7 + 1, (((i % cells) + cells) % cells) + 40), e = along - c0;
			const dab = mix(C(c0), C(c0 + 1), clamp((e - 0.72) / 0.28, 0, 1)), side = Math.abs(q - row - 0.5) * 2;
			rgb[k * 3 + 1] = clamp(Math.round((0.5 + (dab - 0.5) * 0.95 - (side - 0.5) * 0.12) * 255), 0, 255);
			rgb[k * 3 + 2] = clamp(Math.round((this.tone[k] + (wear - 0.5) * 0.75) * 255), 0, 255);
		}
		png(path.join(OUT, name + '.png'), SIZE, SIZE, rgb); console.log(name, (100 * black / SIZE / SIZE).toFixed(1) + '% black');
	}
}
{ // the floor: slabs in rows of two and four metres, worn, cracked, with stains that ran into the joints
	const t = new Tile(); let y = 0; for (const h of [4, 3, 4, 2, 3]) { let x = rnd() * 3; const end = x + TILE, w = [5, 4, 3, 4].sort(() => rnd() - 0.5); for (const v of w) { t.block(x, y, Math.min(v, end - x), h, 0.045, 0.42 + rnd() * 0.22); x += v; } y += h; }
	for (let i = 0; i < 9; i++) t.crack(rnd() * TILE, rnd() * TILE, rnd() * 6.28, 1.2 + rnd() * 3.5, 0.035);
	for (let i = 0; i < 60; i++) { const x = rnd() * TILE, y0 = rnd() * TILE, a = rnd() * 6.28; for (let k = 0; k < 2 + rnd() * 3; k++) t.flick(x + k * 0.09, y0 + k * 0.05, a, 0.12 + rnd() * 0.3, 0.014); }
	t.save('stone_floor', false);
}
{ // the wall: rows of blocks, wet streaks down it
	seed = 21; const t = new Tile(); let y = 0; for (let r = 0; r < 10; r++) { const h = r % 5 === 2 ? 2.0 : 1.5; let x = (r % 2) * 1.6 + rnd() * 0.6; const end = x + TILE; while (x < end - 0.1) { let v = 2.2 + Math.floor(rnd() * 3) * 0.8; if (end - x - v < 1.6) v = end - x; t.block(x, y, v, h, 0.038, 0.40 + rnd() * 0.25); x += v; } y += h; }
	for (let i = 0; i < 7; i++) t.crack(rnd() * TILE, rnd() * TILE, 1.2 + rnd() * 0.8, 1 + rnd() * 3, 0.03);
	for (let i = 0; i < 46; i++) t.flick(rnd() * TILE, rnd() * TILE, Math.PI / 2 + (rnd() - 0.5) * 0.06, 0.8 + rnd() * 3.2, 0.018 + rnd() * 0.030);
	t.save('stone_wall', true);
}
