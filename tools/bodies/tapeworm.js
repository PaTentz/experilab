// Tapeworm: a real one made huge. A round head with four empty suckers and a crown of hooks, then flat segments that get wider and longer to the back. Metres; its head
// looks along -Z, its body goes back along +Z, it stands on its edge: its width is up and down (Y), its thickness is X.
//   bash tools/comic/make.sh tapeworm
const { V, BONE, MEAT, muscle, ball, hole, tube, join, skin, tag, circle, scaled, clamp, mix } = require('../comic/kit.js');
const HIDE = 0, HOOK = 1, INSIDE = 2, RIM = 3;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
let seed = 11; const rnd = () => { seed = (seed * 48271) % 2147483647; return seed / 2147483647; };

// One segment, from its front joint (0) to `long`; its back edge reaches `lap` further, over the front of the next one. front, back: half as wide as it is there.
const KINDS = {
	neck:  { long: 0.28, lap: 0.06, front: 0.112, back: 0.150, thick: 0.092, ruffle: 0.0,   sides: 5, rows: 4 },
	young: { long: 0.36, lap: 0.08, front: 0.205, back: 0.290, thick: 0.090, ruffle: 0.012, sides: 6, rows: 5 },
	mid:   { long: 0.46, lap: 0.10, front: 0.375, back: 0.490, thick: 0.100, ruffle: 0.026, sides: 8, rows: 6 },
	ripe:  { long: 0.58, lap: 0.12, front: 0.520, back: 0.650, thick: 0.112, ruffle: 0.040, sides: 9, rows: 7 },
	old:   { long: 0.64, lap: 0.12, front: 0.520, back: 0.640, thick: 0.086, ruffle: 0.070, sides: 10, rows: 7, torn: 0.09, bites: [[0.46, 1, 0.24, 0.34], [0.80, -1, 0.17, 0.36]] },
	end:   { long: 0.80, lap: 0.16, front: 0.520, back: 0.500, thick: 0.060, ruffle: 0.090, sides: 12, rows: 9, torn: 0.42, bites: [[0.34, -1, 0.18, 0.24], [0.66, 1, 0.26, 0.34]] },
};
// (narrow where it comes out of the one before, full at its shoulders, rounded off again at its back corners)
function half_wide(k, t, side) {
	const full = smooth(-0.15, 0.72, t);
	let w = mix(k.front, k.back, full) - k.back * 0.10 * smooth(0.80, 1.0 + k.lap / k.long, t);
	for (const [at, on, deep, wide] of k.bites ?? []) if (on === side) { const d = (t - at) / (wide * 0.5); if (Math.abs(d) < 1) w -= deep * Math.pow(1 - d * d, 0.6) * k.back; }
	return w;
}
function segment(name) {
	const k = KINDS[name], P = [], C = [], N = [], UV = [], idx = [], n = k.sides, all = k.long + k.lap, U = [];
	for (let i = 0; i <= n; i++) U.push(-Math.cos(i / n * Math.PI));   // (closer together at its edges)
	const ring = 2 * n, jag = U.map((u, i) => (k.torn ?? 0) * ((i % 2 ? 0.25 : 0.95) * (0.55 + 0.6 * rnd())));
	const place = (row, i) => {
		const front = i <= n, u = front ? U[i] : U[ring - i], j = front ? i : ring - i, side = u < 0 ? -1 : 1, a = Math.abs(u);
		const t = row === 0 ? 0 : Math.pow(row / k.rows, 0.9);
		const end = all - 0.10 * k.back * Math.pow(a, 3) + 0.03 * k.back * Math.sin(u * 5 + 1) - jag[j];
		const z = mix(0.01, end, t), s = z / k.long, w = half_wide(k, s, side);
		const lip = smooth(0.66, 0.92, s) * (1 - smooth(0.985, 1.04, z / end)), body = Math.pow(Math.max(1 - Math.pow(a, 2.2), 0), 0.55);
		let h = k.thick * (0.16 + 0.70 * body * (0.72 + 0.28 * Math.sin(Math.PI * clamp(s, 0, 1))) + 0.30 * lip * (1 - a * 0.5)) * (row === 0 ? 0.55 : 1);
		h *= mix(1, 0.40, smooth(0.92, 1.0, z / end));
		const bend = k.ruffle * Math.pow(a, 3) * Math.sin(2 * Math.PI * s + (side > 0 ? 0.6 : 2.6)) + (k.torn ? 0.05 * Math.sin(5 * s + u * 3) * smooth(0.6, 1, s) : 0);
		return { p: [bend + (front ? 1 : -1) * h, u * w, z], s, a, z };
	};
	for (let r = 0; r <= k.rows; r++) for (let i = 0; i < ring; i++) {
		const q = place(r, i); P.push(q.p);
		const under = 1 - smooth(k.lap * 0.72, k.lap * 1.12 + 0.02, q.z);   // (in the shadow of the one before)
		C.push([0, 1 - 0.92 * under, 0, HIDE / 10]); UV.push([0, 0]);
	}
	for (let r = 0; r < k.rows; r++) for (let i = 0; i < ring; i++) { const a = r * ring + i, b = r * ring + (i + 1) % ring, c = a + ring, d = b + ring; idx.push(a, c, b, b, c, d); }
	const cap = (r, flip) => { for (let i = 0; i < n; i++) { const a = r * ring + i, b = a + 1, c = r * ring + (ring - i) % ring, d = r * ring + (ring - i - 1) % ring; for (const f of [[a, b, d], [a, d, c]]) if (new Set(f).size === 3) idx.push(...(flip ? f : [f[0], f[2], f[1]])); } };
	cap(0, true); cap(k.rows, false);
	for (let i = 0; i < P.length; i++) N.push([0, 0, 0]);
	for (let t = 0; t < idx.length; t += 3) { const [a, b, c] = [idx[t], idx[t + 1], idx[t + 2]], f = V.cross(V.sub(P[c], P[a]), V.sub(P[b], P[a])); for (const x of [a, b, c]) N[x] = V.add(N[x], f); }
	return { P, N: N.map(V.norm), C, UV, idx };
}

// Where it was cut: a torn edge of what's inside it, one wide (scaled to the segment it's on), sticking out of the end by up to 0.3.
function stump() {
	const m = [];
	for (let i = 0; i < 11; i++) {
		const y = -0.46 + i * 0.092, l = (i % 2 ? 0.10 : 0.24) * (0.7 + 0.6 * rnd()), x = (rnd() - 0.5) * 0.03;
		m.push(tag(tube([[x, y, -0.10], [x, y, 0.0], [x + (rnd() - 0.5) * 0.10, y + (rnd() - 0.5) * 0.05, l * 0.6], [x + (rnd() - 0.5) * 0.2, y + (rnd() - 0.5) * 0.08, l]], [0.052, 0.058, 0.036, 0.003], 6, MEAT, { flat: 0.6, up: [1, 0, 0], ao: 0.75 }), i % 3 === 1 ? HIDE : INSIDE));
	}
	return join(m);
}

// Its head, from the joint of its neck forward. Four suckers like empty eyes; in front the ring its hooks sit on, round a dark throat.
const ROUND = [[1, 1], [1, -1], [-1, -1], [-1, 1]].map(q => V.norm([q[0], q[1], 0]));
function head() {
	const s = [
		muscle([0, 0, 0.06], null, [0, 0, -0.20], 0.115, 0.155, 0.22, MEAT, { k: 0.08, tendon: 0 }),
		muscle([0, 0, -0.24], null, [0, 0, -0.40], 0.262, 0.285, 0.235, MEAT, { k: 0.07, tendon: 0 }),
		muscle([0, 0, -0.46], null, [0, 0, -0.60], 0.20, 0.185, 0.165, MEAT, { k: 0.05, tendon: 0 }),
		hole([0, 0, -0.52], [0, 0, -0.80], 0.075, 0.135, 0.02),
	];
	const out = [];
	for (const d of ROUND) {
		const n = V.norm(V.add(d, [0, 0, -0.42])), c = V.add([0, 0, -0.30], V.mul(d, 0.225)), top = V.add(c, V.mul(n, 0.085)), side = V.norm(V.cross(n, [0, 0, 1])), up = V.cross(side, n);
		s.push(ball(V.add(c, V.mul(n, -0.03)), 0.150, MEAT, { k: 0.05 }), hole(V.add(c, V.mul(n, -0.035)), V.add(c, V.mul(n, 0.22)), 0.086, 0.115, 0.016));
		out.push(circle(V.add(top, V.mul(n, 0.006)), 0.122, 0.030, RIM, side, up, 18));
	}
	for (let i = 0; i < 16; i++) { const a = i / 16 * Math.PI * 2, d = [Math.cos(a), Math.sin(a), 0]; s.push(muscle(V.add([0, 0, -0.50], V.mul(d, 0.185)), null, V.add([0, 0, -0.63], V.mul(d, 0.160)), 0.018, 0.030, 0.022, MEAT, { k: 0.018, tendon: 0 })); }   // (a knuckle under every hook)
	return scaled(join([skin(s, 0.034, { id: HIDE }), ...out]), 1.18);
}
// One hook, from where it hinges: out along -Z, its point bent toward -Y (the middle of the ring).
function hook() {
	const at = [[0, -0.015, 0.05], [0, 0.0, 0], [0, 0.045, -0.10], [0, 0.055, -0.20], [0, 0.015, -0.30], [0, -0.075, -0.375], [0, -0.165, -0.405]];
	const m = tag(tube(at, [0.030, 0.046, 0.044, 0.038, 0.030, 0.018, 0.0015], 8, BONE, { flat: 0.72, up: [1, 0, 0], ao: 1 }), HOOK);
	return join([m, tag(tube([[0, -0.01, -0.03], [0, -0.055, -0.055], [0, -0.085, -0.10]], [0.034, 0.026, 0.004], 6, BONE, { ao: 1 }), HOOK)]);   // (its guard, like a thorn under it)
}

exports.build = () => ({ head: head(), hook: hook(), stump: stump(), ...Object.fromEntries(Object.keys(KINDS).map(k => [k, segment(k)])) });

// What shines dark through its skin: a stem down its middle with branches to both sides, and the stain round it. And how light its skin is: its edges and its back lip
// catch the light, its front lies in the shade of the one before.
const BIG = 0.5;
function drawn(name, n, wide, o = {}) {
	return (q, S, { V, rnd, mix, step, noise }) => {
		const k = KINDS[name], stain = new Float32Array(q.w * q.h).fill(-1);
		const on = (x, y, z) => { const f = q.feel(q.fold, [x * k.thick * 0.7 * BIG, y * BIG, z * BIG], [x, 0, 0]); return f && [V.add(f.p, V.mul(f.n, 0.0004)), f.n]; };
		const line = (pts, w, to) => { const l = pts.filter(Boolean); if (l.length > 1) q.stroke(l.map(p => p[0]), w.slice(0, l.length), l.map(p => p[1]), to ? { to } : {}); };
		for (const x of n > 0 ? [1, -1] : []) {
			const z0 = k.long * 0.34, z1 = k.long * (o.to ?? 0.98), stem = [], sw = [], off = x * 0.07 * k.back;
			for (let i = 0; i <= 14; i++) { const t = i / 14; stem.push(on(x, off + 0.05 * k.back * Math.sin(t * 6 + x * 2), mix(z0, z1, t))); sw.push(wide * (0.34 + 1.15 * Math.pow(Math.sin(Math.PI * (0.10 + t * 0.8)), 0.7)) * (0.8 + rnd() * 0.4)); }
			line(stem, sw); line(stem, sw.map(w => w * 2.4 + 0.010), stain);
			for (let i = 0; i < n; i++) for (const side of [1, -1]) {   // (first one side, then the other, all leaning back, their ends curling)
				const t = (i + (side * x > 0 ? 0.12 : 0.62) + rnd() * 0.26) / n, z = mix(z0, z1, t), reach = k.back * (o.reach ?? 0.66) * (0.55 + 0.45 * rnd()), lean = (0.10 + 0.26 * rnd()) * k.long, curl = (rnd() - 0.35) * 0.30 * k.long, turn = rnd() * 6;
				const go = u => [off + side * reach * (u - 0.10 * Math.sin(u * 7 + turn) * u), z + lean * u - curl * u * u * u + 0.030 * Math.sin(u * 9 + turn) * u];
				const pts = [], w = [];
				for (let j = 0; j <= 12; j++) { const u = j / 12, [y, zz] = go(u); pts.push(on(x, y, zz)); w.push(wide * (0.95 * Math.pow(1 - u, 1.6) + 0.34 * (1 - u * 0.75)) * (0.75 + 0.5 * rnd())); }
				line(pts, w); line(pts, w.map(v => v * 1.6 + 0.014), stain);
				for (const f of [0.36, 0.62]) { const [y, zz] = go(f), up = (i + (f > 0.5 ? 1 : 0) + (side > 0 ? 1 : 0)) % 2 ? -1 : 1, l = (0.09 + 0.10 * rnd()) * k.long; const twig = [0, 0.35, 0.7, 1].map(u => on(x, y + side * reach * 0.34 * u, zz + up * l * u * (1.4 - 0.4 * u))); line(twig, [0.42, 0.34, 0.20, 0.03].map(v => v * wide)); line(twig, [0.42, 0.34, 0.20, 0.03].map(v => v * wide + 0.008), stain); }
			}
		}
		for (let i = 0; i < stain.length; i++) {
			if (q.own[i] < 0) continue;
			const y = q.X[i * 3 + 1] / BIG, z = q.X[i * 3 + 2] / BIG, a = Math.abs(y) / half_wide(k, z / k.long, y < 0 ? -1 : 1), rough = (noise(y * 9, z * 26, 3.1) - 0.5);
			q.paint[i] += 0.30 * step(0.72, 0.84, a + rough * 0.12) + 0.22 * step(0.72, 0.84, z / k.long + rough * 0.16) - 0.62 * (1 - step(k.lap * 1.5, k.lap * 1.75, z + rough * 0.14 - a * 0.03)) - 0.55 * step(-0.004, 0.002, stain[i] + rough * 0.012);
		}
	};
}
const lit = { light: 0.0, nicks: 2, apart: 0.012, long: 0.040, ridge: 0.5, axis: 2, blotch: 0.10 };
exports.comic = {
	big: BIG, texel: 0.0026,
	ink: { shut: 0.95, black: 0.50, nicks: 5, folds: 1.5, forms: 1.2, under: 0.0, mats: { [HOOK]: { shut: 0.3, light: 0.0, folds: 1.0 }, [INSIDE]: { shut: 0.6 }, [RIM]: { light: 0.16, folds: 0.6, forms: 0.4 } } },
	pieces: {
		head: { apart: 0.009, long: 0.026, nicks: 8 }, hook: { nicks: 0 }, stump: { nicks: 0 },
		neck: { ...lit, hand: drawn('neck', 0, 0) }, young: { ...lit, hand: drawn('young', 1, 0.007, { reach: 0.4 }) }, mid: { ...lit, hand: drawn('mid', 3, 0.0095, { reach: 0.58 }) },
		ripe: { ...lit, hand: drawn('ripe', 4, 0.0125) }, old: { ...lit, hand: drawn('old', 3, 0.0115, { reach: 0.6 }) }, end: { ...lit, hand: drawn('end', 2, 0.010, { to: 0.6, reach: 0.5 }) },
	},
	//        its dark places, its own colour, where it catches light: wet white with a mint shade; horn; what's inside it; the lips of its suckers
	paints: [['79c9a2', 'e4f1e2', 'ffffff'], ['14181a', '333b3a', '7d8f86'], ['1a2a24', '3b5a4c', '6f9a82'], ['8fd4b2', 'f2faf0', 'ffffff']],
};
