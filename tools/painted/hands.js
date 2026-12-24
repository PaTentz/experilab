// Draws what's in your hands for the pixel look (docs/pixel_look.md): node tools/painted/hands.js, then materials.js. First shapes.gd, once: it reads the shapes
// of the arms, the sword and the hand cannon. Each piece is looked at from its six sides, and each side is painted as a small picture: hands.png; hands.json: which
// part of it goes where; hands_blood.png: where blood gets on them, and when. What burns in them (the fire, the glass, the screen) isn't painted: that moves.
// The pictures can also be painted by hand: this file is only how they were first made, and running it again paints over yours.
const fs = require('fs'), path = require('path'), { png, SHAPES } = require('./png.js');
const DENSE_OF = { hand_gun_r: 445 };   // (the game shows this one 1.85 times as big, right beside the gun: more dots, so a dot looks as big on both)
const DENSE = { sword: 320, player: 320, hand_cannon: 240 };   // pixels a metre: about 4 or 5 of the screen's to one of these, as on the wall
const hex = s => [0, 2, 4].map(i => parseInt(s.substr(i, 2), 16)), ramp = s => s.split(' ').map(hex);
const R = {   // from dark to light
	steel: ramp('07080d 10131b 1d222d 2e3543 454e5e 636d7d 8d97a5 c8ced5'), alloy: ramp('0a0b10 171a21 292e37 414853 5e6672 818a95 abb2b9 dcdfe0'),
	black: ramp('050609 0b0d12 151920 222831 343b46 4e5661 76808b b0b7be'), dark: ramp('040406 08090c 0f1115 191c21 262a30 3a3f46 585e65 898e93'),
	leather: ramp('0a0a0c 151518 232328 34343b 494951 636269 848187 aca8ab'), brass: ramp('120a05 2a1808 4a2c0e 704616 986423 c0893a ddb060 f3dc9a'),
	bone: ramp('1b1410 3a2e25 5d4d3e 85725d a8967c c6b698 ddd2b8 f1ebd8'), hose: ramp('060304 12060a 23090e 3a0f13 551519 742224 97403c c27a6c'),
	blood: ramp('080304 160607 280a0a 3f100e 5a1814') };
const MADE = {   // what the game makes it of: [colours, how light a flat of it is, how much it's worn at its edges]
	gun_steel: ['steel', 0.34, 0.30], steel: ['black', 0.34, 0.22], alloy: ['alloy', 0.34, 0.16], dark: ['dark', 0.36, 0.20], leather: ['leather', 0.30, 0.2],
	grey_leather: ['leather', 0.46, 0.20], old_brass: ['brass', 0.42, 0.18], pale_plate: ['bone', 0.62, 0.24], black_hose: ['hose', 0.34, 0.10] };
const ROUND = /drum|hoses|coils|collars|bands|wraps|\/grip/;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, t) => a + (b - a) * t;
const hash = (x, y, k = 0) => { const h = Math.sin(x * 127.1 + y * 311.7 + k * 74.7) * 43758.5453; return h - Math.floor(h); };
const smooth = t => t * t * (3 - 2 * t);
const blotch = (x, y, k) => { const X = Math.floor(x), Y = Math.floor(y), u = smooth(x - X), v = smooth(y - Y); return mix(mix(hash(X, Y, k), hash(X + 1, Y, k), u), mix(hash(X, Y + 1, k), hash(X + 1, Y + 1, k), u), v); };

// ------------------------------------------------------------------ the shapes
const bin = fs.readFileSync(path.join(SHAPES, 'hands.bin')); let o = 0;
const u32 = () => { const v = bin.readUInt32LE(o); o += 4; return v; }, str = () => { const n = u32(), s = bin.toString('utf8', o, o + n); o += n; return s; };
const pieces = [];
while (o < bin.length) { const key = str(), mat = str(), nv = u32(), ni = u32(), v = new Float32Array(bin.buffer.slice(bin.byteOffset + o, bin.byteOffset + o + nv * 40)), i = new Uint32Array(bin.buffer.slice(bin.byteOffset + o + nv * 40, bin.byteOffset + o + nv * 40 + ni * 4)); o += nv * 40 + ni * 4; if (MADE[mat]) pieces.push({ key, mat, v, i, set: key.includes('/player/') ? 'player' : key.includes('/sword/') ? 'sword' : 'hand_cannon' }); }
// the six sides: [which way across, which way down (minus), which way it looks from, from its plus or its minus end]
const SIDES = [[2, 1, 0, 1], [2, 1, 0, -1], [0, 2, 1, 1], [0, 2, 1, -1], [0, 1, 2, 1], [0, 1, 2, -1]];
const LEAN = [1.0, 1.03, 1.015];   // (a slope of exactly 45 degrees: the same side every time; in_your_hands.gdshader has the same numbers)
const sideOf = n => { const a = [0, 1, 2].map(k => Math.abs(n[k]) * LEAN[k]), k = a[0] >= a[1] && a[0] >= a[2] ? 0 : a[1] >= a[2] ? 1 : 2; return k * 2 + (n[k] >= 0 ? 0 : 1); };

function look(P, s) {   // the triangles of a piece that face this way, one dot = 1 / px metre
	const [U, W, D, way] = SIDES[s], px = DENSE_OF[P.key.replace(/.*\//, '').replace(/\..*/, '')] || DENSE[P.set], SS = 4, v = P.v, tris = [];
	for (let t = 0; t < P.i.length; t += 3) { const ids = [P.i[t], P.i[t + 1], P.i[t + 2]]; if (ids.some(q => sideOf([v[q * 10 + 3], v[q * 10 + 4], v[q * 10 + 5]]) === s)) tris.push(ids); }
	if (!tris.length) return null;
	let lo = [1e9, 1e9], hi = [-1e9, -1e9]; for (const ids of tris) for (const q of ids) { const a = v[q * 10 + U], b = v[q * 10 + W]; lo = [Math.min(lo[0], a), Math.min(lo[1], b)]; hi = [Math.max(hi[0], a), Math.max(hi[1], b)]; }
	const x0 = Math.floor(lo[0] * px), y1 = Math.ceil(hi[1] * px), w = Math.max(Math.ceil(hi[0] * px) - x0, 1), h = Math.max(y1 - Math.floor(lo[1] * px), 1), W2 = w * SS, H2 = h * SS;
	const z = new Float32Array(W2 * H2).fill(-1e9), own = new Int32Array(W2 * H2).fill(-1), ba = new Float32Array(W2 * H2 * 2);
	tris.forEach((ids, t) => { const p = ids.map(q => [(v[q * 10 + U] * px - x0) * SS, (y1 - v[q * 10 + W] * px) * SS, v[q * 10 + D] * way]);
		const ar = (p[1][0] - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (p[1][1] - p[0][1]); if (Math.abs(ar) < 1e-9) return;
		for (let y = Math.max(0, Math.floor(Math.min(p[0][1], p[1][1], p[2][1]))); y <= Math.min(H2 - 1, Math.max(p[0][1], p[1][1], p[2][1])); y++) for (let x = Math.max(0, Math.floor(Math.min(p[0][0], p[1][0], p[2][0]))); x <= Math.min(W2 - 1, Math.max(p[0][0], p[1][0], p[2][0])); x++) {
			const X = x + 0.5, Y = y + 0.5, b = ((X - p[0][0]) * (p[2][1] - p[0][1]) - (p[2][0] - p[0][0]) * (Y - p[0][1])) / ar, c = ((p[1][0] - p[0][0]) * (Y - p[0][1]) - (X - p[0][0]) * (p[1][1] - p[0][1])) / ar; if (b < -1e-6 || c < -1e-6 || b + c > 1 + 1e-6) continue;
			const d = p[0][2] * (1 - b - c) + p[1][2] * b + p[2][2] * c, i = y * W2 + x; if (d > z[i]) { z[i] = d; own[i] = t; ba[i * 2] = b; ba[i * 2 + 1] = c; } } });
	const dots = new Array(w * h).fill(null);
	for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let n = 0, worn = 0; const a = new Float32Array(10);
		for (let j = 0; j < SS; j++) for (let i = 0; i < SS; i++) { const q = (y * SS + j) * W2 + x * SS + i; if (own[q] < 0) continue; n++; const b = ba[q * 2], c = ba[q * 2 + 1], ids = tris[own[q]]; for (let k = 0; k < 10; k++) a[k] += v[ids[0] * 10 + k] * (1 - b - c) + v[ids[1] * 10 + k] * b + v[ids[2] * 10 + k] * c; worn = Math.max(worn, v[ids[0] * 10 + 6] * (1 - b - c) + v[ids[1] * 10 + 6] * b + v[ids[2] * 10 + 6] * c); }
		if (n < 2) continue; for (let k = 0; k < 10; k++) a[k] /= n; const l = Math.hypot(a[3], a[4], a[5]) || 1;
		dots[y * w + x] = { p: [a[0], a[1], a[2]], n: [a[3] / l, a[4] / l, a[5] / l], worn: mix(a[6], worn, 0.5), open: clamp(a[7]), fire: clamp(a[8]), deep: a[D] * way, x, y }; }
	return { P, s, w, h, x0, y1, dots, px, U, W, D };
}

// ------------------------------------------------------------------ the paint
function paint(V) {
	const { P, w, h, dots, px } = V, [ink, flat, wear] = MADE[P.mat], out = new Array(w * h).fill(null), round = ROUND.test(P.key), name = P.key.replace(/.*\//, '').replace(/\..*/, ''), seed = P.key.length * 3 + V.s * 17;
	const at = (x, y) => x < 0 || y < 0 || x >= w || y >= h ? null : dots[y * w + x], step = 1.6 / px;
	const near = (q, dx, dy) => { const e = at(q.x + dx, q.y + dy); return e && Math.abs(e.deep - q.deep) < step * 1.6 && e.n[0] * q.n[0] + e.n[1] * q.n[1] + e.n[2] * q.n[2] > 0.72 ? e : null; };
	// how far each dot is from the end of its own plate
	let ring = dots.filter(Boolean), d = 0; for (const q of ring) q.in = 99;
	ring = ring.filter(q => !near(q, 1, 0) || !near(q, -1, 0) || !near(q, 0, 1) || !near(q, 0, -1)); while (ring.length && d < 40) { for (const q of ring) q.in = Math.min(q.in, d); d++; const next = []; for (const q of ring) for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const e = near(q, a, b); if (e && e.in > d) { e.in = d; next.push(e); } } ring = next; }
	const big = q => { let m = 0; for (let k = 1; k < 12; k++) for (const [a, b] of [[k, 0], [-k, 0], [0, k], [0, -k]]) { const e = at(q.x + a, q.y + b); if (e && e.in < 99) m = Math.max(m, e.in); } return m; };
	const up = P.set === 'player' ? [0.25, 0.35, 0.9] : P.set === 'sword' ? [0.75, 0.6, -0.1] : [0.15, 0.97, 0.1];
	for (const q of dots) { if (!q) continue; const X = q.x + V.x0, Y = V.y1 - q.y, [x, y, z] = q.p;
		const mine = P.set === 'player', bevel = P.set === 'hand_cannon' && P.mat === 'gun_steel' && q.worn > 0.55;   // (a bevel of the hand cannon is one even tone here: its own shape draws the bright edge, straight: `wear` in arms.gd)
		let v = flat + (mine ? 0.10 : 0.20) * (q.n[0] * up[0] + q.n[1] * up[1] + q.n[2] * up[2]) - (1 - q.open) * 0.15, use = ink, dot = 0;
		v += (blotch(X / 9, Y / 9, seed) - 0.5) * (mine ? 0.05 : P.set === 'hand_cannon' ? 0.24 : 0.12);
		if (!round && !bevel) {
			// a plate: light along the edges the light falls on, dark along the others, a line a little way in, a rivet now and then
			const ex = (near(q, 1, 0) ? 0 : 1) - (near(q, -1, 0) ? 0 : 1), ey = (near(q, 0, 1) ? 0 : 1) - (near(q, 0, -1) ? 0 : 1), away = -ex * 0.6 - ey;   // (which way out of the plate it is from here: up and left is where the light is)
			if (q.in === 0 && away > 0.3) v += 0.16; else if (q.in === 0 && away < -0.3) v -= 0.15;
			const m = P.set === 'sword' && name === 'blade' ? 0 : big(q);
			if (m >= 6 && q.in === 3 && P.set !== 'player' && flatHere(q, near)) v -= 0.12;
			if (m >= 7 && q.in >= 5 && q.in <= 6 && P.set === 'hand_cannon' && P.mat !== 'grey_leather' && flatHere(q, near)) { const a = (X + 1000) % 11, b = (Y + 1000) % 11; if (a < 2 && b < 2) v += a + b === 0 || (a === 0 && b === 1) ? 0.26 : -0.24; }
		}
		// worn bare along its edges, broken up
		if (q.worn > 0.62 && !bevel) v += wear * (P.set === 'player' || hash(X >> 1, Y >> 1, 3) > 0.2 ? 1 : 0.4) * clamp((q.worn - 0.5) * 2.4);
		// scratches: short, slanted
		if (ink !== 'leather' && ink !== 'hose' && P.set !== 'player') { const s = Math.floor((Y + 500 + 9 * hash(X, 5)) / 7), g = hash(X, s, seed); if (g > 0.968 && !bevel) v += Math.floor(Y + 500 + 9 * hash(X, 5)) % 7 === 0 ? -0.16 : 0.17; else if (g < 0.02) v -= 0.14; }   // (joined and straight)
		[v, use] = special(name, P, q, V, v, use, X, Y);
		out[q.y * w + q.x] = { use, v, dot }; }
	return out;
}
const flatHere = (q, near) => [[2, 0], [-2, 0], [0, 2], [0, -2]].every(([a, b]) => { const e = near(q, a, b); return e && e.n[0] * q.n[0] + e.n[1] * q.n[1] + e.n[2] * q.n[2] > 0.995; });   // (only on a flat: on a curve these lines go wavy)
function special(name, P, q, V, v, use, X, Y) {
	const [x, y, z] = q.p;
	if (name === 'blade') {   // it lies along z: the guard at -0.06, its tip at -1.045; its glowing edge is at +x, and it curves to -x
		const flat = Math.abs(q.n[1]) > 0.6, t = clamp((-z - 0.06) / 0.985);
		if (flat) { const [lo, hi] = across(V, q.y), k = clamp((hi - x) / Math.max(hi - lo, 1e-4));   // 0 at its edge, 1 at its back (it curves: measured where it is)
			const l = Z(q, V), cut = hash(Math.floor((l + 3 * Math.floor(k * 5)) / 5), Math.floor(k * 5), 23), low = blotch(X / 4, l / 7, 4);
			// (the slit with the fire is in its middle: what you see is its edge and its back, from far along: so the marks go along it, short)
			if (k < 0.46) v = (k < 0.36 ? 0.74 : 0.50) + (low - 0.5) * 0.30 + (cut > 0.84 ? -0.34 : cut < 0.14 ? 0.18 : 0);
			else v = 0.34 + (low - 0.5) * 0.46 + (cut > 0.88 ? 0.28 : cut < 0.12 ? -0.24 : 0) - (k > 0.93 ? 0.12 : 0);
			// dried blood from its tip down, and where it ran along the edge
			const run = 0.80 - 0.26 * hash(Math.floor(k * 6), 21); if (t > run && blotch(X / 3, Z(q, V) / 8, 6) > 0.42 && k > 0.30) return [0.30 + 0.5 * blotch(X / 2, Z(q, V) / 4, 8), 'blood']; } }
	if (/^(forearm|upper_arm|hand)_/.test(name)) {   // his arm: old iron along its length: rubbed bare in patches, scratched, a clear light side and dark side
		const arm = !name.startsWith('hand'), b = blotch(X / (arm ? 3.5 : 3), Y / (arm ? 9 : 4), 11), much = arm || P.mat === 'dark' ? 1 : 0.7;
		v += 0.05 * (q.n[2] * 0.9 + q.n[0] * 0.3);
		if (b > 0.60) v += 0.19 * much; else if (b < 0.36) v -= 0.17 * much;
		if (q.open < 0.55 && blotch(X / 2, Y / 3, 14) > 0.4) v -= 0.12;   // (dirt where nothing reaches)
		if (arm && q.n[2] * q.n[2] + q.n[0] * q.n[0] > 0.8 && P.mat === 'dark') { const r = ((Y % 13) + 13) % 13; if (r === 0) v -= 0.2; else if (r === 1) v += 0.14; }   // (rings along the rods)
		v = Math.min(v, 0.70);
		if (hash(X, Math.floor((Y + 500 + 5 * hash(X, 3)) / 7), 19) > (arm ? 0.955 : 0.975)) v += 0.18; }
	if (P.mat === 'old_brass' && blotch(X / 3, Y / 3, 13) > 0.55) v -= 0.26;   // (black in it)
	if (name === 'hoses') { const b = blotch(X / 3, Y / 3, 16); v += b > 0.6 ? 0.18 : b < 0.38 ? -0.18 : 0; }
	if (name === 'wraps') { v += (hash(Math.floor(z * 60), Math.floor(Math.atan2(y, x) * 3), 5) - 0.5) * 0.10; if (hash(X >> 1, Y >> 1, 15) > 0.965) v -= 0.18; }
	if (name === 'claw') { const t = clamp(-z / 0.147); if (t > 0.62 && blotch(X / 3, Y / 3, 9) > 0.35) return [0.35 + 0.4 * blotch(X / 2, Y / 2, 3), 'blood']; if (blotch(X / 5, Y / 2.5, 2) > 0.74) v -= 0.18; }
	return [v, use];
}
const across = (V, y) => { V.width = V.width || {}; if (!V.width[y]) { const a = []; for (let i = 0; i < V.w; i++) { const e = V.dots[y * V.w + i]; if (e && Math.abs(e.n[1]) > 0.6) a.push(e.p[0]); } V.width[y] = [Math.min(...a), Math.max(...a)]; } return V.width[y]; };
const Z = (q, V) => Math.round(q.p[2] * V.px);

// ------------------------------------------------------------------ all of it on one sheet
const views = []; for (const P of pieces) for (let s = 0; s < 6; s++) { const V = look(P, s); if (V) views.push(V); }
const order = [...views].sort((a, b) => b.h - a.h), N = 1024; let X = 0, Y = 0, row = 0;
for (const V of order) { if (X + V.w + 2 > N) { X = 0; Y += row + 2; row = 0; } V.ox = X + 1; V.oy = Y + 1; X += V.w + 2; row = Math.max(row, V.h); }
const H = Math.ceil((Y + row + 2) / 4) * 4, rgb = Buffer.alloc(N * H * 3), done = new Uint8Array(N * H), used = {};
for (const V of views) { const e2 = paint(V); for (let y = 0; y < V.h; y++) for (let x = 0; x < V.w; x++) { const e = e2[y * V.w + x]; if (!e) continue; const C = R[e.use], c = C[clamp(Math.round(clamp(e.v) * (C.length - 1) + e.dot), 0, C.length - 1)], i = (V.oy + y) * N + V.ox + x; done[i] = 1; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = c[k]; used[c] = (used[c] || 0) + 1; } }
for (let r = 0; r < 24; r++) { const was = Uint8Array.from(done); for (let y = 0; y < H; y++) for (let x = 0; x < N; x++) { const i = y * N + x; if (was[i]) continue; for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const xx = x + a, yy = y + b; if (xx < 0 || yy < 0 || xx >= N || yy >= H || !was[yy * N + xx]) continue; const j = yy * N + xx; for (let k = 0; k < 3; k++) rgb[i * 3 + k] = rgb[j * 3 + k]; done[i] = 1; break; } } }
png('hands.png', N, H, rgb, 2);
const all = Object.values(used).sort((a, b) => b - a), sum = all.reduce((a, b) => a + b); let c = 0, n = 0; for (const u of all) { c += u; n++; if (c > sum * 0.9) break; }
console.log('sheet', N, 'x', H, 'pieces', pieces.length, 'views', views.length, 'colours', all.length, 'that do 90%:', n);
const map = {}; for (const V of views) { const m = map[V.P.key] = map[V.P.key] || { px: V.px, made: V.P.mat, sides: {} }; m.sides[V.s] = [V.ox - V.x0, V.oy + V.y1, V.ox, V.oy, V.ox + V.w, V.oy + V.h]; }
fs.writeFileSync(path.join(__dirname, 'hands.json'), JSON.stringify(map));

// ------------------------------------------------------------------ blood: hands_blood.png (as big as hands.png)
// Red: when a dot gets dirty (1 = with the first drop, 255 = with the last, 0 = never). Green: how thick it is there. Each drop is one spot in space, so it goes round corners and over two parts.
{
	const map = Buffer.alloc(N * H * 3); let seed = 0; const rnd = () => hash(++seed, 7.3, 91), names = {};
	for (const V of views) { if (V.P.key.includes('hand_cannon/grip')) continue; const name = V.P.key.replace(/.*\//, '').replace(/\..*/, ''); (names[name] = names[name] || []).push(V); }   // (your hand is round the gun's grip)
	const spots = {
		blade: [95, () => { const t = Math.pow(rnd(), 1.5), long = 0.012 + 0.055 * rnd() * rnd(); return { c: [null, (rnd() < 0.5 ? -1 : 1) * 0.006, -1.035 + 0.93 * t], r: [0.004 + 0.009 * rnd(), 0.0075, long] }; }],
		guard: [14, null, 0.010], collars: [8, null, 0.008], wraps: [48, null, 0.011], grip: [24, null, 0.010], bands: [8, null, 0.008], cap: [5, null, 0.008] };
	for (const name in names) {
		const vs = names[name], dots = vs.flatMap(V => V.dots.filter(Boolean)); let how = spots[name];
		if (/^hand_/.test(name)) how = [75, null, 0.010]; else if (/^forearm_/.test(name)) how = [105, null, 0.009]; if (!how) continue;
		const lo = [0, 1, 2].map(k => dots.reduce((m, q) => Math.min(m, q.p[k]), 9)), hi = [0, 1, 2].map(k => dots.reduce((m, q) => Math.max(m, q.p[k]), -9)); if (/forearm|hand|blade/.test(name)) console.log(name, 'from', lo.map(v => v.toFixed(3)).join(' '), 'to', hi.map(v => v.toFixed(3)).join(' '));
		let hit = 0; const count = how[0];
		for (let i = 0; i < count; i++) {
			let s; if (how[1]) { s = how[1](); const near = dots.filter(q => Math.abs(q.p[2] - s.c[2]) < 0.004), e = near[Math.floor(rnd() * near.length)]; if (!e) continue; s.c[0] = e.p[0]; }
			else { let e; for (let k = 0; k < 6; k++) {
				e = dots[Math.floor(rnd() * dots.length)]; if (!/^forearm/.test(name) || rnd() < 1 - (e.p[1] - lo[1]) / (hi[1] - lo[1])) break;   // (more of it near the hand)
				}
				const r = how[2] * (0.25 + 1.1 * rnd() * rnd()); s = { c: e.p, r: [r, r * (1 + 1.5 * rnd()), r] }; }
			const when = 1 + Math.round(254 * i / (count - 1));
			for (const V of vs) for (const q of V.dots) { if (!q) continue; const d = Math.hypot((q.p[0] - s.c[0]) / s.r[0], (q.p[1] - s.c[1]) / s.r[1], (q.p[2] - s.c[2]) / s.r[2]) + (hash(q.x, q.y, V.s + 40) - 0.5) * 0.35; if (d > 1) continue;
				const k = ((V.oy + q.y) * N + V.ox + q.x) * 3; if (!map[k]) { map[k] = when; hit++; } map[k + 1] = Math.max(map[k + 1], d < 0.72 ? 200 : 90); }
		}
		if (/forearm|hand|blade/.test(name)) console.log('   dirty in the end:', Math.round(100 * hit / dots.length) + '%');
	}
	png('hands_blood.png', N, H, map, 2);
}
