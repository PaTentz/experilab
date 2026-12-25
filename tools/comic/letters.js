// The letters of the comic look, drawn by hand with a pen: assets/fonts/comic.ttf (what people say, your answers, the E) and comic_loud.ttf (the words
// written in CAPITALS, and names: a thicker pen, leaning).
//   node tools/comic/letters.js         then let Godot read them again:  "$GODOT" --headless --path . --import
// Small letters are smaller capitals, as in a comic. So a line keeps its capitals where they were written.
//
// Change a letter: its strokes, one after another, as the pen goes. "M x y" sets the pen down, "L x y" a straight line, "Q x y x y" a bend round the first
// point, "C ..." one with two. The line the letters stand on is 0, the top of a capital 100. First its width.

const fs = require("fs");
const path = require("path");

const OUT = path.join(__dirname, "../../assets/fonts");
const EM = 1000;
const TALL = 7;          // a capital is 700 high
const SMALL = 0.84;      // small letters against the capitals
const STEP = 7;          // the grid a letter's edge is found on: less = finer, and a bigger file
const APART = 78;        // the room between two letters
const SPACE = 300;

const CAPS = {
	A: [78, "M 3 -1 Q 20 48 39 101", "M 39 101 Q 57 50 76 -2", "M 15 33 Q 38 38 63 34"],
	B: [64, "M 9 100 Q 6 50 9 0", "M 3 97 C 42 106 62 92 56 73 C 52 57 34 53 12 52", "M 12 52 C 46 55 67 46 64 25 C 61 3 36 -4 4 1"],
	C: [66, "M 63 83 C 52 105 27 105 14 81 C 0 55 4 17 27 3 C 41 -5 56 2 66 15"],
	D: [73, "M 9 99 Q 7 50 9 1", "M 2 97 C 44 106 75 82 72 47 C 70 13 40 -5 3 2"],
	E: [57, "M 9 99 Q 6 50 9 1", "M 8 98 Q 30 101 55 99", "M 8 53 Q 26 55 47 54", "M 9 2 Q 32 -1 58 3"],
	F: [55, "M 9 99 Q 7 50 8 -3", "M 8 98 Q 30 101 56 100", "M 8 52 Q 26 54 46 53"],
	G: [73, "M 63 85 C 49 106 25 104 12 79 C 0 53 6 15 28 3 C 45 -5 61 4 66 16", "M 40 45 Q 55 47 71 45", "M 67 45 Q 68 22 66 -2"],
	H: [72, "M 8 101 Q 6 50 8 -1", "M 64 102 Q 67 50 65 -2", "M 8 51 Q 36 55 66 52"],
	I: [44, "M 23 99 Q 21 50 22 1", "M 3 98 Q 22 101 42 99", "M 2 2 Q 22 -1 43 2"],
	J: [58, "M 41 98 Q 44 50 42 25 C 39 -4 14 -7 3 17", "M 20 97 Q 40 100 60 99"],
	K: [66, "M 9 101 Q 7 50 9 -1", "M 60 100 Q 38 70 10 45", "M 23 57 Q 42 32 65 -2"],
	L: [54, "M 9 101 Q 6 50 8 3", "M 8 3 Q 30 -2 55 4"],
	M: [92, "M 6 -1 Q 10 50 18 100", "M 18 100 Q 31 64 46 28", "M 46 28 Q 60 66 73 101", "M 73 101 Q 82 50 86 -2"],
	N: [74, "M 8 -1 Q 7 50 9 100", "M 9 100 Q 36 52 65 1", "M 65 1 Q 68 50 66 103"],
	O: [79, "M 43 101 C 14 104 1 76 4 47 C 7 15 23 -3 43 0 C 67 3 78 26 76 52 C 74 81 60 103 35 99"],
	P: [61, "M 9 100 Q 7 50 9 -3", "M 2 96 C 42 107 64 92 60 69 C 57 48 34 43 9 45"],
	Q: [81, "M 43 101 C 14 104 1 76 4 47 C 7 15 23 -3 43 0 C 67 3 78 26 76 52 C 74 81 60 103 35 99", "M 49 26 Q 62 8 83 -11"],
	R: [67, "M 9 100 Q 7 50 9 -2", "M 2 96 C 42 107 62 92 58 71 C 55 52 34 47 9 48", "M 30 48 Q 47 23 67 -2"],
	S: [61, "M 56 85 C 46 104 13 106 9 80 C 7 58 57 58 58 28 C 58 -5 15 -7 2 15"],
	T: [66, "M 34 98 Q 31 50 33 -2", "M 0 96 Q 32 101 67 99"],
	U: [70, "M 8 101 C 5 60 3 32 12 14 C 22 -5 48 -6 58 13 C 66 32 63 64 63 102"],
	V: [69, "M 2 101 Q 19 50 34 0", "M 34 0 Q 51 50 68 102"],
	W: [99, "M 2 101 Q 12 50 25 1", "M 25 1 Q 38 40 49 77", "M 49 77 Q 61 40 73 0", "M 73 0 Q 87 50 97 102"],
	X: [68, "M 4 101 Q 32 52 65 -1", "M 63 102 Q 34 50 2 -2"],
	Y: [66, "M 2 101 Q 15 74 34 49", "M 65 102 Q 48 74 34 49", "M 34 49 Q 33 24 32 -3"],
	Z: [63, "M 5 97 Q 34 100 60 99", "M 60 99 Q 32 50 3 2", "M 3 2 Q 34 -1 64 4"],
};

// The small ones that aren't just the big ones smaller: an "i" and a "j" have no bars, a "y" is one long stroke, and so on.
const LOWER = {
	i: [17, "M 9 101 Q 7 50 9 -1"],
	j: [46, "M 40 101 Q 43 50 40 26 C 37 -5 13 -7 3 18"],
	a: [76, "M 2 -2 Q 22 50 40 101", "M 38 101 Q 54 52 75 -1", "M 14 32 Q 36 35 64 34"],
	e: [55, "M 52 98 Q 30 101 8 98", "M 8 98 Q 5 50 8 2", "M 8 52 Q 24 54 45 52", "M 8 2 Q 32 -1 56 2"],
	y: [65, "M 3 101 Q 14 72 35 48", "M 65 102 Q 45 50 18 -3"],
	t: [62, "M 31 98 Q 33 50 31 -2", "M 0 98 Q 32 100 64 98"],
	s: [57, "M 53 87 C 40 104 11 104 9 79 C 8 60 54 57 55 28 C 55 -4 15 -6 2 13"],
	r: [64, "M 9 100 Q 6 50 8 -2", "M 3 97 C 40 105 60 92 56 72 C 53 54 34 49 8 49", "M 28 49 Q 46 24 65 -1"],
	o: [77, "M 38 101 C 12 101 2 72 4 46 C 6 16 22 -1 40 0 C 64 1 75 28 73 54 C 71 82 58 102 34 101"],
	n: [72, "M 8 -2 Q 9 50 8 100", "M 8 100 Q 34 54 64 0", "M 64 0 Q 65 50 65 102"],
};

const SIGNS = {
	"0": [66, "M 35 101 C 11 102 3 74 4 48 C 5 17 18 -2 35 0 C 56 2 64 27 62 52 C 60 82 50 102 30 100"],
	"1": [30, "M 4 78 Q 15 88 21 101", "M 21 101 Q 19 50 20 -1"],
	"2": [60, "M 5 78 C 11 106 54 106 53 76 C 52 52 22 30 3 2", "M 3 2 Q 30 -1 60 3"],
	"3": [59, "M 5 88 C 18 106 52 105 50 78 C 49 58 34 53 18 53", "M 18 53 C 45 55 60 44 57 25 C 54 -5 16 -7 2 14"],
	"4": [66, "M 43 101 Q 22 66 3 35", "M 3 35 Q 34 32 67 36", "M 46 101 Q 48 50 46 -2"],
	"5": [59, "M 53 99 Q 32 101 12 98", "M 12 98 Q 10 76 8 56", "M 8 56 C 30 67 60 58 57 30 C 54 -5 16 -7 2 12"],
	"6": [61, "M 51 99 C 22 84 3 54 5 28 C 8 -5 56 -7 57 26 C 58 56 20 58 7 33"],
	"7": [57, "M 3 97 Q 30 100 57 99", "M 57 99 Q 36 50 21 -2"],
	"8": [60, "M 31 53 C 8 60 5 100 31 101 C 56 100 53 62 31 53 C 1 44 1 0 31 -1 C 62 0 60 44 31 53"],
	"9": [60, "M 55 70 C 50 40 5 42 5 72 C 5 107 55 107 55 72 C 55 40 44 16 26 -2"],
	".": [12, "M 6 4 L 7 4 *1.18"],
	",": [16, "M 11 6 Q 11 -7 3 -19"],
	"…": [72, "M 6 4 L 7 4 *1.18", "M 36 4 L 37 4 *1.18", "M 66 4 L 67 4 *1.18"],
	"!": [15, "M 10 102 Q 8 64 8 35 *1.12", "M 7 4 L 8 4 *1.18"],
	"?": [52, "M 3 79 C 9 106 51 107 50 78 C 49 58 25 55 25 33", "M 24 4 L 25 4 *1.18"],
	"'": [13, "M 8 103 Q 8 90 4 76"],
	"\"": [32, "M 8 103 Q 8 90 5 76", "M 27 104 Q 27 90 24 77"],
	"-": [36, "M 2 42 Q 18 45 35 43"],
	"–": [52, "M 2 42 Q 26 45 51 43"],
	"—": [78, "M 2 42 Q 38 46 77 43"],
	":": [12, "M 6 14 L 7 14 *1.18", "M 7 58 L 8 58 *1.18"],
	";": [16, "M 11 14 Q 11 0 3 -12", "M 9 58 L 10 58 *1.18"],
	"(": [28, "M 27 110 C 4 82 3 18 25 -12"],
	")": [28, "M 3 110 C 25 82 27 18 4 -12"],
	"[": [28, "M 26 108 Q 14 107 6 108", "M 6 108 Q 4 50 6 -10", "M 6 -10 Q 15 -11 26 -10"],
	"]": [28, "M 3 108 Q 14 109 23 108", "M 23 108 Q 25 50 23 -10", "M 23 -10 Q 14 -11 3 -10"],
	"/": [44, "M 42 106 Q 24 50 3 -8"],
	"*": [42, "M 21 104 Q 20 82 21 60", "M 3 94 Q 21 83 39 71", "M 39 95 Q 21 82 3 70"],
	"%": [82, "M 74 102 Q 42 50 9 -2", "M 20 100 C 2 100 2 62 20 62 C 38 62 38 100 18 100", "M 64 38 C 46 38 46 0 64 0 C 82 0 82 38 62 38"],
	"$": [61, "M 56 82 C 46 98 13 100 9 77 C 7 58 57 58 58 30 C 58 2 15 0 2 18", "M 32 112 Q 30 50 31 -13"],
	"&": [74, "M 72 -1 C 44 26 14 66 16 84 C 19 106 50 102 46 80 C 42 60 5 50 5 24 C 7 -7 48 -5 66 42"],
	"+": [50, "M 25 72 Q 24 48 25 22", "M 1 47 Q 25 49 49 47"],
	"=": [48, "M 2 60 Q 24 62 46 60", "M 2 34 Q 24 36 47 34"],
	"#": [70, "M 26 98 Q 20 50 16 2", "M 54 98 Q 48 50 44 2", "M 4 66 Q 34 69 67 67", "M 1 34 Q 34 37 64 34"],
	"_": [60, "M 0 -8 Q 30 -6 60 -8"],
	"<": [48, "M 46 82 Q 24 64 4 48", "M 4 48 Q 26 30 47 14"],
	">": [48, "M 3 82 Q 26 64 45 48", "M 45 48 Q 24 30 3 14"],
};
SIGNS["’"] = SIGNS["'"];
SIGNS["‘"] = [13, "M 5 103 Q 4 90 8 76"];
SIGNS["”"] = SIGNS["\""];
SIGNS["“"] = [32, "M 5 103 Q 4 90 8 76", "M 24 104 Q 23 90 27 77"];
SIGNS["|"] = [16, "M 8 110 Q 7 50 8 -14"];

// ---------------------------------------------------------------- the pen

/** Luck that is the same every time. */
function luck(seed) {
	let s = (seed * 2654435761) >>> 0;
	return () => { s = (Math.imul(s ^ (s >>> 15), 2246822519) + 0x9e3779b9) >>> 0; return s / 2 ** 32; };
}

/** The points a stroke goes through, and how thick it is there (1 = the pen). */
function walk(stroke) {
	const words = stroke.trim().split(/\s+/);
	let thick = 1;
	if (words[words.length - 1][0] === "*") thick = Number(words.pop().slice(1));
	const out = [];
	let at = [0, 0], i = 0;
	const next = () => [Number(words[i++]), Number(words[i++])];
	while (i < words.length) {
		const what = words[i++];
		if (what === "M") { at = next(); out.push(at); continue; }
		const from = at;
		const by = what === "L" ? [next()] : what === "Q" ? [next(), next()] : [next(), next(), next()];
		const pts = [from, ...by];
		for (let k = 1; k <= 14; k++) {   // (each bend by halving between its points: de Casteljau)
			let row = pts;
			while (row.length > 1) row = row.slice(1).map((p, n) => [row[n][0] + (p[0] - row[n][0]) * k / 14, row[n][1] + (p[1] - row[n][1]) * k / 14]);
			out.push(row[0]);
		}
		at = by[by.length - 1];
	}
	const n = out.length - 1;
	return out.map((p, k) => [p[0], p[1], thick * (k === 0 ? 1.02 : 1.04 - 0.14 * (k / n) ** 2)]);   // (pressed down where it starts, lighter as it lifts)
}

/** One letter as closed lines, in the font's own units. `size`: of a capital; `pen`: half its thickness; `lean`: sideways per unit up. */
function draw(strokes, size, pen, lean, seed) {
	const rnd = luck(seed + 7);
	const turn = (rnd() - 0.5) * 0.045, push = (rnd() - 0.5) * 2;
	const lines = strokes.map((s) => walk(s).map(([x, y, w]) => {
		const X = (x + turn * (y - 50)) * TALL * size, Y = (y + push * 0.6 - turn * (x - 35)) * TALL * size;
		return [X + Y * lean, Y, w * pen];
	}));
	// How far a spot is from the ink (minus = in it). The pen's tip is a slanted oval: lines down are thicker than lines across.
	const c = Math.cos(0.5), s = Math.sin(0.5), flat = 1.22;
	const far = (px, py) => {
		let best = 1e9;
		for (const line of lines) for (let k = 0; k < line.length - (line.length > 1 ? 1 : 0); k++) {
			const a = line[k], b = line[Math.min(k + 1, line.length - 1)];
			const tip = (x, y) => [x * c + y * s, (-x * s + y * c) * flat];
			const [ax, ay] = tip(a[0], a[1]), [bx, by] = tip(b[0], b[1]), [qx, qy] = tip(px, py);
			const dx = bx - ax, dy = by - ay, long = dx * dx + dy * dy;
			const t = long > 0 ? Math.max(0, Math.min(1, ((qx - ax) * dx + (qy - ay) * dy) / long)) : 0;
			best = Math.min(best, Math.hypot(qx - ax - dx * t, qy - ay - dy * t) - (a[2] + (b[2] - a[2]) * t));
		}
		return best + Math.sin(px * 0.031 + seed) * Math.cos(py * 0.027 + seed * 1.7) * 2.4;   // (ink is never quite even)
	};
	const all = lines.flat();
	const x0 = Math.floor(Math.min(...all.map((p) => p[0])) - pen * 1.6), x1 = Math.max(...all.map((p) => p[0])) + pen * 1.6;
	const y0 = Math.floor(Math.min(...all.map((p) => p[1])) - pen * 1.6), y1 = Math.max(...all.map((p) => p[1])) + pen * 1.6;
	const nx = Math.ceil((x1 - x0) / STEP) + 1, ny = Math.ceil((y1 - y0) / STEP) + 1;
	const f = [];
	for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) f.push(far(x0 + i * STEP, y0 + j * STEP));
	return edges(f, nx, ny).map((ring) => thin(ring.map(([i, j]) => [x0 + i * STEP, y0 + j * STEP]), 1.1)).filter((r) => r.length > 3);
}

/** The lines where `f` goes through 0 on a grid, joined into rings, the ink on their right (as a TrueType font wants it). */
function edges(f, nx, ny) {
	const next = new Map();
	const key = (p) => p[2];
	const cut = (i, j, k, l) => {   // where it's 0 between two corners
		const a = f[j * nx + i], b = f[l * nx + k], t = a / (a - b);
		const flip = i > k || j > l;
		return [i + (k - i) * t, j + (l - j) * t, flip ? `${k},${l},${i},${j}` : `${i},${j},${k},${l}`];
	};
	for (let j = 0; j < ny - 1; j++) for (let i = 0; i < nx - 1; i++) {
		const corner = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]];
		const inside = corner.map(([x, y]) => f[y * nx + x] < 0);
		const outs = [], ins = [];
		for (let e = 0; e < 4; e++) {
			const g = (e + 1) % 4;
			if (inside[e] === inside[g]) continue;
			const p = cut(...corner[e], ...corner[g]);
			(inside[e] ? outs : ins).push([p, e]);
		}
		// the ink's edge goes from where it leaves the ink to where it comes back in
		if (outs.length === 1) next.set(key(ins[0][0]), [ins[0][0], outs[0][0]]);
		else if (outs.length === 2) for (const [p, e] of ins) {
			const q = outs.find(([, g]) => g === (e + 1) % 4);
			next.set(key(p), [p, q[0]]);
		}
	}
	const rings = [];
	while (next.size) {
		const [first] = next.keys();
		const ring = [];
		let k = first;
		while (next.has(k)) {
			const [p, q] = next.get(k);
			next.delete(k);
			ring.push([p[0], p[1]]);
			k = key(q);
		}
		if (ring.length > 6) rings.push(ring);
	}
	return rings.map(clockwise(f));
}

/** Rings as they come are all the same way round their ink; the sum over all of them is the ink's own area, so it only has to be the right sign. */
function clockwise() {
	return (r) => r;
}

const area = (r) => r.reduce((s, p, i) => { const q = r[(i + 1) % r.length]; return s + p[0] * q[1] - q[0] * p[1]; }, 0) / 2;

/** Fewer points where a line is nearly straight. */
function thin(ring, most) {
	const keep = (a, b) => {
		let worst = 0, at = -1;
		const [ax, ay] = ring[a], [bx, by] = ring[b % ring.length], long = Math.hypot(bx - ax, by - ay) || 1;
		for (let i = a + 1; i < b; i++) {
			const d = Math.abs((bx - ax) * (ay - ring[i][1]) - (ax - ring[i][0]) * (by - ay)) / long;
			if (d > worst) { worst = d; at = i; }
		}
		return worst > most ? [...keep(a, at), ...keep(at, b)] : [ring[a]];
	};
	const half = ring.length >> 1;
	return [...keep(0, half), ...keep(half, ring.length)].map(([x, y]) => [Math.round(x), Math.round(y)]);
}

// ---------------------------------------------------------------- the font

/** Every letter: [code, its rings, how wide]. */
function letters(pen, lean) {
	const out = [];
	const put = (sign, [, ...strokes], size, thick) => {
		const code = sign.codePointAt(0);
		const rings = draw(strokes, size, thick, lean, code);
		if (rings.reduce((s, r) => s + area(r), 0) > 0) rings.forEach((r) => r.reverse());
		const xs = rings.flat().map((p) => p[0]), left = Math.min(...xs), right = Math.max(...xs);
		rings.forEach((r) => r.forEach((p) => { p[0] += Math.round(APART / 2 - left); }));
		out.push({ code, rings, wide: Math.round(right - left + APART) });
	};
	for (const [c, l] of Object.entries(CAPS)) {
		put(c, l, 1, pen);
		put(c.toLowerCase(), LOWER[c.toLowerCase()] ?? l, SMALL, pen * 0.94);
	}
	for (const [c, l] of Object.entries(SIGNS)) put(c, l, /[0-9$%&#]/.test(c) ? 0.94 : 0.9, pen * 0.96);
	out.push({ code: 32, rings: [], wide: SPACE }, { code: 0xa0, rings: [], wide: SPACE });
	return out;
}

/** Pairs that need to stand closer (A V, T o) or further apart, by the room there really is between them. */
function pairs(all) {
	const ROW = 40, LOW = -60, HIGH = 760, rows = Math.ceil((HIGH - LOW) / ROW);
	const sides = all.map((g) => {
		const l = Array(rows).fill(null), r = Array(rows).fill(null);
		for (const ring of g.rings) ring.forEach((p, i) => {
			const q = ring[(i + 1) % ring.length];
			for (let k = 0; k <= 4; k++) {
				const x = p[0] + (q[0] - p[0]) * k / 4, n = Math.floor((p[1] + (q[1] - p[1]) * k / 4 - LOW) / ROW);
				if (n < 0 || n >= rows) continue;
				l[n] = l[n] === null ? x : Math.min(l[n], x);
				r[n] = r[n] === null ? g.wide - x : Math.min(r[n], g.wide - x);
			}
		});
		return [l, r];
	});
	const out = [];
	const letter = (c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || [46, 44, 39, 0x2019, 33, 63].includes(c);
	all.forEach((a, i) => all.forEach((b, j) => {
		if (!letter(a.code) || !letter(b.code) || !a.rings.length || !b.rings.length) return;
		let least = 1e9, sum = 0, n = 0;
		for (let k = 0; k < rows; k++) {
			const ra = sides[i][1][k], lb = sides[j][0][k];
			if (ra === null && lb === null) continue;
			const gap = Math.min((ra ?? 170) + (lb ?? 170), 210);
			least = Math.min(least, gap);
			sum += gap;
			n++;
		}
		const by = Math.max(-0.75 * least + 18, Math.min(14, (APART * 1.5 - sum / n) * 0.62));
		if (Math.abs(by) >= 7) out.push([i, j, Math.round(by)]);
	}));
	return out;
}

const u16 = (n) => { const b = Buffer.alloc(2); b.writeUInt16BE(n & 0xffff); return b; };
const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32BE(n >>> 0); return b; };
const join = (list) => Buffer.concat(list);
const whole = (b) => (b.length % 4 ? Buffer.concat([b, Buffer.alloc(4 - (b.length % 4))]) : b);
const power = (n) => Math.floor(Math.log2(n));
const sum = (b) => { b = whole(b); let s = 0; for (let i = 0; i < b.length; i += 4) s = (s + b.readUInt32BE(i)) >>> 0; return s; };

/** A TrueType font out of them. */
function font(name, all) {
	all.sort((a, b) => a.code - b.code);
	all.unshift({ code: -1, wide: 500, rings: [[[60, 0], [60, 700], [440, 700], [440, 0]], [[120, 60], [380, 60], [380, 640], [120, 640]]] });   // (a sign it doesn't have)
	const shapes = [], starts = [0];
	let at = 0, points = 0, contours = 0;
	const box = [0, 0, 0, 0];
	for (const g of all) {
		const pts = g.rings.flat();
		g.left = pts.length ? Math.min(...pts.map((p) => p[0])) : 0;
		if (pts.length) {
			const b = [g.left, Math.min(...pts.map((p) => p[1])), Math.max(...pts.map((p) => p[0])), Math.max(...pts.map((p) => p[1]))];
			[0, 1].forEach((i) => { box[i] = Math.min(box[i], b[i]); });
			[2, 3].forEach((i) => { box[i] = Math.max(box[i], b[i]); });
			let x = 0, y = 0, end = -1;
			const xs = [], ys = [];
			for (const [px, py] of pts) { xs.push(u16(px - x)); ys.push(u16(py - y)); x = px; y = py; }
			const shape = whole(join([u16(g.rings.length), ...b.map(u16), ...g.rings.map((r) => u16(end += r.length)), u16(0), Buffer.alloc(pts.length, 1), ...xs, ...ys]));
			shapes.push(shape);
			at += shape.length;
			points = Math.max(points, pts.length);
			contours = Math.max(contours, g.rings.length);
		}
		starts.push(at);
	}
	const count = all.length;
	const runs = [];   // which code is which sign: stretches of codes that follow each other
	all.forEach((g, i) => {
		if (g.code < 0) return;
		const last = runs[runs.length - 1];
		if (last && g.code === last.to + 1 && i - g.code === last.by) last.to = g.code;
		else runs.push({ from: g.code, to: g.code, by: i - g.code });
	});
	runs.push({ from: 0xffff, to: 0xffff, by: 1 });
	const near = 2 * 2 ** power(runs.length);
	const codes = join([u16(4), u16(16 + 8 * runs.length), u16(0), u16(runs.length * 2), u16(near), u16(Math.log2(near / 2)), u16(runs.length * 2 - near),
		...runs.map((r) => u16(r.to)), u16(0), ...runs.map((r) => u16(r.from)), ...runs.map((r) => u16(r.by)), ...runs.map(() => u16(0))]);
	const called = [[1, name], [2, "Regular"], [4, name], [6, name.replace(/ /g, "")]].map(([id, text]) => [id, Buffer.from(text, "utf16le").swap16()]);
	let far = 0;
	const names = called.map(([id, b]) => { far += b.length; return join([u16(3), u16(1), u16(0x409), u16(id), u16(b.length), u16(far - b.length)]); });
	const none = (n) => Array(n).fill(u16(0));
	const UP = 850, DOWN = 190, widest = Math.max(...all.map((g) => g.wide));
	const tables = {
		"OS/2": join([u16(4), u16(520), u16(400), u16(5), u16(0), ...none(10), u16(0), Buffer.alloc(10), u32(3), u32(0), u32(0), u32(0), Buffer.from("EXPL"), u16(64), u16(32),
			u16(0xffff), u16(UP), u16(-DOWN), u16(0), u16(UP), u16(DOWN), u32(1), u32(0), u16(570), u16(700), u16(0), u16(32), u16(1)]),
		cmap: join([u16(0), u16(1), u16(3), u16(1), u32(12), codes]),
		glyf: join(shapes),
		head: join([u32(0x10000), u32(0x10000), u32(0), u32(0x5f0f3cf5), u16(0xb), u16(EM), u32(0), u32(0), u32(0), u32(0), ...box.map(u16), u16(0), u16(8), u16(2), u16(1), u16(0)]),
		hhea: join([u32(0x10000), u16(UP), u16(-DOWN), u16(0), u16(widest), u16(0), u16(0), u16(box[2]), u16(1), u16(0), u16(0), u32(0), u32(0), u16(0), u16(count)]),
		hmtx: join(all.flatMap((g) => [u16(g.wide), u16(g.left)])),
		loca: join(starts.map(u32)),
		maxp: join([u32(0x10000), u16(count), u16(points), u16(contours), u16(0), u16(0), u16(2), ...none(8)]),
		name: join([u16(0), u16(names.length), u16(6 + 12 * names.length), ...names, ...called.map((c) => c[1])]),
		post: join([u32(0x30000), u32(0), u16(-100), u16(50), ...Array(5).fill(u32(0))]),
	};
	const close = pairs(all);
	const reachK = 6 * 2 ** power(close.length);
	tables.kern = join([u16(0), u16(1), u16(0), u16(14 + 6 * close.length), u16(1), u16(close.length), u16(reachK), u16(power(close.length)), u16(6 * close.length - reachK), ...close.flat().map(u16)]);
	const order = Object.keys(tables).sort();
	let start = 12 + 16 * order.length, headAt = 0;
	const list = [];
	for (const t of order) {
		if (t === "head") headAt = start;
		list.push(join([Buffer.from(t.padEnd(4)), u32(sum(tables[t])), u32(start), u32(tables[t].length)]));
		start += whole(tables[t]).length;
	}
	const reach = 16 * 2 ** power(order.length);
	const file = join([u32(0x10000), u16(order.length), u16(reach), u16(power(order.length)), u16(order.length * 16 - reach), ...list, ...order.map((t) => whole(tables[t]))]);
	file.writeUInt32BE((0xb1b0afba - sum(file)) >>> 0, headAt + 8);
	return file;
}

const out = process.argv[2] ?? OUT;
for (const [file, name, pen, lean] of [["comic", "Comic Hand", 54, 0.045], ["comic_loud", "Comic Hand Loud", 73, 0.17]]) {
	const all = letters(pen, lean);
	const made = font(name, all);
	fs.writeFileSync(path.join(out, file + ".ttf"), made);
	console.log(file + ".ttf", all.length, "signs", Math.round(made.length / 1024), "KB");
}
