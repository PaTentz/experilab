// Draws the Blade himself for the pixel look (docs/pixel_look.md): node tools/painted/blade.js, then materials.js. First shapes.gd, once: it reads his shapes.
// Each piece of him is looked at from 2 to 5 sides, and each side is painted as a small picture: blade.png (his hide), blade_under.png (what's under it,
// phase 3), blade_nerves.png (where his blade lights up), blade_hung.png (the outline of the empty ones on the ropes); blade.json: which part of them goes where.
// The pictures can also be painted by hand: this file is only how they were first made, and running it again paints over yours.
const fs = require('fs'), path = require('path'), { png, SHAPES } = require('./png.js');
const PX = 64;   // pixels a metre: his thin limbs need more than the wall's 12 (ULTRAKILL's creatures have more than its walls too)
const hex = s => [0, 2, 4].map(i => parseInt(s.substr(i, 2), 16));
const R = {   // from dark to light
	hide: '0c0b12 24222b 403e48 5f5c63 7f7b7c 9d9892 bab4a7 d6d0c0'.split(' ').map(hex),
	cool: '0a0c12 1d2129 363c46 525a63 6e777d 8b9396 a8adaa c5c7be'.split(' ').map(hex),
	warm: '0e090a 281d1c 463731 665348 867060 a58e79 c2ac90 dac7a8'.split(' ').map(hex),
	blood: '090507 150b0c 22100f 311916 43261f'.split(' ').map(hex),
	cord: '030305 09090d 14141b'.split(' ').map(hex),
	meat: '080204 170508 2a080b 420d0f 5c1614 7b2a22 9c5744 b98f78'.split(' ').map(hex),
	steel: '07080c 14161d 282b34 434750 666a72 8f9296 b9bab8 e2e1da'.split(' ').map(hex)};
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t;
const hash = (x, y, k = 0) => { const h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };
const smooth = t => t * t * (3 - 2 * t);
const blotch3 = (x, y, z, s, k) => { x /= s; y /= s; z /= s; const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), u = smooth(x - X), v = smooth(y - Y), w = smooth(z - Z), h = (a, b, c) => hash(X + a + (Z + c) * 57, Y + b, k); return mix(mix(mix(h(0, 0, 0), h(1, 0, 0), u), mix(h(0, 1, 0), h(1, 1, 0), u), v), mix(mix(h(0, 0, 1), h(1, 0, 1), u), mix(h(0, 1, 1), h(1, 1, 1), u), v), w); };

// ------------------------------------------------------------------ his shapes
const bin = fs.readFileSync(path.join(SHAPES, 'blade.bin')); let o = 0;
const u32 = () => { const v = bin.readUInt32LE(o); o += 4; return v; }, mesh = {};
const str = () => { const n = u32(), s = bin.toString('utf8', o, o + n); o += n; return s; };
while (o < bin.length) { const name = str(); str(); const nv = u32(), ni = u32(); mesh[name] = { v: new Float32Array(bin.buffer.slice(bin.byteOffset + o, bin.byteOffset + o + nv * 40)), i: new Uint32Array(bin.buffer.slice(bin.byteOffset + o + nv * 40, bin.byteOffset + o + nv * 40 + ni * 4)) }; o += nv * 40 + ni * 4; }
// the sides: [which way across the picture, which way down it (minus), which way it looks from]
const SIDE = { F: [0, 1, 2, -1], B: [0, 1, 2, 1], L: [2, 1, 0, -1], R: [2, 1, 0, 1], T: [0, 2, 1, 1], D: [0, 2, 1, -1], U: [2, 0, 1, 1], V: [2, 0, 1, -1] };   // (U and V: from above and below, for what lies along Z)
const ORDER = { y: ['F', 'B', 'L', 'R', 'T'], z: ['U', 'V', 'L', 'R'], blade: ['L', 'R'] };
const PART = {   // axis, how light by itself
	head: ['y', 0.05], chest: ['y', 0], belly: ['y', -0.03], hips: ['y', -0.02], thigh_r: ['y', 0], thigh_l: ['y', 0], shin_r: ['y', 0], shin_l: ['y', 0], arm_r: ['y', 0], arm_l: ['y', 0], forearm_l: ['y', 0], hand_l: ['y', 0],
	foot_r: ['z', -0.05], foot_l: ['z', -0.05], sleeve: ['z', -0.04], steel: ['blade', 0], worn: ['y', 0.04] };
const isCord = (m, a) => m.v[a * 10 + 9] > 0.9;

function look(name, side) {   // what you see of a piece from there, one dot = 1/PX metre
	const m = mesh[name], [U, W, D, way] = SIDE[side], SS = 4, nv = m.v.length / 10;
	let lo = [1e9, 1e9], hi = [-1e9, -1e9]; for (let i = 0; i < nv; i++) { const a = m.v[i * 10 + U], b = m.v[i * 10 + W]; lo = [Math.min(lo[0], a), Math.min(lo[1], b)]; hi = [Math.max(hi[0], a), Math.max(hi[1], b)]; }
	const x0 = Math.floor(lo[0] * PX) - 1, y1 = Math.ceil(hi[1] * PX) + 1, w = Math.ceil(hi[0] * PX) + 1 - x0, h = y1 - (Math.floor(lo[1] * PX) - 1), W2 = w * SS, H2 = h * SS;
	const z = new Float32Array(W2 * H2).fill(-1e9), tri = new Int32Array(W2 * H2).fill(-1), ba = new Float32Array(W2 * H2 * 2);
	for (let t = 0; t < m.i.length; t += 3) { const ids = [m.i[t], m.i[t + 1], m.i[t + 2]]; if (name !== 'sleeve' && ids.every(q => isCord(m, q)) && (name !== 'hips' || true) && !loose(m, ids)) continue;
		const p = ids.map(q => [(m.v[q * 10 + U] * PX - x0) * SS, (y1 - m.v[q * 10 + W] * PX) * SS, m.v[q * 10 + D] * way]);
		const ar = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]); if (Math.abs(ar) < 1e-9) continue;
		for (let y = Math.max(0, Math.floor(Math.min(p[0][1], p[1][1], p[2][1]))); y <= Math.min(H2 - 1, Math.max(p[0][1], p[1][1], p[2][1])); y++) for (let x = Math.max(0, Math.floor(Math.min(p[0][0], p[1][0], p[2][0]))); x <= Math.min(W2 - 1, Math.max(p[0][0], p[1][0], p[2][0])); x++) {
			const X = x + 0.5, Y = y + 0.5, b = ((X - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (Y - p[0][1])) / ar, c = ((p[1][0] - p[0][0]) * (Y - p[0][1]) - (X - p[0][0]) * (p[1][1] - p[0][1])) / ar; if (b < -1e-6 || c < -1e-6 || b + c > 1 + 1e-6) continue;
			const d = p[0][2] * (1 - b - c) + p[1][2] * b + p[2][2] * c, i = y * W2 + x; if (d > z[i]) { z[i] = d; tri[i] = t; ba[i * 2] = b; ba[i * 2 + 1] = c; } } }
	const px = new Array(w * h).fill(null);
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let n = 0; const s = new Float32Array(10);
		for (let j = 0; j < SS; j++) for (let i = 0; i < SS; i++) { const q = (y * SS + j) * W2 + x * SS + i; if (tri[q] < 0) continue; n++; const b = ba[q * 2], c = ba[q * 2 + 1]; for (let k = 0; k < 10; k++) s[k] += m.v[m.i[tri[q]] * 10 + k] * (1 - b - c) + m.v[m.i[tri[q] + 1] * 10 + k] * b + m.v[m.i[tri[q] + 2] * 10 + k] * c; }
		if (n < 3) continue; for (let k = 0; k < 10; k++) s[k] /= n; const l = Math.hypot(s[3], s[4], s[5]) || 1; px[y * w + x] = { p: [s[0], s[1], s[2]], n: [s[3] / l, s[4] / l, s[5] / l], red: s[6], open: s[7], blue: s[8], dark: s[9], face: (s[3 + D] / l) * way, x, y }; }
	return { name, side, w, h, x0, y1, px, way, U, W, D };
}
function loose(m, ids) { return ids.some(q => m.v[q * 10 + 7] < 0.0); }

// ------------------------------------------------------------------ the paint
const PIV = { head: 2.60, chest: 2.02, belly: 1.62, hips: 1.52 };
// pieces of hide from somebody else: which one this spot is on (0: his own)
function patch(name, [x, y, z]) {
	switch (name) {
		case 'head': return z > 0.045 && y > 0.15 ? 1 : 0;
		case 'chest': return x < -0.06 && y > 0.04 && y < 0.25 - x * 0.2 && z < 0.05 ? 2 : z > 0.07 && x > 0.03 && y > 0.14 && y < 0.42 ? 1 : 0;
		case 'thigh_r': return y < -0.22 && y > -0.48 && x > 0.0 && z < 0.06 ? 2 : 0;
		case 'shin_r': return y < -0.34 ? 1 : 0;
		case 'arm_r': return y < -0.36 ? 1 : 0;
		case 'forearm_l': return y < -0.42 ? 2 : 0;
		case 'hand_l': return 2;
		case 'foot_r': return 1;
		case 'sleeve': return 1; }
	return 0; }
const HIDE = ['hide', 'warm', 'cool'];

function paint(V, under) {
	const { name, side, w, h, px } = V, tone = PART[name][1], out = new Array(w * h).fill(null), at = (x, y) => x < 0 || y < 0 || x >= w || y >= h ? null : px[y * w + x], D = V.D;
	const deep = q => q.p[D] * V.way;
	for (const q of px) { if (!q) continue; const [x, y, z] = q.p, X = Math.round(x * PX), Y = Math.round(y * PX), Zz = Math.round(z * PX);
		// how it's lit, painted in: light from above, dark where it bends away, every fold and rib drawn stronger than it is
		let ny = 0, nf = 0, n = 0, dip = 0; for (let dy = -4; dy <= 4; dy++) for (let dx = -3; dx <= 3; dx++) { const e = at(q.x + dx, q.y + dy); if (!e || Math.abs(deep(e) - deep(q)) > 0.05) continue; ny += e.n[1]; nf += e.face; n++; }
		for (const [dx, dy] of [[2, 0], [-2, 0], [0, 2], [0, -2], [4, 2], [-4, 2], [0, -4]]) { const e = at(q.x + dx, q.y + dy); if (e) dip += clamp((deep(e) - deep(q)) * PX / 2, -0.5, 2) / 7; }
		let v = 0.62 + 0.20 * q.n[1] + 0.26 * (Math.max(q.face, 0) - 0.75) + (name === 'worn' ? 0.2 : 0.70) * (q.n[1] - ny / n) + (name === 'worn' ? 0.2 : 0.6) * (q.face - nf / n) - dip * 0.42 - (1 - clamp(q.open)) * 0.35 + tone;
		const b = blotch3(x, y, z, 0.11, 5), s = blotch3(x, y, z, 0.035, 9); let ramp = 'hide';
		if (name === 'steel') { out[q.y * w + q.x] = steel(q, V, v); continue; }
		if (under) {   // muscle: long strands along him, white where they end
			ramp = 'meat'; const strand = Math.floor(Math.atan2(x, z) * 9 + Math.sin(y * 7) * 0.9), f = hash(strand, Math.floor(y * PX / 13 + hash(strand, 1) * 5), 3); v = (v - 0.66) * 1.1 + 0.44 + (f > 0.72 ? 0.12 : f < 0.3 ? -0.14 : 0); if (q.blue > 0.5 && f > 0.4) v += 0.22; if (b > 0.7) v -= 0.10; }
		else {
			const k = patch(name, q.p); ramp = HIDE[k]; v += [0, -0.06, -0.06][k];
			v += b > 0.68 ? -0.07 : 0;   // (worn darker in a few flat places)
			if (z > 0.05 && Math.abs(x) < 0.03 && (name === 'chest' || name === 'belly')) v += Math.abs(x) > 0.017 ? -0.10 : (Y + 400) % 5 === 0 ? -0.26 : (Y + 400) % 5 === 1 ? 0.12 : 0;   // (his spine)
			if (name === 'head' && z < 0.02) { for (const e of [-1, 1]) { const d = Math.hypot((x - e * 0.062) / 0.040, (y - 0.250 + Math.abs(x) * 0.2) / 0.034); if (d < 0.8) v = 0.04; else if (d < 1.2) v = Math.min(v, 0.30); else if (d < 1.75 && y > 0.268) v += 0.10; } const c = Math.hypot((Math.abs(x) - 0.075) / 0.035, (y - 0.13) / 0.065); if (c < 1) v -= 0.09; }   // (where eyes would be; hollow cheeks)
			// old blood, dried nearly black: fingers and toes, the arm he made into a blade, a few runs down from the long seam
			let old = false; const rag = hash(X + Zz * 3, 4) * 0.09;
			if (name === 'sleeve') old = z < -0.12 - rag;
			if (name === 'arm_r') old = y < -0.60 + rag;
			if (name === 'hand_l') old = y < -0.15 - rag;
			if (name.startsWith('foot')) old = z < -0.15 - rag;
			if ((name === 'chest' || name === 'belly') && z < 0 && Math.abs(X) > 0 && Math.abs(X) < 6 && hash(X, name.length, 7) > 0.55) { const top = 0.16 + hash(X, 5) * 0.2; old = y < top && y > top - 0.10 - hash(X, 6) * 0.16; }
			if (name === 'worn') { v -= 0.02; if (y > -0.03 && Math.abs(x) < 0.09) v = 0.12; const up = hash(Math.round(Math.abs(x) * PX), Zz >> 1, 6); old = y < -2.42 + up * 0.22 || (Math.abs(X) < 9 && z < 0.05 && hash(X, 3, 7) > 0.6 && y < -0.1 && y > -0.5 - rag * 4); }
			if (q.dark > 0.45 && name !== 'sleeve') { ramp = 'warm'; v = v * 0.6 - 0.04 + (hash(X, 3) - 0.5) * 0.12; }   // (torn ends)
			if (old) { ramp = 'blood'; v = v * 0.95 - 0.02; } }
		out[q.y * w + q.x] = { ramp, v, dot: ((q.x + q.y) & 1 ? 1 : -1) * (under ? 0.13 : 0.05) }; }
	if (name === 'steel' || under) return out;
	// where a piece of somebody else's hide begins: a dark line, a short stitch over it now and then
	const cord = (x, y, v) => { if (at(x, y)) out[y * w + x] = { ramp: 'cord', v, dot: 0 }; };
	const edge = q => { const e = out[q.y * w + q.x]; if (e && e.ramp !== 'cord') { e.v = e.ramp === 'blood' ? 0 : 0.20; e.dot = 0; } };
	for (const q of px) { if (!q) continue; const k = patch(name, q.p), a = at(q.x + 1, q.y), b = at(q.x, q.y + 1); const beside = (e) => e && patch(name, e.p) !== k && Math.abs(deep(e) - deep(q)) < 0.04;
		if (beside(a)) { edge(q); if (q.y % 6 === 0) for (const d of [-1, 0, 1]) cord(q.x + d, q.y, 0.4); } else if (beside(b)) { edge(q); if (q.x % 6 === 0) for (const d of [-1, 0, 1]) cord(q.x, q.y + d, 0.4); } }
	return out;
}
function steel(q, V, v) {   // edge down, back up; black nerves in it
	const [x, y, z] = q.p, t = clamp((z + 0.18) / -2.77), bow = 0.16 * t * t - 0.03 * Math.sin(t * 9) * (1 - t), wide = (0.055 + 0.085 * Math.min(t / 0.16, 1)) * (1 - 0.3 * t) * Math.sqrt(clamp((1 - t) / 0.16)) + 0.002, k = (y - bow + wide) / (2 * wide);   // 0 at its edge, 1 at its back
	let l = k < 0.27 ? 1 : k < 0.36 ? 0.30 : k < 0.62 ? 0.80 : k < 0.86 ? 0.66 : k <= 1.05 ? 0.36 : 0.45 + 0.5 * clamp((k - 1) * 0.6);
	if (k >= 0.36 && k < 1) { const g = hash(q.x >> 2, q.y >> 1, 8); l += g > 0.90 ? 0.13 : g < 0.12 ? -0.15 : 0; }   // (marks of use)
	
	const nerve = q.blue > 0.42; if (nerve) l = 0.05;
	if (k < 0.27 && hash(q.x >> 1, 1, 2) > 0.88) l -= 0.45;   // (nicks)
	if (z > -0.42 && hash(q.x >> 1, q.y >> 1, 4) > 0.45) return { ramp: 'blood', v: 0.45, dot: 0, nerve: nerve ? 1 : 0 };
	return { ramp: nerve ? 'cord' : 'steel', v: l, dot: 0, nerve: nerve ? 1 : clamp(q.blue * 0.3) }; }

// ------------------------------------------------------------------ all of it on one sheet
const views = []; for (const name in PART) for (const side of ORDER[PART[name][0]]) views.push(look(name, side));
for (const s of [0.09]) { const T = { name: 'strip', side: 'T', w: 16, h: 70, x0: -8, y1: 3, px: [], way: 1, U: 0, W: 2, D: 1 }; for (let y = 0; y < T.h; y++) for (let x = 0; x < T.w; x++) T.px.push({ p: [(x - 7.5) / PX, 0, (3 - y) / PX], n: [0, 1, 0], open: 1, red: 0, blue: 0, dark: 0, face: 1, x, y }); views.push(T); PART.strip = ['z', -0.32]; }
const order = [...views].sort((a, b) => b.h - a.h), N = 512; let X = 0, Y = 0, row = 0;
for (const V of order) { if (X + V.w + 2 > N) { X = 0; Y += row + 2; row = 0; } V.ox = X + 1; V.oy = Y + 1; X += V.w + 2; row = Math.max(row, V.h); }
const H = Math.ceil((Y + row + 2) / 4) * 4; console.log('sheet', N, 'x', H, 'views', views.length);
const map = { px: PX, size: [N, H] };
for (const under of [false, true]) {
	const rgb = Buffer.alloc(N * H * 3), nerves = Buffer.alloc(N * H), done = new Uint8Array(N * H), used = {};
	for (const V of views) { const o2 = paint(V, under); for (let y = 0; y < V.h; y++) for (let x = 0; x < V.w; x++) { const e = o2[y * V.w + x]; if (!e) continue; const C = R[e.ramp], c = C[clamp(Math.round(clamp(e.v) * (C.length - 1) + e.dot), 0, C.length - 1)], i = (V.oy + y) * N + V.ox + x; done[i] = 1; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = c[k]; nerves[i] = (e.nerve || 0) * 255; used[c] = (used[c] || 0) + 1; } }
	// what no piece uses takes the colour beside it (or dark lines would show where two sides meet)
	for (let r = 0; r < 24; r++) { const was = Uint8Array.from(done); for (let y = 0; y < H; y++) for (let x = 0; x < N; x++) { const i = y * N + x; if (was[i]) continue; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const xx = x + a, yy = y + b; if (xx < 0 || yy < 0 || xx >= N || yy >= H || !was[yy * N + xx]) continue; const j = yy * N + xx; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = rgb[j * 3 + k]; nerves[i] = nerves[j]; done[i] = 1; break; } } }
	png(under ? 'blade_under.png' : 'blade.png', N, H, rgb, 2); if (!under) png('blade_nerves.png', N, H, nerves, 0);
	const all = Object.values(used).sort((a, b) => b - a), sum = all.reduce((a, b) => a + b); let c = 0, n = 0; for (const u of all) { c += u; n++; if (c > sum * 0.9) break; } console.log(under ? 'under' : 'hide', 'colours', all.length, 'that do 90%:', n);
}
for (const V of views) { const m = map[V.name] = map[V.name] || { along: PART[V.name][0], sides: {} }; m.sides[V.side] = [V.ox - V.x0, V.oy + V.y1, V.ox, V.oy, V.ox + V.w, V.oy + V.h, V.px.filter(Boolean).length]; }   // (the last one: how many of the box's dots are really him, for the blood)
for (const name in PART) { if (!mesh[name]) continue; const m = mesh[name], z = PART[name][0] !== 'y', A = [], B = []; for (let i = 0; i < m.v.length / 10; i++) { if (m.v[i * 10 + 9] > 0.4) continue; A.push(m.v[i * 10]); B.push(m.v[i * 10 + (z ? 1 : 2)]); } const mid = a => { a.sort((p, q) => p - q); const l = a[Math.floor(a.length * 0.03)], h = a[Math.floor(a.length * 0.97)]; return [(l + h) / 2, (h - l) / 2]; }; const a = mid(A), b = mid(B); map[name].middle = [a[0], b[0], a[1], b[1]].map(v => +v.toFixed(4)); }
map.strip.middle = [0, 0, 1, 0.0001];
{ const V = views.find(v => v.name === 'worn' && v.side === 'F'); png('blade_hung.png', V.w, V.h, Buffer.from(V.px.map(q => q ? 255 : 0)), 0); }
fs.writeFileSync(path.join(__dirname, 'blade.json'), JSON.stringify(map));
