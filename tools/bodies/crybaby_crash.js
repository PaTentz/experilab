// The cracks a crybaby leaves in the floor where you brought it down, seen from above: broad black strokes from the middle out, thin where they end, with branches and a few that run across.
// node tools/bodies/crybaby_crash.js writes assets/textures/comic/crybaby_crash.png (CrybabyMover: Crash Picture).
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const SIZE = 1024;
let seed = 41;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }, between = (a, b) => a + (b - a) * rnd();
const strokes = [];   // [x, y, how wide there, x, y, how wide there], from -1 to 1

// A crack from (x, y) that way: short straight bits, each turned a little, thinner and thinner.
function crack(x, y, way, long, wide, branches) {
	const start = way;
	for (let gone = 0; gone < long;) {
		const step = Math.min(between(0.06, 0.15), long - gone), w0 = wide * (1 - gone / long), w1 = wide * (1 - (gone + step) / long);
		way = start + (way - start) * 0.4 + between(-0.62, 0.62);
		const to = [x + Math.cos(way) * step, y + Math.sin(way) * step];
		strokes.push([x, y, w0, ...to, w1]);
		[x, y] = to; gone += step;
		if (branches > 0 && gone > long * 0.2 && gone < long * 0.8 && rnd() < 0.55) crack(x, y, start + (rnd() < 0.5 ? -1 : 1) * between(0.5, 1.1), long * between(0.22, 0.42), w1 * 0.75, branches - 1);
	}
}
const MANY = 9, ends = [];
for (let i = 0; i < MANY; i++) { const a = (i + between(-0.28, 0.28)) / MANY * Math.PI * 2; ends.push(a); crack(0, 0, a, between(0.52, 0.90), between(0.017, 0.030), 2); }
// (what runs across from one to the next)
for (const r of [0.17, 0.36]) for (let i = 0; i < MANY; i++) if (rnd() < 0.7) { const a = ends[i], b = ends[(i + 1) % MANY] + (i === MANY - 1 ? Math.PI * 2 : 0), m = (a + b) / 2, k = r * between(0.86, 1.2), at = (t, q) => [Math.cos(t) * q, Math.sin(t) * q]; strokes.push([...at(a, r), 0.012, ...at(m, k), 0.007], [...at(m, k), 0.007, ...at(b, r), 0.011]); }

const px = Buffer.alloc(SIZE * SIZE * 4), soft = 1.4 / SIZE;
for (let i = 0; i < SIZE * SIZE; i++) { px[i * 4] = 8; px[i * 4 + 1] = 7; px[i * 4 + 2] = 12; }
for (const [ax, ay, aw, bx, by, bw] of strokes) {
	const far = Math.max(aw, bw) + 0.01, on = v => Math.max(0, Math.min(SIZE - 1, Math.round((v + 1) / 2 * SIZE))), l = (bx - ax) ** 2 + (by - ay) ** 2;
	for (let j = on(Math.min(ay, by) - far); j <= on(Math.max(ay, by) + far); j++) for (let i = on(Math.min(ax, bx) - far); i <= on(Math.max(ax, bx) + far); i++) {
		const x = (i + 0.5) / SIZE * 2 - 1, y = (j + 0.5) / SIZE * 2 - 1, t = Math.max(0, Math.min(1, ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / l));
		const off = Math.hypot(x - ax - (bx - ax) * t, y - ay - (by - ay) * t) - (aw + (bw - aw) * t), k = (j * SIZE + i) * 4 + 3;
		px[k] = Math.max(px[k], Math.round(255 * Math.max(0, Math.min(1, 0.5 - off / soft / 2))));
	}
}
const crc = b => { let c = ~0; for (const v of b) { c ^= v; for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xEDB88320 & -(c & 1)); } return ~c >>> 0; };
const chunk = (name, data) => { const b = Buffer.concat([Buffer.from(name), data]), out = Buffer.alloc(b.length + 8); out.writeUInt32BE(data.length, 0); b.copy(out, 4); out.writeUInt32BE(crc(b), b.length + 4); return out; };
const head = Buffer.alloc(13); head.writeUInt32BE(SIZE, 0); head.writeUInt32BE(SIZE, 4); head[8] = 8; head[9] = 6;
const lines = Buffer.alloc(SIZE * (SIZE * 4 + 1));
for (let j = 0; j < SIZE; j++) px.copy(lines, j * (SIZE * 4 + 1) + 1, j * SIZE * 4, (j + 1) * SIZE * 4);
fs.writeFileSync(path.join(__dirname, '../../assets/textures/comic/crybaby_crash.png'), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(lines, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
