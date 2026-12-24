// Draws enemies of skinned meat for the pixel look (docs/pixel_look.md): node tools/painted/meat.js [beast|headsman|reunion], then materials.js. First shapes.gd,
// once: it reads their shapes. Each piece is looked at from all six sides and each side is painted as a small picture, all of one enemy on one sheet
// (assets/textures/painted/<enemy>.png); <enemy>.json: which part of it goes where. <enemy>_loose.png: his meat, bone and torn hide by the metre, for whatever
// comes out of him (torn ends, guts, lumps). The sheets can also be painted by hand: this file is only how they were first
// made, and running it again paints over yours. Another enemy: its folder in shapes.gd (MEAT), its colours here (WHO), its materials in materials.js.
const fs = require('fs'), path = require('path'), { png, SHAPES } = require('./png.js');
const PX = 64;   // pixels a metre, as the Blade
const hex = s => [0, 2, 4].map(i => parseInt(s.substr(i, 2), 16)), ramp = s => s.split(' ').map(hex);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t, smooth = t => t * t * (3 - 2 * t);
const hash = (x, y, k = 0) => { const h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };
const blotch3 = (x, y, z, s, k) => { x /= s; y /= s; z /= s; const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), u = smooth(x - X), v = smooth(y - Y), w = smooth(z - Z), h = (a, b, c) => hash(X + a + (Z + c) * 57, Y + b, k); return mix(mix(mix(h(0, 0, 0), h(1, 0, 0), u), mix(h(0, 1, 0), h(1, 1, 0), u), v), mix(mix(h(0, 0, 1), h(1, 0, 1), u), mix(h(0, 1, 1), h(1, 1, 1), u), v), w); };

// from dark to light
const BONE = ramp('0d0807 2a1c14 4f3a27 7b6044 a68a62 cdb487 e8d8b0'), TORN = ramp('050304 0d0708 180c0d 27130f'), BLOOD = ramp('060102 140304 260607 3a0a0a');
const WHO = {
	beast: { meat: ramp('070103 1a0407 340809 560d0d 7c1713 a52c1f c9543a e39a72'), tendon: ramp('1f0b0a 4a211b 7d4836 ad7c5e d6b491 efdcbc'), bone: BONE, strands: 13 },
	headsman: { meat: ramp('0a0708 211617 3b2a29 5a4540 7b6459 9b8575 bba690 d8c9b0'), tendon: ramp('190e0e 3d2824 6a4f44 97816b c2b096 e2d6bb'), bone: ramp('0b0a09 241f19 463d30 6e614c 978869 bfb08a e0d4b2'), strands: 10 },
	reunion: { meat: ramp('090306 200a10 3c141b 5c222a 80383a a35a52 c4876f e2bd9c'), tendon: ramp('1d0d10 452227 75453f a1755f cbab89 ead8b8'), bone: BONE, strands: 13 } };
// one enemy's pieces that aren't all alike: [other meat]
const OWN = { member_b: ramp('07070a 191a1f 2d3035 464a4d 646763 858475 a8a38b cbc3a4'), member_c: ramp('080203 1d0608 3a0b0d 5e1513 832a1f a44b33 c27a55 dcb088'), eaten: WHO.beast.meat };
const FILE = { eaten: 'res://assets/models/undertaker/eaten.res', open_chest: 'res://assets/models/beast_open/chest.res', open_waist: 'res://assets/models/beast_open/waist.res' };   // shapes from other folders

// the sides: [which way across the picture, which way down it (minus), which way it looks from]
const SIDE = { F: [0, 1, 2, -1], B: [0, 1, 2, 1], L: [2, 1, 0, -1], R: [2, 1, 0, 1], T: [0, 2, 1, 1], D: [0, 2, 1, -1] }, ORDER = ['F', 'B', 'L', 'R', 'T', 'D'], K = 12;

function shapes(who) {
	const bin = fs.readFileSync(path.join(SHAPES, who + '.bin')), mesh = {}; let o = 0;
	const u32 = () => { const v = bin.readUInt32LE(o); o += 4; return v; }, str = () => { const n = u32(), s = bin.toString('utf8', o, o + n); o += n; return s; };
	while (o < bin.length) { const name = str(); str(); const nv = u32(), ni = u32(), a = bin.byteOffset + o; mesh[name] = { v: new Float32Array(bin.buffer.slice(a, a + nv * 48)), i: new Uint32Array(bin.buffer.slice(a + nv * 48, a + nv * 48 + ni * 4)) }; o += nv * 48 + ni * 4; }
	return mesh; }

function look(m, name, side) {   // what you see of a piece from there, one dot = 1/PX metre
	const [U, W, D, way] = SIDE[side], SS = 3, nv = m.v.length / K, lo = [1e9, 1e9], hi = [-1e9, -1e9];
	for (let i = 0; i < nv; i++) for (const [k, a] of [[0, U], [1, W]]) { const v = m.v[i * K + a]; lo[k] = Math.min(lo[k], v); hi[k] = Math.max(hi[k], v); }
	const x0 = Math.floor(lo[0] * PX) - 1, y1 = Math.ceil(hi[1] * PX) + 1, w = Math.ceil(hi[0] * PX) + 1 - x0, h = y1 - (Math.floor(lo[1] * PX) - 1), W2 = w * SS, H2 = h * SS;
	const z = new Float32Array(W2 * H2).fill(-1e9), tri = new Int32Array(W2 * H2).fill(-1), ba = new Float32Array(W2 * H2 * 2);
	for (let t = 0; t < m.i.length; t += 3) { const p = [0, 1, 2].map(k => { const q = m.i[t + k] * K; return [(m.v[q + U] * PX - x0) * SS, (y1 - m.v[q + W] * PX) * SS, m.v[q + D] * way]; });
		const ar = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]); if (Math.abs(ar) < 1e-9) continue;
		for (let y = Math.max(0, Math.floor(Math.min(p[0][1], p[1][1], p[2][1]))); y <= Math.min(H2 - 1, Math.max(p[0][1], p[1][1], p[2][1])); y++) for (let x = Math.max(0, Math.floor(Math.min(p[0][0], p[1][0], p[2][0]))); x <= Math.min(W2 - 1, Math.max(p[0][0], p[1][0], p[2][0])); x++) {
			const X = x + 0.5, Y = y + 0.5, b = ((X - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (Y - p[0][1])) / ar, c = ((p[1][0] - p[0][0]) * (Y - p[0][1]) - (X - p[0][0]) * (p[1][1] - p[0][1])) / ar; if (b < -1e-6 || c < -1e-6 || b + c > 1 + 1e-6) continue;
			const d = p[0][2] * (1 - b - c) + p[1][2] * b + p[2][2] * c, i = y * W2 + x; if (d > z[i]) { z[i] = d; tri[i] = t; ba[i * 2] = b; ba[i * 2 + 1] = c; } } }
	const px = new Array(w * h).fill(null), all = (q, k) => { const b = ba[q * 2], c = ba[q * 2 + 1], t = tri[q]; return m.v[m.i[t] * K + k] * (1 - b - c) + m.v[m.i[t + 1] * K + k] * b + m.v[m.i[t + 2] * K + k] * c; };
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let n = 0, front = -1; const s = new Float32Array(10);
		for (let j = 0; j < SS; j++) for (let i = 0; i < SS; i++) { const q = (y * SS + j) * W2 + x * SS + i; if (tri[q] < 0) continue; n++; if (front < 0 || z[q] > z[front] + 0.004 || (i === 1 && j === 1 && z[q] > z[front] - 0.004)) front = q; for (let k = 0; k < 10; k++) s[k] += all(q, k); }
		if (n < 2) continue; for (let k = 0; k < 10; k++) s[k] /= n; const l = Math.hypot(s[3], s[4], s[5]) || 1;
		px[y * w + x] = { p: [s[0], s[1], s[2]], n: [s[3] / l, s[4] / l, s[5] / l], bone: s[6], open: s[7], tendon: s[8], dark: s[9], u: all(front, 10), v: all(front, 11), deep: z[front], face: (s[3 + D] / l) * way, x, y }; }   // (where it is on its muscle: one spot's, never a mix of two muscles)
	return { name, side, w, h, x0, y1, px, way, U, W, D }; }

// ------------------------------------------------------------------ the paint
function paint(V, C) {
	const { name, w, h, px } = V, out = new Array(w * h).fill(null), at = (x, y) => x < 0 || y < 0 || x >= w || y >= h ? null : px[y * w + x], meat = OWN[name] || C.meat, N = C.strands;
	const kind = q => q.bone > 0.5 ? 'bone' : q.dark > 0.55 ? 'torn' : 'meat';
	for (const q of px) { if (!q) continue; const [x, y, z] = q.p;
		// how it's lit, painted in: light from above, dark where it bends away, every fold and rib drawn stronger than it is
		let ny = 0, nf = 0, n = 0, dip = 0, edge = 0; for (let dy = -4; dy <= 4; dy += 2) for (let dx = -4; dx <= 4; dx += 2) { const e = at(q.x + dx, q.y + dy); if (!e || Math.abs(e.deep - q.deep) > 0.05) continue; ny += e.n[1]; nf += e.face; n++; }
		for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2], [4, 2], [-4, 2], [0, -4]]) { const e = at(q.x + dx, q.y + dy); if (e) dip += clamp((e.deep - q.deep) * PX / 2, -0.5, 2) / 7; }
		for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const e = at(q.x + dx, q.y + dy); if (e && e.deep - q.deep > 0.045) edge = 1; }   // (something lies in front of it there: a dark line)
		let v = 0.55 + 0.20 * q.n[1] + 0.30 * (Math.max(q.face, 0) - 0.7) + 0.65 * (q.n[1] - ny / n) + 0.65 * (q.face - nf / n) - dip * 0.42 - (1 - clamp(q.open * 1.15)) * 0.42;
		const b = blotch3(x, y, z, 0.13, 5), s = blotch3(x, y, z, 0.04, 9), what = kind(q); let R, dot = 0.10;
		if (what === 'bone') { R = C.bone; v += 0.14; const crack = blotch3(x * 1.2, y, z * 0.5, 0.055, 21); if (Math.abs(crack - 0.5) < 0.030 && b > 0.42) v -= 0.30; if (s > 0.70) v -= 0.10; if (q.open < 0.62 || b > 0.74) { v = v * 0.75 - 0.06; if (s > 0.55) { R = BLOOD; v += 0.3; } } dot = 0.07; }   // (old, cracked, blood still in its hollows)
		else if (what === 'torn') { R = TORN; v = v * 1.1 - 0.1; }
		else {   // strands along the muscle, each its own, dark between two of them, white where they end
			R = meat; const a = q.u * N + Math.sin(q.v * 9 + Math.floor(q.u) * 2) * 0.35 + (blotch3(q.u, q.v, 0, 0.35, 3) - 0.5) * 1.2, k = Math.floor(a), t = a - k, own = hash(k, Math.floor(q.u * 0.5), 1), bit = hash(k, Math.floor(q.v * PX / 11 + own * 9), 3);
			v += (own - 0.5) * 0.16 + (bit > 0.74 ? 0.13 : bit < 0.24 ? -0.12 : 0) - (t < 0.20 ? 0.20 : 0) + (t > 0.45 && t < 0.70 ? 0.05 : 0);
			const white = q.tendon + (own - 0.5) * 0.5 + (bit - 0.5) * 0.35; if (white > 0.66) { R = C.tendon; v = v * 0.85 + 0.12; } else if (white > 0.48) v += 0.12;
			if (b > 0.70) v -= 0.13; if (s > 0.80) { R = BLOOD; v = v * 0.9; } dot = 0.13; }
		if (edge) v -= 0.26;
		out[q.y * w + q.x] = { R, v, dot: ((q.x + q.y) & 1 ? 1 : -1) * dot }; }
	// a dark line where bone comes out of meat, a light one on its upper side
	for (const q of px) { if (!q || kind(q) !== 'bone') continue; const e = out[q.y * w + q.x]; let meets = false; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1]]) { const f = at(q.x + dx, q.y + dy); if (f && kind(f) !== 'bone') { meets = true; const g = out[f.y * w + f.x]; g.v = Math.min(g.v, 0.12); g.dot = 0; } } const up = at(q.x, q.y - 1); if (up && kind(up) !== 'bone') { e.v += 0.16; const g = out[up.y * w + up.x]; g.v = Math.min(g.v, 0.2); } else if (meets) e.v -= 0.08; }
	return out; }

for (const who in WHO) {
	if (process.argv.length > 2 && !process.argv.includes(who)) continue;
	const C = WHO[who], mesh = shapes(who), names = Object.keys(mesh).filter(n => n !== 'eyes'), views = [];
	for (const name of names) for (const side of ORDER) views.push(look(mesh[name], name, side));
	const order = [...views].sort((a, b) => b.h - a.h), N = 1024; let X = 0, Y = 0, row = 0;
	for (const V of order) { if (X + V.w + 2 > N) { X = 0; Y += row + 2; row = 0; } V.ox = X + 1; V.oy = Y + 1; X += V.w + 2; row = Math.max(row, V.h); }
	const H = Math.ceil((Y + row + 2) / 4) * 4, rgb = Buffer.alloc(N * H * 3), done = new Uint8Array(N * H), used = {}, map = { px: PX, size: [N, H] };
	for (const V of views) { const o = paint(V, C); for (let y = 0; y < V.h; y++) for (let x = 0; x < V.w; x++) { const e = o[y * V.w + x]; if (!e) continue; const c = e.R[clamp(Math.round(clamp(e.v) * (e.R.length - 1) + e.dot), 0, e.R.length - 1)], i = (V.oy + y) * N + V.ox + x; done[i] = 1; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = c[k]; used[c] = (used[c] || 0) + 1; } }
	// what no piece uses takes the colour beside it (or dark lines would show where two sides meet)
	for (let r = 0; r < 16; r++) { const was = Uint8Array.from(done); for (let y = 0; y < H; y++) for (let x = 0; x < N; x++) { const i = y * N + x; if (was[i]) continue; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const xx = x + a, yy = y + b; if (xx < 0 || yy < 0 || xx >= N || yy >= H || !was[yy * N + xx]) continue; const j = yy * N + xx; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = rgb[j * 3 + k]; done[i] = 1; break; } } }
	png(who + '.png', N, H, rgb, 2);
	for (const V of views) { const m = map[V.name] = map[V.name] || { along: 'all', sides: {}, middle: [0, 0, 1, 1] }; if (FILE[V.name]) m.file = FILE[V.name]; m.sides[V.side] = [V.ox - V.x0, V.oy + V.y1, V.ox, V.oy, V.ox + V.w, V.oy + V.h, V.px.filter(Boolean).length]; }   // (the last one: how many of the box's dots are really it, for the blood)
	fs.writeFileSync(path.join(__dirname, who + '.json'), JSON.stringify(map));
	{ const S = 64, bits = Buffer.alloc(S * S * 4 * 3), put = (x, y, R, v) => { const c = R[clamp(Math.round(clamp(v) * (R.length - 1) + ((x + y) & 1 ? 0.1 : -0.1)), 0, R.length - 1)]; for (let k = 0; k < 3; k++) bits[(y * S + x) * 3 + k] = c[k]; };   // (a metre of each, one under the other: meat, where it ends, bone, torn hide)
		for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) { const a = x / 5.3334 + Math.sin(y / S * Math.PI * 2 + 1) * 0.6, k = ((Math.floor(a) % 12) + 12) % 12, t = a - Math.floor(a), own = hash(k, 1), bit = hash(k, Math.floor(((y + own * 64) % 64) / 11), 3), v = 0.5 + (own - 0.5) * 0.3 + (bit > 0.74 ? 0.15 : bit < 0.24 ? -0.14 : 0) - (t < 0.2 ? 0.3 : 0) + (t > 0.4 && t < 0.7 ? 0.08 : 0), spot = hash(x >> 2, y >> 2, 6);
			put(x, y, C.meat, v); put(x, y + S, C.tendon, v + 0.05); put(x, y + S * 2, C.bone, 0.62 + (spot - 0.5) * 0.24 - (hash(x >> 1, y >> 3, 7) > 0.9 ? 0.35 : 0)); put(x, y + S * 3, spot > 0.8 ? BLOOD : TORN, 0.35 + (spot - 0.5) * 0.5); }
		png(who + '_loose.png', S, S * 4, bits, 2); }
	console.log(who, N + 'x' + H, 'views', views.length, 'colours', Object.keys(used).length);
}
