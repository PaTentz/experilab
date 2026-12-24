// The letters of the pixel look (docs/pixel_look.md), written into three fonts: assets/fonts/pixel_thin.ttf (menus), pixel_strong.ttf (the HUD: every
// upright two dots wide) and pixel_signs.ttf (the style letter, its word and the big number, in finer dots: signs.json, read by signs.gd).
//   node tools/painted/letters.js         then let Godot read them again:  "$GODOT" --headless --path . --import
// Change a letter: its rows from the top down, "#" = a dot. Capitals are 8 dots high, small letters 6, two more under the line.

const fs = require("fs");
const path = require("path");

const OUT = path.join(__dirname, "../../assets/fonts");
const EM = 1200;          // 12 dots of 100 (PixelHud.TEXT)
const DOT = 100;
const OVER = 10;          // everything a hair to the right: a stroke's edge never falls on the middle of a pixel
const LINE = 800;         // the top row's upper edge, over the line the letters stand on

const LETTERS = {
	"0": ".###./#...#/#...#/#...#/#...#/#...#/#...#/.###.",
	"1": "..#../.##../..#../..#../..#../..#../..#../.###.",
	"2": ".###./#...#/....#/...#./..#../.#.../#..../#####",
	"3": ".###./#...#/....#/..##./....#/....#/#...#/.###.",
	"4": "...#./..##./.#.#./#..#./#####/...#./...#./...#.",
	"5": "#####/#..../#..../####./....#/....#/#...#/.###.",
	"6": ".###./#..../#..../####./#...#/#...#/#...#/.###.",
	"7": "#####/....#/...#./...#./..#../..#../.#.../.#...",
	"8": ".###./#...#/#...#/.###./#...#/#...#/#...#/.###.",
	"9": ".###./#...#/#...#/#...#/.####/....#/....#/.###.",
	"A": "..#../.#.#./#...#/#...#/#####/#...#/#...#/#...#",
	"B": "####./#...#/#...#/####./#...#/#...#/#...#/####.",
	"C": ".###./#...#/#..../#..../#..../#..../#...#/.###.",
	"D": "####./#...#/#...#/#...#/#...#/#...#/#...#/####.",
	"E": "####/#.../#.../###./#.../#.../#.../####",
	"F": "####/#.../#.../###./#.../#.../#.../#...",
	"G": ".###./#...#/#..../#..../#.###/#...#/#...#/.###.",
	"H": "#...#/#...#/#...#/#####/#...#/#...#/#...#/#...#",
	"I": "#/#/#/#/#/#/#/#",
	"J": "...#/...#/...#/...#/...#/...#/#..#/.##.",
	"K": "#...#/#..#./#.#../##.../##.../#.#../#..#./#...#",
	"L": "#.../#.../#.../#.../#.../#.../#.../####",
	"M": "#.....#/##...##/#.#.#.#/#..#..#/#.....#/#.....#/#.....#/#.....#",
	"N": "#...#/##..#/##..#/#.#.#/#.#.#/#..##/#..##/#...#",
	"O": ".####./#....#/#....#/#....#/#....#/#....#/#....#/.####.",
	"P": "####./#...#/#...#/#...#/####./#..../#..../#....",
	"Q": ".####./#....#/#....#/#....#/#....#/#..#.#/#...#./.###.#",
	"R": "####./#...#/#...#/####./#.#../#..#./#...#/#...#",
	"S": ".####/#..../#..../.###./....#/....#/....#/####.",
	"T": "#####/..#../..#../..#../..#../..#../..#../..#..",
	"U": "#...#/#...#/#...#/#...#/#...#/#...#/#...#/.###.",
	"V": "#...#/#...#/#...#/#...#/.#.#./.#.#./..#../..#..",
	"W": "#.....#/#.....#/#.....#/#..#..#/#..#..#/#.#.#.#/##...##/#.....#",
	"X": "#...#/#...#/.#.#./..#../..#../.#.#./#...#/#...#",
	"Y": "#...#/#...#/.#.#./.#.#./..#../..#../..#../..#..",
	"Z": "#####/....#/...#./..#../..#../.#.../#..../#####",
	"a": "//.###./....#/.####/#...#/#...#/.####",
	"b": "#..../#..../####./#...#/#...#/#...#/#...#/####.",
	"c": "//.###/#.../#.../#.../#.../.###",
	"d": "....#/....#/.####/#...#/#...#/#...#/#...#/.####",
	"e": "//.###./#...#/#####/#..../#..../.###.",
	"f": ".##/#../###/#../#../#../#../#..",
	"g": "//.####/#...#/#...#/#...#/#...#/.####/....#/.###.",
	"h": "#..../#..../####./#...#/#...#/#...#/#...#/#...#",
	"i": "#/./#/#/#/#/#/#",
	"j": ".#/../.#/.#/.#/.#/.#/.#/.#/#.",
	"k": "#.../#.../#..#/#.#./##../#.#./#..#/#..#",
	"l": "#/#/#/#/#/#/#/#",
	"m": "//###.##./#..#..#/#..#..#/#..#..#/#..#..#/#..#..#",
	"n": "//####./#...#/#...#/#...#/#...#/#...#",
	"o": "//.###./#...#/#...#/#...#/#...#/.###.",
	"p": "//####./#...#/#...#/#...#/#...#/####./#..../#....",
	"q": "//.####/#...#/#...#/#...#/#...#/.####/....#/....#",
	"r": "//#.##/##../#.../#.../#.../#...",
	"s": "//.###/#.../.##./...#/...#/###.",
	"t": ".#./.#./###/.#./.#./.#./.#./..#",
	"u": "//#...#/#...#/#...#/#...#/#...#/.####",
	"v": "//#...#/#...#/#...#/.#.#./.#.#./..#..",
	"w": "//#.....#/#..#..#/#..#..#/#..#..#/#.#.#.#/.#...#.",
	"x": "//#...#/.#.#./..#../..#../.#.#./#...#",
	"y": "//#...#/#...#/#...#/#...#/#...#/.####/....#/.###.",
	"z": "//####/...#/..#./.#../#.../####",
	".": "///////#",
	",": "///////.#/#.",
	":": "///#/./././#",
	";": "///.#/../../../.#/#.",
	"!": "#/#/#/#/#/./#/#",
	"?": ".###./#...#/....#/...#./..#../...../..#../..#..",
	"'": "#/#",
	"\"": "#.#/#.#",
	"-": "////###",
	"+": "///..#../..#../#####/..#../..#..",
	"=": "///####/..../####",
	"/": "...#/...#/..#./..#./.#../.#../#.../#...",
	"\\": "#.../#.../.#../.#../..#./..#./...#/...#",
	"(": ".#/#./#./#./#./#./#./.#",
	")": "#./.#/.#/.#/.#/.#/.#/#.",
	"[": "##/#./#./#./#./#./#./##",
	"]": "##/.#/.#/.#/.#/.#/.#/##",
	"<": "//..#/.#./#../.#./..#",
	">": "//#../.#./..#/.#./#..",
	"%": "##..#/##..#/...#./..#../..#../.#.../#..##/#..##",
	"&": ".##../#..#./#..#./.##../#.#.#/#..#./#..#./.##.#",
	"*": "/#.#/.#./#.#",
	"#": "/.#.#./#####/.#.#./.#.#./#####/.#.#.",
	"@": ".####./#....#/#.##.#/#.##.#/#.####/#...../#...../.####.",
	"_": "////////#####",
	"|": "#/#/#/#/#/#/#/#/#",
	"~": "///.#..#/#.##.",
	"^": ".#./#.#",
	"$": "..#../.####/#.#../.###./..#.#/..#.#/####./..#..",
	"`": "#./.#",
	"{": "..#/.#./.#./#../.#./.#./.#./..#",
	"}": "#../.#./.#./..#/.#./.#./.#./#..",
	"\u00d7": "//#...#/.#.#./..#../.#.#./#...#",
	"\u00b7": "////#",
	"\u2022": "///##/##",
	"\u2013": "////####",
	"\u2014": "////######",
	"\u2026": "///////#.#.#",
	"\u00b0": ".#./#.#/.#.",
	"\u2192": "//..#../...#./#####/...#./..#..",
	"\u2190": "//..#../.#.../#####/.#.../..#..",
	"\u2191": "/..#../.###./#.#.#/..#../..#../..#..",
	"\u2193": "/..#../..#../..#../#.#.#/.###./..#..",
};

// STRONG: those that would close up if every upright just got wider.
const STRONG_ONES = {
	"M": "##....##/###..###/########/##.##.##/##....##/##....##/##....##/##....##",
	"W": "##....##/##....##/##....##/##....##/##.##.##/########/###..###/##....##",
	"N": "##...##/###..##/####.##/##.####/##..###/##...##/##...##/##...##",
	"m": "//#######./##.##.##/##.##.##/##.##.##/##.##.##/##.##.##",
	"w": "//##.##.##/##.##.##/##.##.##/##.##.##/########/.##..##.",
	"\"": "##.##/##.##",
	"-": "////####",
	".": "//////##/##",
	":": "//##/##///##/##",
	"%": "##..##/##..##/...##./..##../..##../.##.../##..##/##..##",
	"\u2026": "//////##.##.##/##.##.##",
};

// The finer signs: which they are, their first code (PixelHud.RANK, WORD, NUMBER), how many of their dots fit in one, whether they lean, the gap after.
const SIGNS = [
	{ kind: "tall", first: 0xe100, finer: 5, leans: true, gap: 2 },
	{ kind: "word", first: 0xe200, finer: 2, leans: true, gap: 0 },
	{ kind: "number", first: 0xe300, finer: 2, leans: false, gap: 2 },
];

const u16 = (v) => { const b = Buffer.alloc(2); b.writeUInt16BE(v & 0xffff); return b; };
const u32 = (v) => { const b = Buffer.alloc(4); b.writeUInt32BE(v >>> 0); return b; };
const join = (list) => Buffer.concat(list);
const whole = (b) => (b.length % 4 ? join([b, Buffer.alloc(4 - (b.length % 4))]) : b);
const power = (n) => Math.floor(Math.log2(n));

// One sign as boxes, one for each run of dots in a row: { code, wide (with the gap after it), boxes: [left, bottom, right, top] }.
function sign(code, rows, dot, top, gap) {
	const boxes = [];
	let wide = 0;
	rows.forEach((row, y) => {
		for (const run of row.matchAll(/#+/g)) {
			const from = run.index, to = from + run[0].length;
			boxes.push([from * dot + OVER, top - (y + 1) * dot, to * dot + OVER, top - y * dot]);
			wide = Math.max(wide, to);
		}
	});
	return { code, wide: (wide + gap) * dot, boxes };
}

function wider(rows) {   // every upright two dots wide
	return rows.split("/").map((row) => (row === "" ? row : [...row, "."].map((c, x) => (c === "#" || row[x - 1] === "#" ? "#" : ".")).join(""))).join("/");
}

function letters(strong) {
	const out = Object.keys(LETTERS).map((c) => sign(c.codePointAt(0), (strong ? STRONG_ONES[c] || wider(LETTERS[c]) : LETTERS[c]).split("/"), DOT, LINE, 1));
	return out.concat([32, 160].map((code) => ({ code, wide: 4 * DOT, boxes: [] })));
}

function signs() {
	const read = JSON.parse(fs.readFileSync(path.join(__dirname, "signs.json"), "utf8"));
	const out = [];
	for (const s of SIGNS) for (const [c, { up, rows }] of Object.entries(read[s.kind])) {
		const leaning = rows.map((row, y) => ".".repeat(s.leans ? Math.max(Math.floor((40 + up - y) / 4), 0) : 0) + row);   // (one dot to the side every 4 rows)
		const first = Math.min(...leaning.map((row) => row.indexOf("#")).filter((x) => x >= 0));
		const dot = DOT / s.finer;
		out.push(sign(s.first + c.charCodeAt(0), leaning.map((row) => row.slice(first)), dot, up * dot, s.gap));
	}
	return out;
}

// A TrueType font out of them.
function font(name, all) {
	all = all.sort((a, b) => a.code - b.code);
	all.unshift({ code: -1, wide: 600, boxes: [[0, 0, 500, 100], [0, 700, 500, 800], [0, 100, 100, 700], [400, 100, 500, 700]] });   // (a sign it doesn't have)
	const shapes = [], starts = [0];
	let at = 0, points = 0, contours = 0, right = 0;
	for (const g of all) {
		g.left = g.boxes.length ? Math.min(...g.boxes.map((b) => b[0])) : 0;
		if (g.boxes.length) {
			const to = Math.max(...g.boxes.map((b) => b[2]));
			const corners = g.boxes.flatMap(([a, b, c, d]) => [[a, b], [a, d], [c, d], [c, b]]);
			let x = 0, y = 0;
			const xs = [], ys = [];
			for (const [cx, cy] of corners) {
				xs.push(u16(cx - x));
				ys.push(u16(cy - y));
				x = cx;
				y = cy;
			}
			const shape = whole(join([u16(g.boxes.length), u16(g.left), u16(Math.min(...g.boxes.map((b) => b[1]))), u16(to), u16(Math.max(...g.boxes.map((b) => b[3]))),
				...g.boxes.map((_, i) => u16(i * 4 + 3)), u16(0), Buffer.alloc(corners.length, 1), ...xs, ...ys]));
			shapes.push(shape);
			at += shape.length;
			points = Math.max(points, corners.length);
			contours = Math.max(contours, g.boxes.length);
			right = Math.max(right, to);
		}
		starts.push(at);
	}
	const count = all.length, widest = Math.max(...all.map((g) => g.wide));

	// which code is which sign: stretches of codes that follow each other
	const runs = [];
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

	const called = [[1, name], [2, "Regular"], [4, name], [6, name.replace(" ", "")]].map(([id, text]) => [id, Buffer.from(text, "utf16le").swap16()]);
	let far = 0;
	const names = called.map(([id, b]) => { far += b.length; return join([u16(3), u16(1), u16(0x409), u16(id), u16(b.length), u16(far - b.length)]); });

	const none = (n) => Array(n).fill(u16(0));
	const tables = {
		"OS/2": join([u16(4), u16(550), u16(400), u16(5), u16(0), ...none(10), u16(0), Buffer.alloc(10), u32(3), u32(0), u32(0), u32(0), Buffer.from("EXPL"), u16(64), u16(32),
			u16(0xffff), u16(900), u16(-300), u16(0), u16(900), u16(300), u32(1), u32(0), u16(600), u16(800), u16(0), u16(32), u16(1)]),
		cmap: join([u16(0), u16(1), u16(3), u16(1), u32(12), codes]),
		glyf: join(shapes),
		head: join([u32(0x10000), u32(0x10000), u32(0), u32(0x5f0f3cf5), u16(0xb), u16(EM), u32(0), u32(0), u32(0), u32(0), u16(0), u16(-300), u16(right), u16(1900), u16(0), u16(8), u16(2), u16(1), u16(0)]),
		hhea: join([u32(0x10000), u16(900), u16(-300), u16(0), u16(widest), u16(0), u16(0), u16(right), u16(1), u16(0), u16(0), u32(0), u32(0), u16(0), u16(count)]),
		hmtx: join(all.flatMap((g) => [u16(g.wide), u16(g.left)])),
		loca: join(starts.map(u32)),
		maxp: join([u32(0x10000), u16(count), u16(points), u16(contours), u16(0), u16(0), u16(2), ...none(8)]),
		name: join([u16(0), u16(names.length), u16(6 + 12 * names.length), ...names, ...called.map((c) => c[1])]),
		post: join([u32(0x30000), u32(0), u16(-100), u16(50), ...Array(5).fill(u32(0))]),
	};
	const pairs = closer(all);
	if (pairs) tables.kern = pairs;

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

// One dot more between c and an upright: else "cl" reads as "d".
function closer(all) {
	const which = (c) => all.findIndex((g) => g.code === c.charCodeAt(0));
	if (which("c") < 0) return null;
	const pairs = [..."lkhbi"].map((c) => [which("c"), which(c), DOT]).sort((a, b) => a[1] - b[1]);
	const e = power(pairs.length), reach = 6 * 2 ** e;
	return join([u16(0), u16(1), u16(0), u16(14 + 6 * pairs.length), u16(1), u16(pairs.length), u16(reach), u16(e), u16(6 * pairs.length - reach), ...pairs.flat().map(u16)]);
}

function sum(b) {
	b = whole(b);
	let s = 0;
	for (let i = 0; i < b.length; i += 4) s = (s + b.readUInt32BE(i)) >>> 0;
	return s;
}

for (const [file, name, all] of [["pixel_thin", "Pixel Thin", letters(false)], ["pixel_strong", "Pixel Strong", letters(true)], ["pixel_signs", "Pixel Signs", signs()]]) {
	fs.writeFileSync(path.join(OUT, file + ".ttf"), font(name, all));
	console.log(file + ".ttf", all.length, "signs");
}
