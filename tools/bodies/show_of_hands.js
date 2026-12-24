// SHOW OF HANDS: the cut-off hands it is made of (a flock of them makes one giant hand), and where on the giant hand each of them holds on.
//   bash tools/comic/make.sh show_of_hands            the hands, their drawing, their colours
//   node tools/bodies/show_of_hands.js places         resources/enemies/show_of_hands/places.tres
// A small hand: fingers along -Z, its back up, its palm down, about 0.7 m from the cut to the tips. A point's `swell` says how far along a finger it is
// (assets/shaders/comic/drawn_hands.gdshader bends them by it).
const { V, tag, join, mirrored, tube, clamp, mix, BONE } = require('../comic/kit.js');
const SKIN = 0, CUT = 1, BONES = 2, NAIL = 3, PAINT = 4, GOLD = 5, GLOVE = 6, CUFF = 7;
const DEG = Math.PI / 180, way = (yaw, down) => [Math.sin(yaw) * Math.cos(down), -Math.sin(down), -Math.cos(yaw) * Math.cos(down)];
const empty = () => ({ P: [], N: [], UV: [], C: [], idx: [] });

// A skin round rings: each {c: its middle, x, y: its two half widths (vectors), light, along}. shut: its first and last ring closed.
function loft(rings, sides, id, o = {}) {
	const m = empty(), n = rings.length;
	rings.forEach((r, i) => {
		const t = V.norm(V.sub(rings[Math.min(i + 1, n - 1)].c, rings[Math.max(i - 1, 0)].c)), W = V.len(r.x), H = V.len(r.y), X = V.mul(r.x, 1 / W), Y = V.mul(r.y, 1 / H);
		for (let s = 0; s <= sides; s++) {
			const a = (s % sides + (o.turn ?? 0)) / sides * Math.PI * 2, c = Math.cos(a), d = Math.sin(a);
			m.P.push(V.add(r.c, V.add(V.mul(r.x, c), V.add(V.mul(r.y, d), V.mul(t, r.torn ? r.torn[s % sides] : 0)))));
			const lean = i === n - 1 && o.tip ? 0.8 : 0, q = V.norm(V.add(V.mul(X, c / W), V.mul(Y, d / H))); m.N.push(V.norm(V.add(q, V.mul(t, lean))));
			m.UV.push([0, 0]); m.C.push([r.along ?? 0, clamp((r.light ?? 1) * (d < -0.3 ? o.under ?? 1 : 1), 0.05, 1), 0, id / 10]);
		}
	});
	for (let i = 0; i < n - 1; i++) for (let s = 0; s < sides; s++) { const a = i * (sides + 1) + s, b = a + sides + 1; m.idx.push(a, a + 1, b, a + 1, b + 1, b); }
	return m;
}
// A finger from `at`, turned `yaw` (degrees, + = away from the thumb), each of its three joints bent down by so much (degrees).
function finger(at, yaw, bends, longs, r, o = {}) {
	const pts = [at], ways = []; let down = 0;
	longs.forEach((l, i) => { down += bends[i] * DEG; const w = way(yaw * DEG, down); ways.push(w); pts.push(V.add(pts[i], V.mul(w, l))); });
	const side = V.norm(V.cross(ways[0], [0, 1, 0])), rings = [], all = longs.reduce((a, b) => a + b, 0); let run = 0;
	const ring = (c, w, k, light, along) => { const up = V.norm(V.cross(side, w)); rings.push({ c, x: V.mul(side, k), y: V.mul(up, k * 0.94), light, along }); };
	ring(at, ways[0], r[0], 0.45, 0);
	for (let i = 0; i < 3; i++) { run += longs[i]; if (i < 2) ring(pts[i + 1], V.norm(V.add(ways[i], ways[i + 1])), r[i + 1], 0.95, run / all); }
	ring(V.sub(pts[3], V.mul(ways[2], r[3] * 0.9)), ways[2], r[3], 1, 0.94); ring(V.add(pts[3], V.mul(ways[2], r[3] * 0.15)), ways[2], r[3] * 0.32, 0.9, 1);
	const out = [loft(rings, 5, o.id ?? SKIN, { under: 0.62, tip: true, turn: 0.25 })];
	if (o.nail !== undefined) {   // (a plate on its last bit)
		const w = ways[2], up = V.norm(V.cross(side, w)), c = V.add(V.sub(pts[3], V.mul(w, r[3] * 0.75)), V.mul(up, r[3] * 0.86)), L = r[3] * 1.05, B = r[3] * 0.74, m = empty();
		for (const [a, b, k] of [[-0.8, -1, 0], [0.8, -1, 0], [1, 0.4, 0], [0.35, 1.25, 0], [-0.35, 1.25, 0], [-1, 0.4, 0]]) { m.P.push(V.add(c, V.add(V.mul(side, a * B), V.add(V.mul(w, b * L), V.mul(up, 0.004 - Math.abs(a) * 0.005))))); m.N.push(up); m.UV.push([0, 0]); m.C.push([0.97, 1, 0, o.nail / 10]); }
		for (let k = 1; k < 5; k++) m.idx.push(0, k, k + 1); out.push(m);
	}
	if (o.ring) { const w = ways[0], c = V.add(at, V.mul(w, longs[0] * 0.55)), up = V.norm(V.cross(side, w)), k = (r[0] + r[1]) / 2 + 0.006, b = d => ({ c: V.add(c, V.mul(w, d)), x: V.mul(side, k * (d ? 1 : 1.16)), y: V.mul(up, k * (d ? 1 : 1.16)), light: 1, along: 0.2 }); out.push(loft([b(-0.016), b(0), b(0.016)], 6, GOLD)); }
	out.joints = pts; out.up = V.norm(V.cross(side, ways[1])); out.side = side; return out;
}
const TORN = [0.012, -0.018, 0.022, -0.006, 0.016, -0.024, 0.004];
// o: bends = [thumb, index, middle, ring, little], each three angles; spread = degrees between the fingers; nail, ring, id
function hand(o) {
	const id = o.id ?? SKIN, fat = o.fat ?? 1, out = [], joints = [];
	const F = [[-0.108, -0.004, -0.140, [0.135, 0.095, 0.075], -1.5], [-0.036, 0.006, -0.160, [0.150, 0.105, 0.080], -0.45], [0.036, 0.004, -0.155, [0.140, 0.100, 0.078], 0.55], [0.104, -0.008, -0.125, [0.108, 0.076, 0.065], 1.6]];
	F.forEach(([x, y, z, l, s], i) => {
		const f = finger([x, y, z], s * o.spread, o.bends[i + 1], l, [0.047, 0.041, 0.037, 0.032].map(r => r * fat * (i === 3 ? 0.86 : 1)), { id, nail: o.nail, ring: o.ring === i + 1 });
		out.push(...f); joints.push(f);
	});
	const t = finger([-0.105, -0.018, 0.045], -48 - (o.thumb ?? 0), o.bends[0], [0.115, 0.095, 0.080], [0.056, 0.047, 0.043, 0.036].map(r => r * fat), { id, nail: o.nail }); out.push(...t); joints.push(t);
	const R = (z, w, h, y, light, torn) => ({ c: [0, y, z], x: [w * (fat > 1 ? 1.06 : 1), 0, 0], y: [0, h * (fat > 1 ? 1.1 : 1), 0], light, torn });
	const palm = [R(0.250, 0.076, 0.058, 0, 0.85, TORN), R(0.120, 0.080, 0.056, 0, 1), R(0.030, 0.128, 0.070, -0.008, 1), R(-0.105, 0.150, 0.058, -0.002, 1), R(-0.165, 0.140, 0.038, -0.004, 0.55), R(-0.188, 0.07, 0.010, -0.004, 0.3)];
	if (o.cuff) palm.splice(0, 2, R(0.235, 0.118, 0.092, 0, 0.9, TORN), R(0.165, 0.098, 0.074, 0, 0.7), R(0.120, 0.090, 0.064, 0, 0.6));
	const p = loft(palm.slice().reverse(), 7, id, { turn: 0.25 }); if (o.cuff) p.C = p.C.map((c, i) => p.P[i][2] > 0.15 ? [c[0], c[1], c[2], CUFF / 10] : c); out.push(p);
	for (let i = p.P.length - 8; i < p.P.length; i++) p.C[i][3] = (o.cuff ? id : [0.13, 0.07, 0.10, 0.14, 0.08, 0.12, 0.09][(i - p.P.length + 8) % 7] * 10) / 10;   // (dried blood up to its wrist: ragged)
	// the cut: meat a little way in, the two bones out of it
	const e = o.cuff ? 0.205 : 0.236, cap = loft([{ c: [0, 0, e + 0.004], x: [0.073, 0, 0], y: [0, 0.055, 0], light: 0.75 }, { c: [0, 0, e - 0.016], x: [0.004, 0, 0], y: [0, 0.004, 0], light: 0.5 }], 7, CUT, { turn: 0.25 }); cap.N = cap.N.map(() => [0, 0, 1]); out.push(cap);
	for (const x of [-0.032, 0.030]) out.push(loft([{ c: [x, 0.004, e - 0.02], x: [0.022, 0, 0], y: [0, 0.022, 0], light: 0.6 }, { c: [x, 0.004, e + 0.030], x: [0.020, 0, 0], y: [0, 0.020, 0], light: 1 }, { c: [x, 0.004, e + 0.022], x: [0.003, 0, 0], y: [0, 0.003, 0], light: 0.3 }], 4, BONES));
	const m = join(out); m.joints = joints; return m;
}
const KINDS = {
	// spread wide, half bent: it holds on like a spider
	open: { spread: 9, thumb: 14, nail: PAINT, bends: [[10, 22, 18], [4, 26, 20], [0, 24, 22], [2, 26, 20], [6, 28, 20]] },
	// clutching
	claw: { spread: 6, thumb: 0, nail: NAIL, ring: 3, bends: [[22, 30, 26], [-6, 52, 44], [-10, 56, 46], [-6, 54, 46], [0, 50, 44]] },
	// one finger out
	point: { spread: 4, thumb: -22, nail: NAIL, bends: [[30, 34, 30], [-4, 6, 6], [30, 82, 58], [34, 84, 60], [36, 80, 60]] },
	// a dirty work glove
	glove: { spread: 7, thumb: 8, id: GLOVE, fat: 1.16, cuff: true, bends: [[12, 20, 14], [6, 20, 16], [2, 18, 18], [6, 22, 18], [10, 24, 18]] },
};
exports.build = () => { const o = {}; for (const [k, v] of Object.entries(KINDS)) { o[k + '_r'] = hand(v); o[k + '_l'] = mirrored(k + '_r'); } return o; };

// Its lines by hand: tendons, knuckles, the lines of a palm.
const lines = kind => (q, S, T) => {
	const big = exports.comic.big, B = p => V.mul(p, big), of = hand(KINDS[kind]).joints, glove = kind === 'glove';
	const mark = (pts, wide, n, shape = t => Math.pow(Math.sin(Math.PI * T.clamp(t, 0.03, 0.97)), 0.7)) => {
		const P = [], W = [], N = []; pts.forEach((p, i) => { const f = q.feel(S, B(p), n); if (!f) return; P.push(V.add(f.p, V.mul(f.n, 0.0003))); N.push(f.n); W.push(wide * big * shape(i / (pts.length - 1))); });
		if (P.length > 1) q.stroke(P, W, N);
	};
	const curve = (a, b, c, n = 9) => Array.from({ length: n }, (_, i) => { const t = i / (n - 1), u = 1 - t; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * b[k] + t * t * c[k]); }), fade = t => Math.pow(1 - t, 0.8);
	of.slice(0, 4).forEach((f, i) => {
		const k = f.joints[0];
		if (!glove) mark(curve([k[0], 0.06, k[2] + 0.012], [k[0] * 0.8, 0.07, -0.05], [k[0] * 0.45, 0.07, 0.05 + 0.02 * (i % 2)]), 0.0085, [0, 1, 0], fade);   // a tendon
		mark(curve([k[0] - 0.032, 0.05, k[2] + 0.006], [k[0], 0.06, k[2] + 0.030], [k[0] + 0.032, 0.05, k[2] + 0.006], 7), 0.0075, [0, 1, 0]);   // its knuckle
	});
	of.forEach(f => [1, 2].forEach(j => {
		const p = f.joints[j], w = V.norm(V.sub(f.joints[j + 1], f.joints[j - 1])), up = V.norm(V.cross(f.side, w)), r = 0.034;
		for (const d of j === 1 ? [-0.010, 0.012] : [0.002]) mark([-1, -0.5, 0, 0.5, 1].map(s => V.add(V.add(p, V.mul(w, d - 0.006 * (1 - s * s))), V.add(V.mul(f.side, s * r * 0.8), V.mul(up, r)))), 0.0060, up);
		mark([-1, -0.5, 0, 0.5, 1].map(s => V.add(p, V.add(V.mul(f.side, s * r), V.mul(up, -r)))), 0.0090, V.mul(up, -1));
	}));
	const D = [0, -1, 0];
	if (!glove) {
		mark(curve([-0.115, -0.06, -0.035], [0.0, -0.06, -0.02], [-0.02, -0.06, 0.11]), 0.0095, D); mark(curve([-0.12, -0.06, -0.055], [0.0, -0.06, -0.075], [0.115, -0.06, 0.005]), 0.0085, D); mark(curve([0.135, -0.05, -0.075], [0.02, -0.06, -0.10], [-0.05, -0.05, -0.14]), 0.0085, D);
		for (const s of [1, -1]) for (let i = 0; i < 6; i++) { const x = -0.055 + i * 0.022; mark([[x, 0.05 * s, 0.245], [x * 0.95, 0.055 * s, 0.215 - (i % 3) * 0.014]], 0.0080, [0, s, 0], fade); }   // torn where it was cut off
	} else {
		mark(curve([-0.10, 0.06, 0.142], [0, 0.07, 0.146], [0.10, 0.06, 0.142]), 0.0090, [0, 1, 0], () => 1); mark(curve([-0.10, -0.06, 0.142], [0, -0.07, 0.146], [0.10, -0.06, 0.142]), 0.0090, D, () => 1);
		for (let i = 0; i < 3; i++) mark(curve([-0.07 + i * 0.07, 0.07, -0.09], [-0.065 + i * 0.066, 0.07, -0.03], [-0.055 + i * 0.055, 0.07, 0.03]), 0.0080, [0, 1, 0]);
	}
};
const flat = { shut: 0.3, folds: 0.4, forms: 0.4, under: 0 };
exports.comic = {
	big: 0.32, texel: 0.0026, shader: 'drawn_hands',
	ink: { axis: 2, shut: 0.62, folds: 1.1, forms: 0.9, under: 0.05, black: 0.52, nicks: 2, apart: 0.0062, long: 0.012, mats: { [CUT]: { ...flat, light: -0.02 }, [BONES]: { ...flat, light: 0.1 }, [NAIL]: { plain: true, light: 0.05 }, [PAINT]: { plain: true, light: 0.0 }, [GOLD]: { shut: 0.2, folds: 0.6, light: 0.05 }, [CUFF]: { light: -0.02 } } },
	pieces: Object.fromEntries(Object.keys(KINDS).map(k => [k + '_r', { hand: lines(k) }])),
	//        its dark places, its own colour, where it catches light: skin, the cut, bones, nails, painted nails, gold, glove, its cuff
	paints: [['56357a', 'b687d8', 'ecd3f7'], ['17070b', '2a0b11', '3f141b'], ['8a8270', 'd9d0b4', 'f3edd8'], ['5f5662', 'b5a9ad', 'ded6d2'], ['0f3f43', '1c767a', '54b3ae'], ['5a3a12', 'c79530', 'f4d777'], ['221c17', '4b4135', '746650'], ['16120e', '2e2720', '4a4034']],
};

// ---------------------------------------------------------------- the giant hand (metres; the same way round: fingers along -Z, back up, thumb to -X)
// Its bones: 0 the palm, 1..12 four fingers with three each, 13..15 the thumb. A place is in its bone's own space (the bone runs along -Z from its joint).
const GIANT = {
	palm: [[2.30, 0.92, 0.50], [1.0, 1.38, 0.54], [-1.1, 1.70, 0.50], [-2.00, 1.66, 0.36]],   // z, half as wide, half as thick
	joints: [[-1.32, 0, -1.90], [-0.44, 0.06, -2.05], [0.44, 0.05, -2.00], [1.28, -0.04, -1.70], [-1.25, -0.12, 0.35]],
	longs: [[1.60, 1.15, 0.95], [1.80, 1.30, 1.00], [1.68, 1.20, 0.95], [1.28, 0.92, 0.80], [1.45, 1.20, 1.00]],
	thick: [[0.40, 0.36, 0.31], [0.41, 0.37, 0.32], [0.40, 0.35, 0.31], [0.35, 0.31, 0.27], [0.46, 0.40, 0.33]],
	yaws: [-10, -2, 6, 15, -42],
};
const HOW_MANY = 300, WEIGHTS = [0.38, 0.34, 0.23, 0.05], GREEN = [0.0, 0.10, 0.62, 1.0];   // (open, claw, point, glove; how many are the green ones: in its palm, and along its fingers to their tips)
exports.places = () => {
	let seed = 11; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
	const all = [], put = (bone, at, out, over) => all.push({ bone, at, out: V.norm(out), over });
	const G = GIANT, area = [];
	for (let i = 0; i < 1500; i++) {   // the palm: both faces and its edge
		const z = mix(G.palm[0][0], G.palm[3][0], rnd()); let k = 0; while (k < 2 && z < G.palm[k + 1][0]) k++;
		const a = G.palm[k], b = G.palm[k + 1], t = (z - a[0]) / (b[0] - a[0]), w = mix(a[1], b[1], t), h = mix(a[2], b[2], t);
		const round = 2 * (2 * (w - h)) + 2 * Math.PI * h; let u = rnd() * round; const flat = 2 * (w - h);
		const e = u < flat ? [[-w + h + u, h], [0, 1]] : (u -= flat) < flat ? [[-w + h + u, -h], [0, -1]] : (u -= flat) < Math.PI * h ? [[w - h + Math.sin(u / h) * h, Math.cos(u / h) * h], [Math.sin(u / h), Math.cos(u / h)]] : (u -= Math.PI * h, [[-w + h - Math.sin(u / h) * h, Math.cos(u / h) * h], [-Math.sin(u / h), Math.cos(u / h)]]);
		put(0, [e[0][0], e[0][1], z], [e[1][0], e[1][1], 0], [e[0][0], e[0][1], z]);
	}
	G.joints.forEach((j, f) => {
		const yaw = G.yaws[f] * DEG, d = [Math.sin(yaw), 0, -Math.cos(yaw)], side = [Math.cos(yaw), 0, Math.sin(yaw)]; let from = 0;
		G.longs[f].forEach((l, k) => {
			const r = G.thick[f][k], bone = (f < 4 ? 1 + f * 3 : 13) + k, many = Math.round(l * r * 330);
			for (let i = 0; i < many; i++) { const s = rnd() * l, a = rnd() * Math.PI * 2, n = [Math.cos(a), Math.sin(a), 0], at = [n[0] * r, n[1] * r, -s]; put(bone, at, n, V.add(j, V.add(V.mul(d, from + s), V.add(V.mul(side, at[0]), [0, at[1], 0])))); }
			if (k === 2) for (let i = 0; i < 60; i++) { const a = rnd() * Math.PI * 2, b = rnd() * 1.1, n = [Math.cos(a) * Math.cos(b), Math.sin(a) * Math.cos(b), -Math.sin(b)], at = [n[0] * r, n[1] * r, -l + n[2] * r]; put(bone, at, n, V.add(j, V.add(V.mul(d, from + l + Math.sin(b) * r), V.add(V.mul(side, at[0]), [0, at[1], 0])))); }
			from += l;
		});
	});
	// one after the other, each as far as it gets from the ones before it: so the first ones, however many, are always spread over all of it
	const far = all.map(() => 1e9), chosen = []; let next = all.reduce((b, c, i) => c.over[2] < all[b].over[2] ? i : b, 0);
	for (let n = 0; n < HOW_MANY; n++) {
		const c = all[next]; chosen.push(c); let best = -1;
		all.forEach((q, i) => { const d = V.len(V.sub(q.over, c.over)) + V.len(V.sub(q.out, c.out)) * (q.bone && c.bone ? 0.24 : 0.52); if (d < far[i]) far[i] = d; if (far[i] > (best < 0 ? -1 : far[best])) best = i; });
		next = best;
	}
	const left = WEIGHTS.map(w => w * HOW_MANY);
	return chosen.map((c, i) => {
		// it holds on along the finger, most of them toward its tip; some any way
		const turn = (rnd() < 0.72 ? (rnd() - 0.5) * 70 : (rnd() - 0.5) * 330) * DEG, x = V.norm(V.cross(c.out, [0, 0.0001, 1])), z = V.norm(V.cross(x, c.out)), ahead = V.add(V.mul(z, -Math.cos(turn)), V.mul(x, Math.sin(turn)));
		let kind = 0; const w = left.map((l, k) => Math.max(l, 0) * (0.6 + rnd())); w.forEach((v, k) => { if (v > w[kind]) kind = k; }); left[kind] -= 1;
		kind = kind * 2 + (rnd() < GREEN[c.bone ? (c.bone - 1) % 3 + 1 : 0] ? 1 : 0);   // (a right one, or a green left one)
		const down = V.norm(V.sub(ahead, V.mul(c.out, 0.10 + 0.12 * rnd()))), back = V.norm(V.sub(c.out, V.mul(down, V.dot(c.out, down))));
		return { bone: c.bone, kind, at: V.add(V.sub(c.at, V.mul(ahead, 0.115)), V.mul(c.out, 0.02 + 0.05 * rnd())), ahead: down, out: back };
	});
};
if (require.main === module && process.argv[2] === 'places') {
	const fs = require('fs'), path = require('path'), list = exports.places(), v = k => `PackedVector3Array(${list.map(p => p[k].map(x => +x.toFixed(3)).join(', ')).join(', ')})`, n = k => `PackedInt32Array(${list.map(p => p[k]).join(', ')})`, file = path.join(__dirname, '../../resources/enemies/show_of_hands/places.tres');
	fs.mkdirSync(path.dirname(file), { recursive: true });
	fs.writeFileSync(file, `[gd_resource type="Resource" script_class="HandPlaces" format=3]\n\n[ext_resource type="Script" path="res://scripts/enemies/bodies/show_of_hands_places.gd" id="1"]\n\n[resource]\nscript = ExtResource("1")\nbone = ${n('bone')}\nkind = ${n('kind')}\nat = ${v('at')}\nahead = ${v('ahead')}\nout = ${v('out')}\n`);
	console.log(list.length, 'places', list.reduce((o, p) => (o[p.bone] = (o[p.bone] || 0) + 1, o), {}));
}
