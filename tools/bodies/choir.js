// The Choir: a bell of milky glass that drifts like a jellyfish. Its rim is one round mouth of human teeth,
// hundreds of wet hairs hang out of it, its note grows in the black threads in its middle.
// Its mouth is at y 0 (looking down, -Y), its crown at y 3. Shaders: assets/shaders/choir_*.gdshader.
//   glass: UV = round (metres), up it (metres); colour r = how high 0..1, g = how thin it is there
//   mouth: colour r = 0 gum, 1 tooth, 0.5 the black threads; g = how deep in; b = its own number
//   hair:  UV = where it grows (x, z); colour r = how far down it 0..1, g = its own number, b = its length / 4
const { V, tube, join, rnd } = require('./sculpt.js');
const { noise, paint } = require('./solid.js');
const TAU = Math.PI * 2, SIDES = 96, clamp = (x, a, b) => Math.min(Math.max(x, a), b);

// Its outline, from under the lip, over the rim, up to the crown: [how wide, how high].
const LINE = [[1.17, 0.30], [1.21, 0.13], [1.30, 0.01], [1.42, -0.03], [1.49, 0.02], [1.47, 0.10], [1.36, 0.28], [1.24, 0.55], [1.16, 0.95], [1.11, 1.40], [1.03, 1.85], [0.86, 2.25], [0.60, 2.54], [0.33, 2.67], [0.17, 2.72], [0.15, 2.80], [0.21, 2.89], [0.17, 2.98], [0.001, 3.02]];
const ROWS = 54;
const line = t => { const x = clamp(t, 0, 0.99999) * (LINE.length - 1), i = Math.floor(x), f = x - i, p = k => LINE[clamp(k, 0, LINE.length - 1)]; return [0, 1].map(c => { const a = p(i - 1)[c], b = p(i)[c], d = p(i + 1)[c], e = p(i + 2)[c]; return 0.5 * (2 * b + (d - a) * f + (2 * a - 5 * b + 4 * d - e) * f * f + (3 * b - a - 3 * d + e) * f * f * f); }); };
function on(a, t) {
	const [r0, y0] = line(t), low = clamp(1 - y0 / 1.2, 0, 1), c = Math.cos(a), s = Math.sin(a);
	const flutes = Math.cos(a * 12) * 0.022 * clamp(y0 / 0.5, 0, 1) * clamp((2.6 - y0) / 1.2, 0, 1);
	const sag = noise(c * 1.6 + 7, y0 * 1.1, s * 1.6 + 3) - 0.5;   // (blown by hand, it ran while it was hot)
	const r = r0 * (1 + flutes + sag * 0.11), drip = low * low * (noise(c * 4 + 20, 1, s * 4) - 0.5) * 0.16;
	return [c * r + 0.05 * Math.sin(y0 * 1.3), y0 - drip, s * r + 0.04 * Math.cos(y0 * 1.1)];
}
function sheet(keep = null, at = [0, 0, 0]) {   // (keep: only these squares, its middle at `at`: a shard)
	const m = { P: [], N: [], UV: [], C: [], idx: [] }, id = new Map();
	const vert = (i, j) => {
		const key = j * (SIDES + 1) + i;
		if (!id.has(key)) {
			const a = i / SIDES * TAU, t = j / ROWS, p = on(a, t), e = 0.004, u = V.sub(on(a + e, t), on(a - e, t)), v = V.sub(on(a, Math.min(t + e, 1)), on(a, Math.max(t - e, 0)));
			let n = V.norm(V.cross(v, u)); if (j === ROWS) n = [0, 1, 0];
			id.set(key, m.P.length);
			m.P.push(V.sub(p, at)); m.N.push(n); m.UV.push([a * 1.25, t * 5]); m.C.push([clamp(p[1] / 3, 0, 1), noise(p[0] * 2.1 + 5, p[1] * 1.7, p[2] * 2.1 + 9), 0, 1]);
		}
		return id.get(key);
	};
	for (let j = 0; j < ROWS; j++) for (let i = 0; i < SIDES; i++) if (!keep || keep(i, j)) { const a = vert(i, j), b = vert(i + 1, j), c = vert(i + 1, j + 1), d = vert(i, j + 1); m.idx.push(a, b, c, a, c, d); }
	return m;
}
// Where it breaks: long jagged pieces. Each a place round it and up it.
const SEEDS = [[0.3, 0.30], [1.5, 0.26], [2.6, 0.33], [3.8, 0.28], [5.0, 0.31], [0.9, 0.52], [2.1, 0.56], [3.3, 0.50], [4.5, 0.57], [5.7, 0.53], [1.2, 0.78], [3.6, 0.80]];
const which = (i, j) => { let best = 1e9, b = 0; const a = (i + 0.5) / SIDES * TAU, t = (j + 0.5) / ROWS; SEEDS.forEach((s, k) => { let d = Math.abs(a - s[0]); d = Math.min(d, TAU - d); const q = Math.hypot(d * 0.75, (t - s[1]) * 3.2) + (noise(i * 0.45, j * 0.45, 3) - 0.5) * 0.35; if (q < best) { best = q; b = k; } }); return b; };
const middles = SEEDS.map((_, k) => { let s = [0, 0, 0], n = 0; for (let j = 0; j < ROWS; j += 2) for (let i = 0; i < SIDES; i += 2) if (which(i, j) === k) { s = V.add(s, on((i + 0.5) / SIDES * TAU, (j + 0.5) / ROWS)); n++; } return V.mul(s, 1 / n).map(x => +x.toFixed(3)); });

// One tooth, hanging down from its gum: [how wide, how deep, how long, what kind].
const KINDS = { I: [0.205, 0.10, 0.31], J: [0.165, 0.095, 0.28], C: [0.175, 0.13, 0.36], P: [0.165, 0.17, 0.26], M: [0.225, 0.215, 0.24] };
function tooth(kind) {
	const [w, d, l] = KINDS[kind], m = { P: [], N: [], UV: [], C: [], idx: [] }, rings = 9, n = 14, size = t => {   // (neck, belly, edge)
		const belly = 0.74 + 0.30 * Math.sin(clamp(t * 1.25, 0, 1) * Math.PI * 0.62);
		if (kind === 'C') return [belly * (t > 0.55 ? 1 - Math.pow((t - 0.55) / 0.45, 1.4) * 0.80 : 1), belly * (t > 0.5 ? 1 - Math.pow((t - 0.5) / 0.5, 1.3) * 0.75 : 1)];
		if (kind === 'M' || kind === 'P') return [belly * (t > 0.85 ? 1 - (t - 0.85) * 1.6 : 1), belly * (t > 0.85 ? 1 - (t - 0.85) * 1.8 : 1)];
		return [belly * (t > 0.93 ? 0.95 : 1), belly * (1 - Math.pow(t, 1.6) * 0.72)];
	};
	const at = (i, j) => { const t = Math.min(j / (rings - 1), 1), [a, b] = size(t), q = i / n * TAU, c = Math.cos(q), s = Math.sin(q), pw = x => Math.sign(x) * Math.pow(Math.abs(x), 0.68); let y = -l * t; if ((kind === 'M' || kind === 'P') && t > 0.8) y += 0.018 * Math.cos(q * 4) * (t - 0.8) * 5; return [pw(c) * a * w / 2, y, pw(s) * b * d / 2 + t * t * 0.012]; };
	for (let j = 0; j < rings; j++) for (let i = 0; i <= n; i++) { const u = V.sub(at(i + 1, j), at(i - 1, j)), v = V.sub(at(i, Math.min(j + 1, rings - 1)), at(i, Math.max(j - 1, 0))); m.P.push(at(i, j)); m.N.push(V.norm(V.cross(u, V.mul(v, -1)))); m.UV.push([i / n * (w + d) * 2, j / (rings - 1) * l]); m.C.push([1, 1 - j / (rings - 1), 0, 1]); }
	for (let j = 0; j < rings - 1; j++) for (let i = 0; i < n; i++) { const a = j * (n + 1) + i, b = a + n + 1; m.idx.push(a, b, a + 1, a + 1, b, b + 1); }
	const c = m.P.length, e = (rings - 1) * (n + 1), dip = kind === 'M' ? 0.030 : kind === 'P' ? 0.016 : 0;
	m.P.push([0, -l + dip, 0.012]); m.N.push([0, -1, 0]); m.UV.push([0, l]); m.C.push([1, kind === 'M' || kind === 'P' ? 0.35 : 0, 0, 1]);
	for (let i = 0; i < n; i++) m.idx.push(c, e + i, e + i + 1);
	m.N = m.N.map((q, i) => { const p = m.P[i]; return i < e && q[0] * p[0] + q[2] * p[2] < 0 ? V.mul(q, -1) : q; });   // (outward, all of them)
	return m;
}
const ROW = 'JIIJCPPMMMPPCJIIJCPPMMPPCJIIJCPPMMMPPC';
function teeth() {   // (round the rim, crooked, two missing)
	const wide = [...ROW].map(k => KINDS[k][0] * 0.97), all = wide.reduce((a, b) => a + b), out = []; let run = 0;
	[...ROW].forEach((k, i) => {
		const a = (run + wide[i] / 2) / all * TAU; run += wide[i];
		if (i === 9 || i === 27) return;
		const size = TAU * 1.22 / all, num = rnd(), yaw = (rnd() - 0.5) * 0.30, tip = -0.20 + (rnd() - 0.5) * 0.16, roll = (rnd() - 0.5) * 0.14, cs = (p, q, x, y) => [x * Math.cos(p) - y * Math.sin(p), x * Math.sin(p) + y * Math.cos(p)];
		const turn = p => { let [x, y, z] = p;[x, y] = cs(roll, 0, x, y);[y, z] = cs(tip, 0, y, z);[x, z] = cs(yaw, 0, x, z); return [Math.cos(a) * z - Math.sin(a) * x, y, Math.sin(a) * z + Math.cos(a) * x]; };
		const t = tooth(k), r = 1.22 + (rnd() - 0.5) * 0.05, y = 0.0 + (rnd() - 0.5) * 0.05;
		t.P = t.P.map(p => V.add(turn(V.mul(p, size)), [Math.cos(a) * r, y, Math.sin(a) * r])); t.N = t.N.map(turn); t.idx = t.idx.map((_, i) => t.idx[i - i % 3 + [0, 2, 1][i % 3]]); t.C = t.C.map(c => [c[0], c[1], num, 1]);
		out.push([t, a]);
	});
	return out;
}
function gums(from = 0, to = 1) {
	const pts = [], rad = [], n = Math.round(150 * (to - from));
	for (let i = 0; i <= n; i++) { const a = (from + (to - from) * i / n) * TAU, b = noise(Math.cos(a) * 9 + 4, 2, Math.sin(a) * 9 + 4); pts.push([Math.cos(a) * 1.20, 0.035 + 0.02 * Math.cos(a * 38) + (b - 0.5) * 0.04, Math.sin(a) * 1.20]); rad.push(0.105 + 0.020 * Math.cos(a * 38) + (b - 0.5) * 0.05); }
	return paint(tube(pts, rad, 9, 1, { up: [0, 1, 0] }), (c, p) => [0, clamp((p[1] + 0.05) / 0.2, 0, 1), noise(p[0] * 6, 1, p[2] * 6), 1]);
}
function threads() {   // (black, from the crown down to where the note sits, then loose)
	const parts = [];
	for (let i = 0; i < 15; i++) {
		const a = i / 15 * TAU + rnd() * 0.5, q = rnd() * 6, pts = [], rad = [], end = i % 3 ? 1.0 + rnd() * 0.5 : 0.25 + rnd() * 0.4;
		for (let k = 0; k <= 14; k++) { const t = k / 14, y = 2.62 + (end - 2.62) * t, w = 0.06 + 0.40 * Math.sin(clamp((2.5 - y) / 1.9, 0, 1) * Math.PI) * (0.75 + 0.25 * Math.sin(q)); pts.push([Math.cos(a + t * 1.4) * w + Math.sin(t * 9 + q) * 0.035, y, Math.sin(a + t * 1.4) * w + Math.cos(t * 8 + q) * 0.035]); rad.push(0.030 * (1 - t * 0.72) * (1 + 0.35 * Math.sin(t * 22 + q))); }
		parts.push(paint(tube(pts, rad, 5, 1, { up: [1, 0, 0.2] }), (c, p) => [0.5, 0.5, q / 6, 1]));
	}
	return join(parts);
}
function hairs(n = 330) {
	const parts = [];
	for (let i = 0; i < n; i++) {
		const a = rnd() * TAU, r = 0.35 + 0.83 * Math.sqrt(rnd()), x = Math.cos(a) * r, z = Math.sin(a) * r, long = 1.1 + Math.pow(rnd(), 1.5) * 2.5, num = rnd(), lock = Math.floor(a * 5) + Math.floor(r * 4) * 31, lx = (noise(lock, 1, 2) - 0.5) * 0.5, lz = (noise(lock, 5, 2) - 0.5) * 0.5, pts = [], rad = [];
		for (let k = 0; k <= 8; k++) { const t = k / 8; pts.push([x + lx * t * t + Math.sin(t * 7 + num * 9) * 0.03 * t, 0.22 - long * t, z + lz * t * t + Math.cos(t * 6 + num * 7) * 0.03 * t]); rad.push(0.0115 * (1 - t * 0.8) + 0.0015); }
		const m = tube(pts, rad, 3, 1, { up: [1, 0, 0.1] });
		m.UV = m.UV.map(() => [x, z]); m.C = m.P.map(p => [clamp((0.22 - p[1]) / long, 0, 1), num, long / 4, 1]);
		parts.push(m);
	}
	return join(parts);
}
// The note it sings: a bright grain with rings of sound behind it, flying along -Z, about 1 m wide.
function note() {
	const ring = (r, z, w) => { const pts = [], rad = []; for (let i = 0; i <= 28; i++) { const a = i / 28 * TAU; pts.push([Math.cos(a) * r, Math.sin(a) * r, z + 0.03 * Math.sin(a * 4)]); rad.push(w); } return tube(pts, rad, 6, 1, { up: [0, 0, 1] }); };
	const grain = tube([-0.30, -0.22, -0.05, 0.16, 0.38].map(z => [0, 0, z]), [0.002, 0.15, 0.23, 0.14, 0.002], 12, 1, { up: [0, 1, 0] });
	return join([grain, ring(0.48, 0.05, 0.042), ring(0.36, 0.42, 0.030), ring(0.25, 0.72, 0.020)]);
}
exports.middles = middles;
exports.build = () => {
	const t = teeth(), out = { glass: sheet(), mouth: join([gums(), ...t.map(x => x[0])]), threads: threads(), hair: hairs(), note: note() };
	SEEDS.forEach((_, k) => { out['shard' + (k + 1)] = sheet((i, j) => which(i, j) === k, middles[k]); });
	for (let q = 0; q < 4; q++) out['jaw' + (q + 1)] = join([gums(q / 4 + 0.004, (q + 1) / 4 - 0.004), ...t.filter(x => Math.floor(x[1] / TAU * 4) === q).map(x => x[0])], [Math.cos((q + 0.5) / 4 * TAU) * 1.2, 0, Math.sin((q + 0.5) / 4 * TAU) * 1.2]);
	return out;
};
