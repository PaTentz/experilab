// Deepmouth: a well that walks. `well` is its ring of wet stones with what grows on it (its origin: the middle of
// its foot), `chunk_1`..`chunk_5` the same stones in the pieces it falls into (each round its own middle), `eels` the
// skirt it walks on (origin on the floor under it), `water` the round of black water in it, `sack` the egg sack it
// throws and `hatchling` what comes out (hatchling.js has nothing of its own: it's all here).
// Colours. Stones: red = worn, green = light that reaches it, blue = what it is (0 stone, 0.5 weed, 1 barnacle).
// Eels and legs: red = which one ((number + 0.5) / 32; 0 = the body), green = light, blue = how far along it, alpha = mouth and eyes.
const { V, MEAT, muscle, ball, hole, skin, tube, spike, join, rnd } = require('./sculpt.js');
const { noise, solid, paint, clamp } = require('./solid.js');
const TAU = Math.PI * 2, R0 = 0.71, R1 = 1.0, H = [0, 0.37, 0.72, 1.08, 1.36];
const h3 = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7 + 17.3) * 43758.5453; return s - Math.floor(s); };

// ---------------------------------------------------------------- stones
function stones(p) {
	const r = Math.hypot(p[0], p[2]), a = Math.atan2(p[2], p[0]) / TAU + 1;
	let d = Math.max(Math.abs(r - 0.845) - 0.085, Math.abs(p[1] - 0.6) - 0.6);   // (the mortar behind them)
	for (let c = 0; c < 4; c++) {
		if (p[1] < H[c] - 0.25 || p[1] > H[c + 1] + 0.25) continue;
		const n = c === 3 ? 8 : 10, u = a * n + c * 0.5 + 0.13 * c, mid = (H[c] + H[c + 1]) / 2, hh = (H[c + 1] - H[c]) / 2 - 0.008;
		for (let k = -1; k <= 1; k++) {
			const i = Math.floor(u) + k, id = ((i % n) + n) % n, q = h3(id, c), w = h3(id + 31, c);
			if (c === 3 && (id === 2 || id === 3)) continue;   // (two of its top stones are gone)
			const out = (c === 3 ? 0.07 : 0) + (q - 0.4) * 0.09, half = Math.PI * r / n - 0.011;
			const b = [Math.abs((u - i - 0.5) / n * TAU * r) - half, Math.abs(p[1] - mid - (w - 0.5) * 0.03) - hh, Math.abs(r - (R0 + R1) / 2 - out * 0.5) - (R1 - R0) / 2 - out * 0.5];
			const e = 0.045, x = b.map(z => z + e);
			d = Math.min(d, Math.hypot(...x.map(z => Math.max(z, 0))) + Math.min(Math.max(...x), 0) - e);
		}
	}
	return d + (noise(p[0] * 6, p[1] * 6, p[2] * 6) - 0.5) * 0.045 + (noise(p[0] * 17, p[1] * 17, p[2] * 17) - 0.5) * 0.016;
}
// where the outside of the stones is, at this angle and height
const face = (a, y) => { for (let r = 1.3; r > 0.6; r -= 0.012) { const p = [Math.cos(a) * r, y, Math.sin(a) * r]; if (stones(p) < 0.004) return p; } return null; };
const slope = p => V.norm([0, 1, 2].map(k => { const x = p.slice(), y = p.slice(); x[k] += 0.03; y[k] -= 0.03; return stones(x) - stones(y); }));
function barnacle(p, n, r) {
	const h = r * (0.75 + rnd() * 0.7), lean = V.norm(V.add(n, [(rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.5])), at = t => V.add(p, V.mul(lean, h * t));
	const m = tube([V.sub(p, V.mul(n, 0.02)), at(0.45), at(1), at(0.95), at(0.4)], [r * 1.05, r * 0.82, r * 0.5, r * 0.36, r * 0.2], 7, 1), ring = 8;
	return paint(m, (() => { let i = 0; return () => { const k = Math.floor(i++ / ring); return [k === 2 ? 1 : 0.4, [0.55, 0.85, 1, 0.35, 0.02][k], 1, 0]; }; })());
}
function growth() {   // [angle, mesh] of everything that grows on it
	const out = [], put = [];
	for (let g = 0; g < 17; g++) {
		const a = rnd() * TAU, y = 0.1 + Math.pow(rnd(), 1.4) * 1.15, many = 5 + Math.floor(rnd() * 10);
		for (let i = 0; i < many; i++) {
			const aa = a + (rnd() - 0.5) * 0.55, yy = y + (rnd() - 0.5) * 0.42, r = 0.028 + Math.pow(rnd(), 2) * 0.062;
			if (yy < 0.04 || yy > 1.34) continue;
			const p = face(aa, yy); if (p === null || put.some(q => V.len(V.sub(q[0], p)) < (q[1] + r) * 0.85)) continue;
			put.push([p, r]); out.push([aa, barnacle(p, slope(p), r)]);
		}
	}
	for (let i = 0; i < 15; i++) {   // weed, hanging over its rim and out from between the stones
		const a = i / 15 * TAU + rnd() * 0.3, y = i % 3 ? 1.3 : 0.72, p = face(a, y); if (p === null) continue;
		const l = 0.3 + rnd() * 0.6, pts = [], rad = [], o = [Math.cos(a), 0, Math.sin(a)], s = (rnd() - 0.5) * 0.3;
		for (let k = 0; k <= 7; k++) { const t = k / 7, q = face(a + s * t * t, Math.max(y - l * t, 0.02)) || p; pts.push(V.add([q[0], y - l * t, q[2]], V.mul(o, 0.015 + 0.02 * Math.sin(t * 9 + i)))); rad.push(0.042 * (1 - t * 0.8) * (0.7 + rnd() * 0.5)); }
		out.push([a, paint(tube(pts, rad, 5, MEAT, { flat: 0.2, up: V.cross(o, [0, 1, 0]) }), c => [0.1, 0.65, 0.5, 0])]);
	}
	return out;
}
const N_CHUNKS = 5, mid = i => { const a = (i + 0.5) / N_CHUNKS * TAU; return [Math.cos(a) * 0.78, 0.66, Math.sin(a) * 0.78]; };
const share = a => { let t = a / TAU; t -= Math.floor(t); return Math.min(Math.floor(t * N_CHUNKS), N_CHUNKS - 1); };
function chunk(i, grown) {
	const a0 = i / N_CHUNKS * TAU, a1 = (i + 1) / N_CHUNKS * TAU, n0 = [Math.sin(a0), -Math.cos(a0)], n1 = [-Math.sin(a1), Math.cos(a1)];
	const rough = p => (noise(p[0] * 4 + 9, p[1] * 4, p[2] * 4) - 0.5) * 0.22;
	const f = p => Math.max(stones(p), p[0] * n0[0] + p[2] * n0[1] + rough(p), p[0] * n1[0] + p[2] * n1[1] - rough(p));
	const c = mid(i), m = solid(f, [c[0] - 0.85, -0.06, c[2] - 0.85], [c[0] + 0.85, 1.45, c[2] + 0.85], 0.05);
	return join([m, ...grown.filter(g => share(g[0]) === i).map(g => g[1])], c);
}
function water() {   // a flat round, its middle can swell
	const m = { P: [[0, 0, 0]], N: [[0, 1, 0]], UV: [[0, 0]], C: [[0, 1, 0, 0]], idx: [], plain: true }, sides = 28, rings = 7;
	for (let k = 1; k <= rings; k++) for (let s = 0; s < sides; s++) { const a = s / sides * TAU, r = k / rings * 0.775; m.P.push([Math.cos(a) * r, 0, Math.sin(a) * r]); m.N.push([0, 1, 0]); m.UV.push([k / rings, s / sides]); m.C.push([k / rings, 1, 0, 0]); }
	const at = (k, s) => k === 0 ? 0 : 1 + (k - 1) * sides + s % sides;
	for (let s = 0; s < sides; s++) { m.idx.push(0, at(1, s), at(1, s + 1)); for (let k = 1; k < rings; k++) m.idx.push(at(k, s), at(k + 1, s), at(k + 1, s + 1), at(k, s), at(k + 1, s + 1), at(k, s + 1)); }
	return m;
}

// ---------------------------------------------------------------- the eels it walks on
const EELS = 23;
function eel(i) {
	const a = i / EELS * TAU + (rnd() - 0.5) * 0.25, big = 0.55 + rnd() * 0.42, o = [Math.cos(a), 0, Math.sin(a)], s = [-Math.sin(a), 0, Math.cos(a)], bow = (rnd() - 0.5) * 1.5, id = (i + 0.5) / 32;
	const at = (r, y, side = 0) => V.add(V.add(V.mul(o, r), V.mul(s, side)), [0, y, 0]);
	const reach = 1.75 + rnd() * 0.85, hi = rnd() * 0.12, wide = (rnd() - 0.35) * 0.28, key = [[0.55, 1.22, 0], [0.80, 1.06 + hi, 0], [1.06 + wide, 0.86 + hi, bow * 0.12], [1.22 + wide, 0.56, bow * 0.38], [1.20 + wide * 0.6, 0.26, bow * 0.72], [1.42, 0.10, bow], [reach - 0.14, 0.10, bow * 0.85], [reach, 0.17 + rnd() * 0.1, bow * 0.6]];
	const cr = (k, t) => { const g = j => key[clamp(j, 0, key.length - 1)]; return [0, 1, 2].map(q => { const [p0, p1, p2, p3] = [g(k - 1)[q], g(k)[q], g(k + 1)[q], g(k + 2)[q]]; return 0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t); }); };
	const pts = [], rad = [], n = 18;
	for (let k = 0; k <= n; k++) { const t = k / n, u = t * (key.length - 1), j = Math.min(Math.floor(u), key.length - 2), q = cr(j, u - j); pts.push(at(q[0], q[1], q[2])); rad.push(big * (0.085 + 0.085 * Math.sin(Math.PI * Math.min(t * 1.15, 1)) + 0.03 * Math.max(0, t - 0.8) * 5) * (k === 0 ? 0.03 : k === 1 ? 0.6 : 1)); }   // (closed where it lets go of the well)
	const m = [], along = (c, dark = 0) => [id, c[1], 1, dark];
	let seen = 0; const body = tube(pts, rad, 8, MEAT, { ao: 1 });
	const fin = tube(pts.map((p, k) => V.add(p, V.mul(V.norm(V.add(V.mul(o, 0.8), [0, 0.7, 0])), rad[k] * 1.12))), rad.map((r, k) => r * 0.42 * Math.sin(Math.PI * Math.min(k / n * 1.1, 1)) + 0.002), 4, MEAT, { flat: 0.35, up: s }); let fk = 0;
	m.push(paint(fin, c => { const t = Math.floor(fk++ / 5) / n; return [id, clamp(0.2 + t * 2, 0, 0.75), t, 0]; }));   // (the fin down its back)
	m.push(paint(body, (c, p) => { const t = Math.floor(seen++ / 9) / n; return [id, clamp(0.25 + t * 2.2, 0, 1) * (p[1] < 0.06 ? 0.5 : 1), t, 0]; }));
	// its head: two long jaws, open, needles in them, small dead eyes
	const tip = pts[n], way = V.norm(V.sub(pts[n], pts[n - 2])), side = V.norm(V.cross(way, [0, 1, 0])), up = V.cross(side, way), g = (f, u, w = 0) => V.add(tip, V.add(V.mul(way, f * big), V.add(V.mul(up, u * big), V.mul(side, w * big))));
	const r = 0.14 * big;
	m.push(paint(tube([g(-0.06, 0.0), g(0.05, 0.055), g(0.17, 0.095), g(0.28, 0.115), g(0.33, 0.115)], [r, r * 0.95, r * 0.66, r * 0.4, r * 0.1], 8, MEAT, { flat: 0.6 }), c => along(c)));
	m.push(paint(tube([g(-0.06, -0.02), g(0.04, -0.05), g(0.14, -0.085), g(0.23, -0.1), g(0.27, -0.095)], [r * 0.9, r * 0.8, r * 0.55, r * 0.34, r * 0.1], 8, MEAT, { flat: 0.5 }), c => along(c)));
	m.push(paint(tube([g(-0.03, 0), g(0.06, 0.0), g(0.13, 0.01)], [r * 0.85, r * 0.7, 0.002], 6, MEAT, { flat: 0.8 }), c => [id, 0.25, 1, 1]));   // (its throat)
	for (let k = 0; k < 10; k++) { const f = 0.12 + (k >> 1) * 0.035, w = (k % 2 ? 1 : -1) * (0.052 - (k >> 1) * 0.007); m.push(paint(spike(g(f, 0.075 + (k >> 1) * 0.007, w), V.mul(up, -1), 0.05 * big, 0.009, V.mul(way, -0.015), 4, { n: 2 }), c => [id, 1, 1, 0.5])); m.push(paint(spike(g(f - 0.02, -0.06 - (k >> 1) * 0.006, w * 0.9), up, 0.042 * big, 0.008, V.mul(way, -0.012), 4, { n: 2 }), c => [id, 1, 1, 0.5])); }
	for (const w of [-1, 1]) m.push(paint(tube([g(0.1, 0.1, w * 0.055), g(0.1, 0.112, w * 0.075), g(0.1, 0.118, w * 0.085)], [0.026, 0.022, 0.002], 6, MEAT), c => [id, 1, 1, 0.75]));
	return join(m);
}

// ---------------------------------------------------------------- what it throws
function sack() {   // eggs, stuck together, in what's left of a skin
	const s = [ball([0, 0, 0], 0.26, MEAT, { k: 0.06 })], n = 26;
	for (let i = 0; i < n; i++) { const y = 1 - (i + 0.5) / n * 2, r = Math.sqrt(1 - y * y), a = i * 2.39996, d = 0.27 + rnd() * 0.06; s.push(ball([Math.cos(a) * r * d, y * d * 1.12, Math.sin(a) * r * d], 0.115 + rnd() * 0.045, MEAT, { k: 0.035 })); }
	const m = [paint(skin(s, 0.034), c => [0, c[1], 0, 0])];
	for (let i = 0; i < 7; i++) {   // the cord it hung from, and strings of slime
		const a = i * 2.4, l = i === 0 ? 0.55 : 0.2 + rnd() * 0.3, d = V.norm([Math.cos(a) * 0.7, i === 0 ? 2 : 0.8 - rnd() * 1.2, Math.sin(a) * 0.7]), b = [rnd() - 0.5, rnd() - 0.5, rnd() - 0.5], pts = [], rad = [];
		for (let k = 0; k <= 6; k++) { const t = k / 6; pts.push(V.add(V.mul(d, 0.36 + l * t), V.mul(b, 0.5 * l * t * t))); rad.push((i === 0 ? 0.045 : 0.02) * (1 - t * 0.85)); }
		m.push(paint(tube(pts, rad, 5, MEAT), (c, p) => [1, 0.8, clamp((V.len(p) - 0.36) / 0.5, 0, 1), 0]));
	}
	return join(m);
}

// ---------------------------------------------------------------- what comes out of it
function hatchling() {   // its front is -Z; blind: skin has grown over where its eyes were
	const s = [], m = [], Y = 0.34;
	for (let i = 0; i < 7; i++) { const t = i / 6, r = 0.125 + 0.075 * Math.sin(Math.PI * Math.min(0.15 + t * 0.75, 1)) + (i === 6 ? -0.02 : 0); s.push(ball([0, Y + 0.05 * Math.sin(t * 3) + (i === 0 ? 0.02 : 0), -0.3 + t * 0.62], r, MEAT, { k: 0.045 })); }
	for (let i = 0; i < 5; i++) s.push(muscle([0, Y + 0.17, -0.2 + i * 0.1], null, [0, Y + 0.205, -0.17 + i * 0.1], 0.03, 0.028, 0.012, MEAT, { k: 0.03 }));   // (its spine shows)
	s.push(muscle([-0.05, Y + 0.09, -0.34], null, [0.05, Y + 0.09, -0.34], 0.05, 0.06, 0.05, MEAT, { k: 0.05 }));   // (a brow with nothing under it)
	for (const x of [-1, 1]) s.push(hole([x * 0.062, Y + 0.05, -0.43], [x * 0.052, Y + 0.05, -0.385], 0.028, 0.02, 0.03));
	s.push(hole([0, Y - 0.03, -0.5], [0, Y - 0.02, -0.2], 0.108, 0.07, 0.015));
	m.push(paint(skin(s, 0.021, true), (c, p) => [0, c[1], 0, c[3] > 0.5 && p[1] < Y + 0.03 ? 1 : 0]));
	for (let i = 0; i < 15; i++) { const a = i / 15 * TAU, d = [Math.cos(a), Math.sin(a), 0], at = V.add([0, Y - 0.04, -0.395 + 0.015 * Math.sin(i * 5)], V.mul(d, 0.103)); m.push(paint(spike(at, V.norm([-d[0] * 0.55, -d[1] * 0.55, -0.8]), 0.075 + rnd() * 0.03, 0.011, [0, 0, 0], 4, { n: 2 }), () => [0, 1, 0, 0.5])); }
	const leg = (id, from, out, l, lift, foot) => {   // two long bones and a hooked foot
		const knee = V.add(from, V.mul(V.norm([out[0], lift, out[2]]), l)), end = foot ?? V.add(knee, V.mul(V.norm([out[0] * 0.55, -1.6, out[2] * 0.55]), l * 1.2));
		if (foot === undefined) end[1] = 0.0;
		const pts = [from, V.lerp(from, knee, 0.5), knee, V.lerp(knee, end, 0.45), V.lerp(knee, end, 0.9), end], rad = [0.026, 0.013, 0.019, 0.011, 0.008, 0.002]; let k = 0;
		m.push(paint(tube(pts, rad, 5, MEAT), () => { const t = Math.floor(k++ / 6) / 5; return [(id + 0.5) / 32, 0.5 + 0.5 * t, t, 0]; }));
	};
	let id = 1;
	for (const x of [-1, 1]) for (let i = 0; i < 8; i++) { const t = i / 7, z = -0.24 + t * 0.5, w = (t - 0.45) * 1.5 + (rnd() - 0.5) * 0.3; leg(id++, [x * 0.12, Y - 0.02, z], [x, 0, w], 0.30 + rnd() * 0.13, 0.75 + rnd() * 0.6); }
	for (let i = 0; i < 5; i++) { const x = (rnd() - 0.5) * 0.14, z = -0.12 + i * 0.09, o = [Math.sin(i * 2.4) * 0.8, 0, Math.cos(i * 2.4) * 0.5]; leg(id++, [x, Y + 0.16, z], o, 0.17 + rnd() * 0.06, 2.2, [x + o[0] * 0.3, Y + 0.44 + rnd() * 0.14, z + o[2] * 0.3]); }   // (and some where there's nothing to stand on)
	return join(m);
}
exports.build = () => {
	const grown = growth(), out = {};
	out.well = join([solid(stones, [-1.16, -0.06, -1.16], [1.16, 1.46, 1.16], 0.042), ...grown.map(g => g[1])]);
	for (let i = 0; i < N_CHUNKS; i++) out['chunk_' + (i + 1)] = chunk(i, grown);
	out.eels = join(Array.from({ length: EELS }, (_, i) => eel(i)));
	out.water = water(); out.sack = sack(); out.hatchling = hatchling();
	return out;
};
