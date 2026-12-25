// Draws what a place is made of, in ink, as tiles that go on without a seam (the Pit's rock, pillars, floor, iron, flesh; the marks on VERTIGO's walls, streets and park).
//   node tools/comic/drawings/places.js <pit_wall|pit_pillar|pit_floor|pit_deck|pit_flesh|city_wall|city_stone|city_iron|city_wood|city_flesh|city_cloth|park_leaf|park_grass> [small]
// places/<name>.png: red = ink (how far inside a line: over a half is black), green = pale strokes (the same way), blue = which paint (four of them, dark to light),
// (LOOK=<file> beside it: writes how it will about look, to that file.)
// alpha = hatching: the darker a spot has to be, the more of its lines come out (0 = first).
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const [WHAT, SMALL] = process.argv.slice(2);
const T = { pit_wall: 16, pit_pillar: 12, pit_floor: 12, pit_deck: 8, pit_flesh: 8, city_wall: 8, city_stone: 8, city_iron: 8, city_wood: 6, city_flesh: 6, city_cloth: 6, park_leaf: 5, park_grass: 5 }[WHAT];   // metres across a tile (the same as "tile" in assets/materials/comic/places/)
const N = SMALL ? 1024 : { pit_wall: 2048, pit_pillar: 2048, pit_floor: 2048 }[WHAT] ?? 1024, M = T / N, REACH = 0.08;
const clamp = (x, a, b) => x < a ? a : x > b ? b : x, mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let seed = 11; for (const c of WHAT) seed = (seed * 31 + c.charCodeAt(0)) >>> 0;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const h2 = (x, y) => { let n = (Math.imul(x, 374761393) + Math.imul(y, 668265263)) | 0; n = Math.imul(n ^ (n >>> 13), 1274126177); return ((n ^ (n >>> 16)) >>> 0) / 4294967296; };
// Noise that comes round to where it began. f, g: how often a metre, along and up; s: another one.
function rn(x, y, f, g = f, s = 0) {
	const px = Math.max(1, Math.round(T * f)), py = Math.max(1, Math.round(T * g)); x = x / T * px; y = y / T * py;
	const i = Math.floor(x), j = Math.floor(y), fx = x - i, fy = y - j, a = fx * fx * (3 - 2 * fx), b = fy * fy * (3 - 2 * fy), w = (k, p) => ((k % p) + p) % p + s * 977;
	const p = h2(w(i, px), w(j, py)), q = h2(w(i + 1, px), w(j, py)), r = h2(w(i, px), w(j + 1, py)), t = h2(w(i + 1, px), w(j + 1, py));
	return p + (q - p) * a + (r - p) * b + (p - q - r + t) * a * b;
}
const near = d => d - Math.round(d / T) * T;   // (the short way round the tile)

const ink = new Float32Array(N * N).fill(-REACH), pale = new Float32Array(N * N).fill(-REACH), tone = new Float32Array(N * N).fill(0.6), hatch = new Float32Array(N * N).fill(1);
function each(f) { for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) f(y * N + x, (x + 0.5) * M, (y + 0.5) * M); }
function stroke(to, P, W) {
	for (let i = 0; i + 1 < P.length; i++) {
		const [ax, ay] = P[i], [bx, by] = P[i + 1], wa = W[i], wb = W[i + 1], r = Math.max(wa, wb) + REACH, dx = bx - ax, dy = by - ay, l2 = dx * dx + dy * dy + 1e-9;
		for (let y = Math.floor((Math.min(ay, by) - r) / M); y <= (Math.max(ay, by) + r) / M; y++) for (let x = Math.floor((Math.min(ax, bx) - r) / M); x <= (Math.max(ax, bx) + r) / M; x++) {
			const px = (x + 0.5) * M - ax, py = (y + 0.5) * M - ay, t = clamp((px * dx + py * dy) / l2, 0, 1), v = wa + (wb - wa) * t - Math.hypot(px - dx * t, py - dy * t), k = (((y % N) + N) % N) * N + ((x % N) + N) % N;
			if (v > to[k]) to[k] = v;
		}
	}
}
// A stroke that runs out: thick where it starts, bent a little.
function flick(to, x, y, way, long, wide, bend = 0.25, both = false) {
	const n = Math.max(3, Math.ceil(long / 0.15)), b = bend * (rnd() - 0.5) * 2, P = [], W = [];
	for (let i = 0; i <= n; i++) { const t = i / n, a = way + b * t; P.push([x, y]); W.push(wide * (both ? Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7) : Math.pow(1 - t, 0.75))); x += Math.cos(a) * long / n; y += Math.sin(a) * long / n; }
	stroke(to, P, W);
}
// A crack: wanders on, thins out, splits; a pale line along one side of it, where its edge catches the light.
function crack(x, y, way, long, wide, o = {}, deep = 0) {
	const P = [[x, y]], W = [wide * 0.4], to = way; let gone = 0;
	while (gone < long) {
		const s = 0.22 * (0.4 + 1.2 * rnd()); way = mix(way, to, 0.45) + (rnd() - 0.5) * (o.jag ?? 1.5); x += Math.cos(way) * s; y += Math.sin(way) * s; gone += s;
		P.push([x, y]); W.push(Math.max(0.003, wide * Math.pow(Math.max(0, 1 - gone / long), 0.7) * (0.55 + 0.9 * rnd())));
		if (deep < 2 && rnd() < 0.15) crack(x, y, way + (rnd() < 0.5 ? 1 : -1) * (0.5 + rnd() * 0.7), (long - gone) * (0.3 + rnd() * 0.4), W[W.length - 1] * 0.7, o, deep + 1);
	}
	stroke(ink, P, W);
	if (wide > 0.016) for (let i = 1; i + 3 < P.length; i += 3 + Math.floor(rnd() * 4)) stroke(pale, P.slice(i, i + 3).map(p => [p[0] - W[i] - 0.012, p[1] + W[i] + 0.012]), [0.002, 0.007, 0.002]);
}
// Hatching: lines this way, `apart` metres, that swell and break off. dx, dy: from a place of its own, so it needs no seam.
function lines(dx, dy, x, y, way, apart, s) {
	const c = Math.cos(way), d = Math.sin(way), across = -dx * d + dy * c + (rn(x, y, 0.9, 0.9, s) - 0.5) * 0.09, u = across / apart, f = Math.abs(u - Math.floor(u) - 0.5) * 2;
	return clamp(0.10 + 0.72 * (1 - f) + (rn(x, y, 3.2, 3.2, s + 1) - 0.5) * 0.55, 0.02, 1);
}

// Broken rock: faces (long ones, up and down), each lit from the upper left on its own, black pockets on its far side.
function rock() {
	const C = []; const cols = 7, rows = 4;
	for (let i = 0; i < cols; i++) for (let j = 0; j < rows; j++) C.push({ x: (i + 0.15 + 0.7 * rnd()) * T / cols, y: (j + (i % 2) * 0.5 + 0.15 + 0.7 * rnd()) * T / rows, way: Math.PI / 2 + (rnd() - 0.5) * 0.9, base: rnd(), tilt: (rnd() - 0.5) * 1.3 + 0.6, deep: rnd() });
	const sx = T / cols, sy = T / rows;
	each((k, x, y) => {
		const wx = x + (rn(x, y, 0.5, 0.4, 1) - 0.5) * 1.5 + (rn(x, y, 2.2, 1.8, 2) - 0.5) * 0.30 + (rn(x, y, 9, 7, 3) - 0.5) * 0.05, wy = y + (rn(x, y, 0.5, 0.5, 4) - 0.5) * 1.6 + (rn(x, y, 2.4, 2.0, 5) - 0.5) * 0.35;
		let a = 1e9, b = 1e9, A, B;
		for (const c of C) { const d = Math.hypot(near(wx - c.x) / sx, near(wy - c.y) / sy); if (d < a) { b = a; B = A; a = d; A = c; } else if (d < b) { b = d; B = c; } }
		const dx = near(wx - A.x), dy = near(wy - A.y);
		const ex = near(B.x - A.x) / sx, ey = near(B.y - A.y) / sy, el = Math.hypot(ex, ey), away = (b * b - a * a) / (2 * el) * mix(sy, sx, Math.abs(ex) / (Math.abs(ex) + Math.abs(ey)));   // (metres to the line between it and its neighbour)
		const down = (ex * 0.75 + ey * 0.65) / el;                                    // (1: that neighbour lies on its dark side)
		const w = (0.012 + 0.050 * Math.max(0, down)) * (0.35 + 1.1 * rn(x, y, 1.1, 1.1, 6)) - 0.022 * step(0.62, 0.80, rn(x, y, 0.8, 0.6, 7)) * (1 - Math.max(0, down));
		let i = w - away;
		const grad = (dx / sx * Math.cos(A.tilt) + dy / sy * Math.sin(A.tilt)) * 1.25;   // (from its light side, about -0.6, to its dark one, 0.6)
		const h = lines(near(x - A.x), near(y - A.y), x, y, A.way, 0.085, 8);
		hatch[k] = h;
		const black = (grad - mix(0.62, 0.30, step(0.45, 0.95, A.deep))) * 0.55 - (h - 0.15) * 0.16 + (rn(x, y, 1.3, 0.8, 9) - 0.5) * 0.14;
		i = Math.max(i, Math.min(black, 0.05));
		ink[k] = clamp(i, -REACH, REACH);
		let t = 0.62 + (A.base - 0.5) * 0.20 - grad * 0.36 + (rn(x, y, 0.9, 0.45, 10) - 0.5) * 0.26 + (rn(x, y, 7, 1.6, 11) - 0.5) * 0.16;
		const run = rn(x, y, 1.5, 0.12, 12) * 0.62 + rn(x, y, 5.5, 0.22, 13) * 0.38;     // (what ran down it, long ago)
		t = mix(t, 0.10, step(0.70, 0.73, run));
		tone[k] = clamp(t, 0.04, 0.96);
		pale[k] = clamp(Math.min(0.016 * step(0.5, 0.8, rn(x, y, 1.4, 1.4, 14)) - Math.abs(away - 0.035 - Math.max(w, 0)), -down * 0.10 - 0.01), -REACH, REACH);
	});
	for (let n = 0; n < 9; n++) crack(rnd() * T, rnd() * T, Math.PI / 2 + (rnd() - 0.5) * 1.6, 1.5 + rnd() * 3.0, 0.018 + rnd() * 0.022);
	for (let n = 0; n < 46; n++) {   // (where a chisel or a hook went over it: a few short strokes beside each other)
		const x = rnd() * T, y = rnd() * T, way = Math.PI / 2 + (rnd() - 0.5) * 0.8, m = 3 + Math.floor(rnd() * 5), to = rnd() < 0.35 ? pale : ink;
		for (let i = 0; i < m; i++) flick(to, x + i * (0.07 + rnd() * 0.04), y + (rnd() - 0.5) * 0.25, way + (rnd() - 0.5) * 0.12, 0.25 + rnd() * 0.6, 0.007 + rnd() * 0.009);
	}
}

// Long grain, pulled up and down, that goes round knots. o: how far apart, how strong, how many knots, how wavy.
function grain(o) {
	const K = [];
	for (let i = 0; i < o.knots; i++) K.push({ x: (i + 0.2 + 0.6 * rnd()) * T / o.knots, y: rnd() * T, r: (o.knot ?? 0.36) * (0.7 + 0.7 * rnd()) });
	const count = Math.round(T / o.apart);
	each((k, x, y) => {
		let u = x + (rn(x, y, 0.35, 0.18, 1) - 0.5) * o.wave + (rn(x, y, 1.0, 0.5, 2) - 0.5) * o.wave * 0.35 + (rn(x, y, 6, 2.5, 3) - 0.5) * 0.05, eye = -9;
		for (const q of K) { const dx = near(x - q.x), dy = near(y - q.y) / 2.4, d2 = (dx * dx + dy * dy) / (q.r * q.r); u -= dx * Math.exp(-d2 * 0.55) * 0.80; const e = (1 - Math.hypot(dx * 4.2, dy) / q.r * 0.95) * q.r * 0.22; if (e > eye) eye = e; }
		const g = ((u / T * count) % count + count) % count, id = Math.floor(g), f = g - id, m = o.apart;   // (which strand, and where across it)
		const own = h2(id, 5), own2 = h2(id, 9);
		const swell = rn(x, y + own * T, 0.4, 0.35, 4 + id % 5) * 0.75 + rn(x, y, 2.5, 1.6, 10) * 0.35;
		const w = o.line * (swell * 2.1 - 0.62) * (0.6 + own2 * 0.8), side = Math.min(f, 1 - f) * m;
		const h = lines(f * m, y, x, y, Math.PI / 2, 0.055, 11);
		hatch[k] = clamp(h * 0.75 + (1 - f) * 0.35, 0.02, 1);                                    // (its far side fills first)
		let i = w - side;
		i = Math.max(i, Math.min((f - mix(1.05, 0.70, step(0.45, 0.85, swell) * own)) * m * 0.9 - (h - 0.15) * 0.10, 0.04));
		i = Math.max(i, Math.min(eye, 0.05));   // (a slit, never a round hole)
		if (o.ring) { const r = rn(x, y, 0.3, 0.3, 12) * 0.8 + y, z = ((r / T * o.ring) % 1 + 1) % 1; i = Math.max(i, o.line * 1.5 * (rn(x, y, 1.1, 1.1, 13) * 1.7 - 0.55) - Math.min(z, 1 - z) * T / o.ring); }
		ink[k] = clamp(i, -REACH, REACH);
		tone[k] = clamp(0.66 - f * 0.34 + (own - 0.5) * 0.22 + (rn(x, y, 1.2, 0.35, 14) - 0.5) * 0.30 + (rn(x, y, 8, 1.2, 15) - 0.5) * 0.14 - step(0.1, -0.25, -eye - 0.1) * 0.3 - 0.45 * step(0.72, 0.75, rn(x, y, 1.4, 0.13, 16) * 0.6 + rn(x, y, 5, 0.25, 17) * 0.4) * (o.runs ?? 1), 0.04, 0.96);
		pale[k] = clamp((o.shine ?? 0.020) * (rn(x, y, 1.8, 0.8, 18) * 2.4 - 1.35) - Math.abs(f - 0.22) * m, -REACH, REACH);
	});
	for (const q of K) for (let a = 0; a < 7; a++) { const s = a / 7 * Math.PI * 2 + rnd() * 0.5; flick(ink, q.x + Math.cos(s) * q.r * 0.7, q.y + Math.sin(s) * q.r * 1.7, Math.sin(s) > 0 ? Math.PI / 2 : -Math.PI / 2, 0.25 + rnd() * 0.5, 0.008 + rnd() * 0.008, 0.5); }
	for (let n = 0; n < (o.cracks ?? 0); n++) crack(rnd() * T, rnd() * T, rnd() < 0.6 ? (rnd() - 0.5) * 0.7 : Math.PI / 2, 0.8 + rnd() * 1.6, 0.014 + rnd() * 0.016);
}

// Laid pieces in rows: stone slabs or iron plates. o: how deep a row is, how long they are, how wide the joint is.
function laid(o) {
	const rows = Math.round(T / o.row), S = [];
	for (let j = 0; j < rows; j++) { const n = Math.round(T / (o.long * (0.8 + 0.4 * rnd()))), at = [], from = rnd() * T; for (let i = 0; i < n; i++) at.push(from + (i + (rnd() - 0.5) * 0.45) * T / n); S.push(at.map((x, i) => ({ x, to: i + 1 < n ? at[i + 1] : at[0] + T, base: rnd(), sunk: rnd() < (o.sunk ?? 0), way: (rnd() < 0.5 ? 0 : Math.PI / 2) + (rnd() - 0.5) * 0.5 + 0.35, chip: [rnd(), rnd(), rnd(), rnd()] }))); }
	each((k, x, y) => {
		const wx = x + (rn(x, y, 1.3, 1.3, 1) - 0.5) * o.rough + (rn(x, y, 7, 7, 2) - 0.5) * o.rough * 0.25, wy = y + (rn(x, y, 1.3, 1.3, 3) - 0.5) * o.rough + (rn(x, y, 7, 7, 4) - 0.5) * o.rough * 0.25;
		const j = ((Math.floor(wy / o.row) % rows) + rows) % rows, v = wy / o.row - Math.floor(wy / o.row);
		let p = S[j][0], u = 0; for (const s of S[j]) { const d = (((wx - s.x) % T) + T) % T; if (d < s.to - s.x) { p = s; u = d; break; } }
		const L = p.to - p.x, l = u, r = L - u, t = v * o.row, b = (1 - v) * o.row, side = Math.min(l, r, t, b), dark = Math.min(r, b) < Math.min(l, t);
		const jw = o.joint * ((dark ? 1.5 : 0.7) * (0.45 + 1.0 * rn(x, y, 1.0, 1.0, 5)));
		let i = jw - side;
		[[l, t], [r, t], [r, b], [l, b]].forEach(([a, c], n) => { if (p.chip[n] < (o.chips ?? 0.3)) i = Math.max(i, Math.min((0.10 + p.chip[n]) * (o.chip ?? 0.9) - a - c * 1.2 + (rn(x, y, 5, 5, 6) - 0.5) * 0.12, 0.05)); });   // (a broken corner)
		const h = lines(l, t, x, y, p.way, o.hatch ?? 0.075, 7);
		hatch[k] = h;
		if (p.sunk) i = Math.max(i, Math.min(0.34 - Math.min(l * 1.1, t) - (h - 0.1) * 0.42, 0.05));   // (it lies lower: the shadow of its neighbours on it)
		ink[k] = clamp(i, -REACH, REACH);
		let q = 0.60 + (p.base - 0.5) * 0.34 - (p.sunk ? 0.16 : 0) + (rn(x, y, 0.8, 0.8, 8) - 0.5) * 0.32 + (rn(x * Math.cos(p.way) + y * 0, y, 2.2, 5, 9) - 0.5) * 0.14;
		if (o.rust) q = mix(q, 0.10, step(0.60, 0.64, rn(x, y, 0.9, 0.9, 10) * 0.55 + rn(x, y, 5, 3, 11) * 0.25 + 0.34 * step(0.30, 0.0, side)));
		else q = mix(q, 0.10, step(0.785, 0.80, rn(x, y, 0.5, 0.5, 10) * 0.72 + rn(x, y, 4, 4, 11) * 0.28));
		tone[k] = clamp(q, 0.04, 0.96);
		pale[k] = clamp(Math.min((o.worn ?? 0.014) * (rn(x, y, 1.5, 1.5, 12) * 2.6 - 1.2) - Math.abs(side - Math.max(jw, 0) - 0.030), dark ? -0.03 : 1), -REACH, REACH);
	});
	for (let n = 0; n < (o.cracks ?? 0); n++) crack(rnd() * T, rnd() * T, rnd() * 6.28, 0.9 + rnd() * 2.6, 0.012 + rnd() * 0.022);
	for (let n = 0; n < (o.marks ?? 0); n++) {
		const x = rnd() * T, y = rnd() * T, way = rnd() * 6.28, m = 2 + Math.floor(rnd() * 4), to = rnd() < (o.pale ?? 0.3) ? pale : ink;
		for (let i = 0; i < m; i++) flick(to, x - Math.sin(way) * i * 0.08 + (rnd() - 0.5) * 0.1, y + Math.cos(way) * i * 0.08, way + (rnd() - 0.5) * 0.10, 0.25 + rnd() * (o.mark ?? 0.8), 0.005 + rnd() * 0.008, 0.15, true);
	}
}

// Hatching in patches, each its own way (as a pen does it, a hand's width at a time); a thin gap between two. way: about which way, turn: how much that changes.
function patches(o) {
	const C = [], n = Math.round(T / o.big);
	for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) C.push({ x: (i + 0.15 + 0.7 * rnd()) * T / n, y: (j + 0.15 + 0.7 * rnd()) * T / n, way: o.way + (rnd() - 0.5) * o.turn, own: rnd() });
	each((k, x, y) => {
		const wx = x + (rn(x, y, 1.6, 1.6, 1) - 0.5) * 0.5, wy = y + (rn(x, y, 1.6, 1.6, 2) - 0.5) * 0.5;
		let a = 1e9, b = 1e9, A; for (const c of C) { const d = Math.hypot(near(wx - c.x), near(wy - c.y)); if (d < a) { b = a; a = d; A = c; } else if (d < b) b = d; }
		hatch[k] = clamp(lines(near(x - A.x), near(y - A.y), x, y, A.way, o.apart, 7) + 0.35 * step(0.10, 0.0, b - a) + (A.own - 0.5) * 0.16, 0.02, 1);
		tone[k] = clamp(0.5 + (rn(x, y, 0.5, 0.35, 3) - 0.5) * 0.9 + (rn(x, y, 1.9, 1.2, 4) - 0.5) * 0.35, 0.04, 0.96);
		if (o.drip) tone[k] = mix(tone[k], 0.10, step(0.74, 0.76, rn(x, y, 1.7, 0.16, 12) * 0.62 + rn(x, y, 6, 0.3, 13) * 0.38));
	});
}
// A few strokes beside each other, m of them.
function bunch(to, m, way, turn, long, wide, apart = 0.07) {
	const x = rnd() * T, y = rnd() * T, w = way + (rnd() - 0.5) * turn;
	for (let i = 0; i < m; i++) flick(to, x - Math.sin(w) * i * apart * (0.8 + 0.4 * rnd()) + (rnd() - 0.5) * 0.12, y + Math.cos(w) * i * apart + (rnd() - 0.5) * 0.05, w + (rnd() - 0.5) * 0.10, long * (0.5 + rnd()), wide * (0.6 + 0.8 * rnd()), 0.18, rnd() < 0.5);
}
// Where the coat of a wall came off: a torn edge, and the bricks under it.
function bare(x, y, big) {
	const n = 22, P = [], W = [], R = []; let last = 1;
	for (let i = 0; i < n; i++) { last = mix(last, 0.6 + 0.8 * rnd(), 0.6); R.push(last); }
	for (let i = 0; i <= n; i++) { const a = i / n * Math.PI * 2; P.push([x + Math.cos(a) * big * 1.35 * R[i % n], y + Math.sin(a) * big * 0.8 * R[i % n]]); W.push(0.006 + 0.012 * Math.max(0, Math.sin(a - 0.6)) + rnd() * 0.005); }
	stroke(ink, P, W);
	const inside = (px, py) => { const a = Math.atan2((py - y) / 0.8, (px - x) / 1.35), i = ((a / Math.PI / 2 * n) % n + n) % n, q = Math.floor(i), v = mix(R[q % n], R[(q + 1) % n], i - q); return Math.hypot((px - x) / 1.35, (py - y) / 0.8) < big * v * 0.94; };
	for (let v = Math.floor((y - big) / 0.16); v <= (y + big) / 0.16; v++) for (let u = Math.floor((x - big * 2) / 0.42) - 1; u <= (x + big * 2) / 0.42; u++) {
		const x0 = (u + 0.5 * (v & 1)) * 0.42, y0 = v * 0.16;
		if (inside(x0 + 0.05, y0) && inside(x0 + 0.36, y0)) stroke(ink, [[x0 + 0.03, y0 + rnd() * 0.01], [x0 + 0.2, y0 + rnd() * 0.012], [x0 + 0.38, y0 + rnd() * 0.01]], [0.004, 0.009 * (0.5 + rnd()), 0.003]);
		if (inside(x0, y0 + 0.02) && inside(x0, y0 + 0.15)) stroke(ink, [[x0 + rnd() * 0.01, y0 + 0.02], [x0 + rnd() * 0.01, y0 + 0.14]], [0.006, 0.004]);
	}
}
// A tuft or a bunch of leaves: o.n blades out of one spot.
function tuft(x, y, n, long, wide, to = ink) { for (let i = 0; i < n; i++) { const a = -Math.PI / 2 + (i / (n - 1) - 0.5) * 1.5 + (rnd() - 0.5) * 0.2; flick(to, x + (i - n / 2) * 0.022, y + rnd() * 0.02, a, long * (0.6 + 0.7 * rnd()), wide, 0.7); } }
// Clumps of leaves: scallops, one over the other like tiles, lit from above, black under each.
function clumps(big) {
	const C = [], n = Math.round(T / big), m = Math.round(T / (big * 0.72));
	for (let j = 0; j < m; j++) for (let i = 0; i < n; i++) C.push({ x: (i + 0.5 * (j & 1) + (rnd() - 0.5) * 0.5) * T / n, y: (j + (rnd() - 0.5) * 0.4) * T / m, r: big * (0.66 + 0.3 * rnd()), own: rnd(), way: rnd() * 6 });
	each((k, x, y) => {
		let top = -1e9, A = C[0], d1 = 9; for (const c of C) {   // (the lowest one that covers this spot lies on top)
			const dx = near(x - c.x), dy = near(y - c.y), a = Math.atan2(dy, dx), r = c.r * (0.86 + 0.10 * Math.abs(Math.sin(a * 4.5 + c.way)) + 0.06 * Math.abs(Math.sin(a * 9 + c.own * 9))), d = r - Math.hypot(dx, dy * 1.15), h = -near(c.y - y) * -1 + c.own * 0.02;
			if (d > 0 && h > top) { top = h; A = c; d1 = d; } }
		const dy = near(y - A.y) / A.r, dx = near(x - A.x) / A.r;
		ink[k] = clamp((0.007 + 0.014 * Math.max(0, dy + 0.2)) * (0.4 + 1.2 * rn(x, y, 2, 2, 5)) - d1, -REACH, REACH);
		hatch[k] = clamp(lines(near(x - A.x), near(y - A.y), x, y, 0.5 + A.way * 0.1, 0.05, 6) * 0.7 + 0.30 * (1 - clamp(dy + 0.5, 0, 1)), 0.02, 1);
		tone[k] = clamp(0.62 - dy * 0.42 - dx * 0.16 + (A.own - 0.5) * 0.25, 0.04, 0.96);
		pale[k] = clamp(0.010 * (rn(x, y, 3, 3, 8) * 2.6 - 1.2) - Math.abs(d1 - 0.035) - Math.max(0, dy + 0.1) * 0.2, -REACH, REACH);
	});
}

const t0 = Date.now();
({
	pit_wall: rock,
	pit_pillar: () => grain({ apart: 0.52, line: 0.042, wave: 1.5, knots: 4, cracks: 7 }),
	pit_floor: () => laid({ row: 3, long: 4, joint: 0.045, rough: 0.16, chips: 0.38, chip: 0.9, sunk: 0.22, cracks: 13, marks: 26 }),
	pit_deck: () => laid({ row: 1.333, long: 2.6, joint: 0.020, rough: 0.012, chips: 0, sunk: 0.10, rust: true, marks: 40, mark: 1.2, pale: 0.55, hatch: 0.05, worn: 0.018 }),
	pit_flesh: () => grain({ apart: 0.34, line: 0.040, wave: 0.9, knots: 5, knot: 0.22, ring: 4, runs: 0, shine: 0.030 }),
	city_wall: () => {
		patches({ big: 1.6, way: -0.85, turn: 0.7, apart: 0.075, drip: true });
		for (let n = 0; n < 5; n++) bare((n + 0.2 + 0.6 * rnd()) * T / 5, rnd() * T, 0.28 + rnd() * 0.30);
		for (let n = 0; n < 8; n++) crack(rnd() * T, rnd() * T, Math.PI / 2 + (rnd() - 0.5) * 1.8, 0.7 + rnd() * 1.6, 0.009 + rnd() * 0.012);
		for (let n = 0; n < 26; n++) bunch(ink, 3 + Math.floor(rnd() * 5), -0.85, 0.6, 0.30, 0.007);
		for (let n = 0; n < 12; n++) bunch(pale, 2 + Math.floor(rnd() * 3), -0.85, 0.6, 0.35, 0.007);
	},
	city_stone: () => {
		patches({ big: 1.3, way: 0.7, turn: 1.4, apart: 0.080 });
		for (let n = 0; n < 16; n++) crack(rnd() * T, rnd() * T, rnd() * 6.28, 0.5 + rnd() * 1.6, 0.010 + rnd() * 0.016);
		for (let n = 0; n < 40; n++) bunch(ink, 2 + Math.floor(rnd() * 4), 0.7, 1.4, 0.26, 0.008);
		for (let n = 0; n < 22; n++) bunch(pale, 2 + Math.floor(rnd() * 3), 0.7, 1.4, 0.30, 0.009);
	},
	city_iron: () => {
		patches({ big: 2.0, way: Math.PI / 2, turn: 0.15, apart: 0.055, drip: true });
		for (let n = 0; n < 30; n++) bunch(ink, 1 + Math.floor(rnd() * 4), rnd() < 0.7 ? 0 : 0.5, 0.2, 0.7, 0.006, 0.045);
		for (let n = 0; n < 34; n++) bunch(pale, 1 + Math.floor(rnd() * 3), rnd() < 0.7 ? 0 : 0.5, 0.25, 0.8, 0.007, 0.05);
	},
	city_wood: () => {   // (its grain lies along the boards)
		grain({ apart: 0.30, line: 0.020, wave: 0.5, knots: 3, knot: 0.16, shine: 0.012 });
		const turned = a => { const b = a.slice(); for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) a[y * N + x] = b[x * N + y]; };
		[ink, pale, tone, hatch].forEach(turned);
	},
	city_flesh: () => {
		patches({ big: 1.1, way: 0.4, turn: 2.2, apart: 0.060 });
		for (let n = 0; n < 34; n++) { const m = 2 + Math.floor(rnd() * 3), x = rnd() * T, y = rnd() * T, w = rnd() * 6.28, b = 0.9 + rnd() * 0.8; for (let i = 0; i < m; i++) flick(ink, x + i * 0.05, y + i * 0.06, w, 0.35 + rnd() * 0.5, 0.010 * (1 - i * 0.2), b, true); }
		for (let n = 0; n < 16; n++) flick(pale, rnd() * T, rnd() * T, rnd() * 6.28, 0.3 + rnd() * 0.5, 0.010, 0.9, true);
	},
	city_cloth: () => {
		patches({ big: 1.5, way: 1.2, turn: 0.3, apart: 0.050 });
		for (let n = 0; n < 40; n++) { const x = rnd() * T, y = rnd() * T, w = Math.PI / 2 + (rnd() - 0.5) * 0.5, l = 0.5 + rnd() * 1.3; flick(ink, x, y, w, l, 0.016, 0.35); if (rnd() < 0.6) flick(ink, x + 0.07, y + 0.1, w + 0.05, l * 0.5, 0.008, 0.3); if (rnd() < 0.5) flick(pale, x - 0.06, y + 0.05, w, l * 0.6, 0.010, 0.3); }
	},
	park_leaf: () => clumps(0.62),
	park_grass: () => {
		patches({ big: 1.2, way: -1.3, turn: 0.5, apart: 0.050 });
		for (let n = 0; n < 60; n++) tuft(rnd() * T, rnd() * T, 3 + Math.floor(rnd() * 4), 0.17 + rnd() * 0.12, 0.010);
		for (let n = 0; n < 34; n++) tuft(rnd() * T, rnd() * T, 2 + Math.floor(rnd() * 3), 0.16 + rnd() * 0.12, 0.009, pale);
	},
})[WHAT]();
if (process.env.LOOK) {   // (raw colours, three bytes each, 1024 across at most)
	const Q = ({ pit_wall: ['3b2329', '56535f', '7d7a88', 'a5a1ab'], pit_pillar: ['44282c', '66626c', '948f98', 'c4bdba'], pit_floor: ['331d21', '4e4a52', '716c73', '97908f'], pit_deck: ['5a3a2a', '2b2b33', '43424c', '6d6a74'], pit_flesh: ['1c0a12', '331219', '54242a', '7f4a49'] }[WHAT] ?? ['4a4a55', '6c6c78', '8d8d98', 'b4b4bc']).map(c => [0, 2, 4].map(i => parseInt(c.slice(i, i + 2), 16)));
	const out = Buffer.alloc(N * N * 3);
	for (let k = 0; k < N * N; k++) { const dark = 0.12 + 0.5 * step(0.3, 0.7, (k % N) / N); let c = Q[Math.min(3, Math.floor(tone[k] * 4))]; if (pale[k] > 0) c = Q[3]; if (ink[k] > 0 || hatch[k] < dark * 0.6) c = [8, 7, 11]; for (let i = 0; i < 3; i++) out[k * 3 + i] = c[i]; }
	fs.writeFileSync(process.env.LOOK, Buffer.concat([Buffer.from('P6 ' + N + ' ' + N + ' 255\n'), out]));
}
const raw = Buffer.alloc((N * 4 + 1) * N), px = new Uint8Array(N * N * 4);
for (let k = 0; k < N * N; k++) { px[k * 4] = 127.5 + 127.5 * clamp(ink[k] / REACH, -1, 1); px[k * 4 + 1] = 127.5 + 127.5 * clamp(pale[k] / REACH, -1, 1); px[k * 4 + 2] = tone[k] * 255; px[k * 4 + 3] = hatch[k] * 255; }
for (let y = 0; y < N; y++) { const o = y * (N * 4 + 1); raw[o] = 1; for (let x = 0; x < N * 4; x++) raw[o + 1 + x] = (px[y * N * 4 + x] - (x >= 4 ? px[y * N * 4 + x - 4] : 0)) & 255; }
const CT = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
const crc = b => { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = CT[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length + 8); o.writeUInt32BE(d.length, 0); b.copy(o, 4); o.writeUInt32BE(crc(b), b.length + 4); return o; };
const head = Buffer.alloc(13); head.writeUInt32BE(N, 0); head.writeUInt32BE(N, 4); head[8] = 8; head[9] = 6;
fs.writeFileSync(path.join(process.env.OUT, 'places', WHAT + '.png'), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 5 })), chunk('IEND', Buffer.alloc(0))]));
console.log(WHAT, N + 'x' + N, Date.now() - t0, 'ms');
