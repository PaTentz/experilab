// Draws ink on your arms, hands, sword, pistol and hook, with the brush of draw.js (his). They are dark metal, so: black in every gap and under
// every plate, brush strokes that run out of it, a pale hard shape where a plate catches the light, a scratch here and there. Never a pattern.
//   node tools/comic/drawings/hands.js <folder with unwrap_hands.gd's raw numbers> [piece ...]
const path = require('path'), { Piece, V, clamp, mix, step, noise, rnd, start } = require('./draw.js');
const RAW = process.argv[2], ONLY = process.argv.slice(3), OUT = path.join(process.env.OUT, 'hands');
const make = (name, big, fine) => new Piece(name, { raw: RAW, out: OUT, big, fine, all: true });

// Sides where two faces meet at an angle: [a, b, the way out between them, how sharp (degrees; below 0 = a groove)].
function sides(q, least) {
	const key = i => [0, 1, 2].map(k => Math.round(q.P[i * 3 + k] * 4000)).join(), name = new Map(), id = i => { const k = key(i); if (!name.has(k)) name.set(k, name.size); return name.get(k); }, seen = new Map(), out = [];
	for (let t = 0; t < q.I.length; t += 3) {
		const v = [0, 1, 2].map(k => q.I[t + k]), p = v.map(i => q.p(i)), n = V.norm(V.cross(V.sub(p[2], p[0]), V.sub(p[1], p[0]))), c = V.mul(V.add(V.add(p[0], p[1]), p[2]), 1 / 3), w = v.map(id);
		for (let k = 0; k < 3; k++) {
			const a = w[k], b = w[(k + 1) % 3], e = a < b ? a * 4194304 + b : b * 4194304 + a; if (a === b) continue;
			if (!seen.has(e)) { seen.set(e, { n, c, a: p[k], b: p[(k + 1) % 3] }); continue; }
			const o = seen.get(e), turn = Math.acos(clamp(V.dot(o.n, n), -1, 1)) * 57.3; if (turn < least) continue;
			out.push([o.a, o.b, V.norm(V.add(o.n, n)), V.dot(V.sub(c, o.c), o.n) > 0 ? -turn : turn, o.n, n]);
		}
	}
	return out;
}
// Those sides joined end to end, so a stroke runs along them in one go.
function chains(list) {
	const K = p => p.map(x => Math.round(x * 4000)).join(), at = new Map(), used = new Set(), out = [];
	list.forEach((e, i) => { for (const p of [e[0], e[1]]) { const k = K(p); if (!at.has(k)) at.set(k, []); at.get(k).push(i); } });
	const go = (from, p, d) => { const pts = []; for (let s = 0; s < 400; s++) { let best = -1, bd = 0.80; for (const i of at.get(K(p)) ?? []) { if (used.has(i)) continue; const e = list[i], o = K(e[0]) === K(p) ? e[1] : e[0], w = V.dot(V.norm(V.sub(o, p)), d); if (w > bd) { bd = w; best = i; } } if (best < 0) break; used.add(best); const e = list[best], o = K(e[0]) === K(p) ? e[1] : e[0]; d = V.norm(V.sub(o, p)); p = o; pts.push([p, e]); } return pts; };
	list.forEach((e, i) => { if (used.has(i)) return; used.add(i); const d = V.norm(V.sub(e[1], e[0])), f = go(i, e[1], d), b = go(i, e[0], V.mul(d, -1)).reverse(); out.push({ pts: [...b.map(x => x[0]), e[0], e[1], ...f.map(x => x[0])], n: [...b.map(x => x[1][2]), e[2], e[2], ...f.map(x => x[1][2])], sharp: e[3] }); });
	return out;
}
const length = p => { let l = 0; for (let i = 1; i < p.length; i++) l += V.len(V.sub(p[i], p[i - 1])); return l; };
// Along a chain: thick where the hand pressed, thin where it let go, off for a moment here and there.
function along(q, c, wide, o = {}) {
	const L = length(c.pts), pts = [], w = [], ns = [], from = rnd() * 50, fine = o.fine ?? 0.012; let l = 0;
	for (let i = 0; i + 1 < c.pts.length; i++) { const a = c.pts[i], b = c.pts[i + 1], d = V.len(V.sub(b, a)), N = Math.max(1, Math.ceil(d / fine)); for (let k = 0; k < N; k++) { const t = (l + d * k / N) / L; pts.push(V.lerp(a, b, k / N)); ns.push(c.n[i]); w.push(wide * (o.shape ? o.shape(t) : 1) * mix(1, Math.max(0, noise((l + d * k / N) * (o.often ?? 14) + from, 3, 1) * 1.9 - (o.off ?? 0.1)), o.rough ?? 0.7)); } l += d; }
	pts.push(c.pts[c.pts.length - 1]); ns.push(c.n[c.n.length - 1]); w.push(0);
	q.stroke(pts, w, ns, { to: o.to });
}

// What hangs together, and how thick it is: a thin cord or rail gets one flat tone, no lines on it (they'd be dots on your screen).
function parts(q, thin) {
	const key = new Map(), up = [], find = i => { while (up[i] !== i) i = up[i] = up[up[i]]; return i; }, id = new Int32Array(q.n);
	for (let i = 0; i < q.n; i++) { const k = [0, 1, 2].map(k => Math.round(q.P[i * 3 + k] * 4000)).join(); if (!key.has(k)) { key.set(k, up.length); up.push(up.length); } id[i] = key.get(k); }
	const own = q.I; for (let t = 0; t < own.length; t += 3) { const a = find(id[own[t]]), b = find(id[own[t + 1]]); up[a] = b; up[find(id[own[t + 2]])] = b; }
	const of = new Map(); for (let t = 0; t < own.length; t += 3) { const c = find(id[own[t]]); if (!of.has(c)) of.set(c, { a: 0, lo: [9, 9, 9], hi: [-9, -9, -9] }); const o = of.get(c), p = [0, 1, 2].map(k => q.p(own[t + k])); o.a += V.len(V.cross(V.sub(p[1], p[0]), V.sub(p[2], p[0]))) / 2; for (const x of p) for (let k = 0; k < 3; k++) { o.lo[k] = Math.min(o.lo[k], x[k]); o.hi[k] = Math.max(o.hi[k], x[k]); } }
	const out = new Uint8Array(q.n), where = new Set(); for (let i = 0; i < q.n; i++) { const o = of.get(find(id[i])); if (o && o.a / (6.283 * V.len(V.sub(o.hi, o.lo))) < thin) { out[i] = 1; where.add(q.p(i).map(x => Math.round(x * 4000)).join()); } }
	return { thin: out, at: p => where.has(p.map(x => Math.round(x * 4000)).join()) };
}
// A number per point, evened out over its neighbours that look the same way.
function even(q, get, far) {
	const at = new Map(), K = p => p.map(x => Math.floor(x / far)); for (let i = 0; i < q.n; i++) { const k = K(q.p(i)).join(); if (!at.has(k)) at.set(k, []); at.get(k).push(i); }
	const out = new Float32Array(q.n); for (let i = 0; i < q.n; i++) { const p = q.p(i), n = q.nor(i), c = K(p); let s = 0, w = 0; for (let x = -1; x <= 1; x++) for (let y = -1; y <= 1; y++) for (let z = -1; z <= 1; z++) for (const j of at.get([c[0] + x, c[1] + y, c[2] + z].join()) ?? []) { const d = V.len(V.sub(q.p(j), p)); if (d > far || V.dot(q.nor(j), n) < 0.7) continue; const k = 1 - d / far + 0.01; s += get(j) * k; w += k; } out[i] = s / w; }
	return out;
}

// A piece of metal. o.light = where the light is painted from; what each of its materials is: how light its paint is, how much black it takes.
function metal(name, o) {
	const q = o.piece?.() ?? make(name, o.big, 0.030), light = V.norm(o.light), what = i => Math.round(q.C[i * 4 + 3] * (o.kinds ?? 10)), stuff = k => o.stuff?.[k] ?? {};
	q.shine = new Float32Array(q.w * q.h).fill(-1);
	const lit = n => o.round ? 0.75 : V.dot(n, light);   // (a round thing turns in your hand: no side of it is the lit one)
	const { thin, at: isThin } = parts(q, (o.thin ?? 0.0024) * o.big), shut = even(q, i => q.C[i * 4 + 1], o.big * 0.012), hollow = even(q, i => 1.5 * Math.max(q.fold[i] - 0.05, 0) + 1.2 * Math.max(q.form[i] - 0.05, 0), o.big * 0.014), up = o.axis ?? 1;
	// how far a point is to the shadow's side of the piece at that height: so the black gathers along one side of a plate and strokes run out of it, however flat it is
	const rows = new Map(), row = p => Math.floor(p[up] / (o.big * 0.02)) + (o.limbs ? 4096 * Math.round(p[0] / (o.limbs * o.big)) : 0), across = p => V.dot(p, light) - p[up] * light[up]; for (let i = 0; i < q.n; i++) { const p = q.p(i), k = row(p), r = rows.get(k) ?? [9, -9], x = across(p); rows.set(k, [Math.min(r[0], x), Math.max(r[1], x)]); }
	const side = i => { const p = q.p(i), r = rows.get(row(p)); return o.round ? 0.5 : (across(p) - r[0]) / Math.max(r[1] - r[0], 1e-3); };
	const S = q.field(i => { const n = q.nor(i), m = stuff(what(i)); if (thin[i]) return 0.9; const s = 1 - (m.shut ?? 0.55) * step(0.60, 0.08, shut[i]) - 0.55 * step(0.06, 0.34, hollow[i]) - (m.under ?? 0.50) * step(0.25, -0.70, lit(n) * 0.6 + (side(i) - 0.5) * 1.3) - (m.dark ?? 0); return 0.5 + (s - 0.5) * 1.5; });
	const made = q.blacks(S, 0.50, { apart: o.apart ?? 0.013, long: o.long ?? 0.034, slant: 0.12 });
	const list = chains(sides(q, 28)); let ink = 0, pale = 0;
	for (const c of list) {
		const L = length(c.pts); if (L < 0.022 || isThin(c.pts[0])) continue;
		if (c.sharp < 0) { along(q, c, 0.0034, { rough: 0.5 }); ink++; }
		else if (lit(c.n[0]) > 0.15 && L > 0.05 && rnd() < (o.shines ?? 0.7)) { along(q, c, 0.0062 * clamp(0.4 + lit(c.n[0]), 0.6, 1.2), { to: q.shine, rough: 0.7, off: 0.12, often: 3 }); pale++; }
		else if (lit(c.n[0]) < 0.0) { along(q, c, 0.0026, { rough: 0.8 }); ink++; }
	}
	// scratches: long, thin, few
	const flat = []; for (let i = 0; i < q.n; i++) if (S[i] > 0.86 && !stuff(what(i)).soft && Math.abs(q.fold[i]) < 0.08) flat.push(i);
	for (let k = 0; k < (o.scratches ?? 8) && flat.length; k++) { const i = flat[Math.floor(rnd() * flat.length)], n = q.nor(i), a = V.norm(V.cross(n, [1, 0.2, 0.1])); q.run(q.p(i), n, V.add(a, V.mul(V.cross(n, a), rnd() - 0.5)), 0.05 + 0.07 * rnd(), 0.0016, { bend: 0.25, shape: t => Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.7) }); }
	o.more?.(q, S);
	const axis = o.axis ?? 1;
	q.save(S, { axis, tone: (i, s) => {
		const x = q.X[i * 3], y = q.X[i * 3 + 1], z = q.X[i * 3 + 2], m = stuff(what(q.I[q.own[i]])), n = V.norm(q.lay(q.N, 3, i));
		if (m.tone) return m.tone(q, i, n);
		if (thin[q.I[q.own[i]]]) return 0.52;
		const l = lit(n), a = axis === 1 ? y : z, b = axis === 1 ? z : y, brush = noise(x * 34 + 7, b * 34, a * 3.2) * 0.65 + noise(x * 90, b * 90 + 3, a * 7) * 0.35 - 0.5;   // (long strokes along it)
		const shine = clamp(q.shine[i] / 0.004, -1, 1) * 0.5 + 0.5;
		return Math.max(0.46 + (l - 0.62) * (m.round ?? 0.36) + brush * (m.brush ?? 0.42) - (1 - s) * 0.5 + (m.up ?? 0), shine > 0.5 ? 0.5 + shine * 0.5 * (m.shine ?? 1) : 0);
	} });
	return `strokes ${made}, grooves and undersides ${ink}, pale sides ${pale}`;
}

// The blade: two bars round the fire. (You see their far sides from inside, in the game too: that's why the fire shows.) The one with the edge: a pale ground line along it, black where it meets the fire; the back: black, strokes running down out of it.
function blade() {
	const big = 5, q = make('blade', big, 0.05), S = q.field(() => 1), Z = z => clamp((-z / big - 0.06) / 0.985, 0, 1), put = (pts, w, n) => q.stroke(pts, w, n);
	// how far across it is: from the row of points at that height
	const rows = new Map(); for (let i = 0; i < q.n; i++) { const k = Math.round(-q.P[i * 3 + 2] * 12); const r = rows.get(k) ?? [9, -9]; r[0] = Math.min(r[0], q.P[i * 3]); r[1] = Math.max(r[1], q.P[i * 3]); rows.set(k, r); }
	const row = z => { const k = -z * 12, a = rows.get(Math.floor(k)), b = rows.get(Math.floor(k) + 1) ?? a; if (!a) return b ?? [-0.2, 0.07]; const t = k - Math.floor(k); return [mix(a[0], b[0], t), mix(a[1], b[1], t)]; };
	const X = (z, k) => { const r = row(z); return mix(r[0], r[1], k); };
	for (const s of [1, -1]) {
		const n = [0, s, 0], on = (z, k) => { const p = [X(z, k), -s * 0.012, z], f = q.feel(S, p, n); return f ? V.add(f.p, V.mul(f.n, 0.0004)) : p; };
		const run = (pts, w) => put(pts.map(([z, k]) => on(z, k)), w, n);
		for (let z = -0.33; z > -5.05; z -= 0.040 + rnd() * 0.060) {   // out of the black along the fire, toward the edge and toward the back
			const l = 0.05 + 0.17 * rnd() * rnd() + 0.06 * noise(z * 4, 3, s), w = 0.0036 + rnd() * 0.0030;
			run([[z, 0.40], [z - 0.03, 0.40 - l * 0.5], [z - 0.085, 0.40 - l]], [w * 1.6, w, 0]);
			if (rnd() < 0.75) run([[z, 1.0], [z - 0.03, 0.90], [z - 0.07, 0.86 - 0.12 * rnd()]], [w * 1.5, w, 0]);
		}
		for (let k = 0; k < 22; k++) { const z = mix(-0.4, -4.9, rnd()), a = 0.04 + rnd() * 0.22, l = 0.10 + rnd() * 0.35; run([[z, a], [z - l * 0.5, a + 0.02], [z - l, a + rnd() * 0.05]], [0, 0.0022, 0]); }
	}
	const list = chains(sides(q, 28)); for (const c of list) if (c.sharp < 0 && length(c.pts) > 0.05) along(q, c, 0.004);
	q.save(S, { axis: 2, tone: i => {
		const z = q.X[i * 3 + 2], r = row(z), k = (q.X[i * 3] - r[0]) / Math.max(r[1] - r[0], 1e-4), brush = noise(q.X[i * 3] * 40, 3, z * 2.2) - 0.5, up = Math.abs(q.lay(q.N, 3, i)[1]);
		if (k < 0.30 + 0.08 * noise(z * 3, 8, 2) && k < 0.40) return k < 0.17 + 0.07 * noise(z * 5, 1, 1) ? 0.95 : 0.52 + brush * 0.30;
		return up < 0.4 ? 0.5 : k > 0.80 ? 0.34 + brush * 0.5 : 0.52 + brush * 0.40;
	} });
	return 'by hand';
}

const HAND = { 0: { round: 0.40 }, 1: { up: 0.05, round: 0.44 }, 2: { dark: 0.16, shut: 0.75, shine: 0.6 }, 3: { soft: true }, 4: { shut: 0, under: 0, tone: () => 0.5 } };
const ARM = { 0: { round: 0.30, under: 0.42, up: 0.03 }, 1: { up: 0.05, round: 0.40, under: 0.42 }, 2: { dark: 0.14, shine: 0.6 }, 3: { shut: 0, under: 0, tone: () => 0.5 } };
const SLEEVE = { ...ARM, 3: { soft: true, under: 0.55, round: 0.5 } };
const hand = side => ({ big: 4.5, light: [side * 0.45, -0.25, 0.85], stuff: HAND, scratches: 7 });
// PLAIN = a small flat piece: its paint is flat; TUBE = a hose: a dark side, a middle, one pale line along its top, nothing else.
const PLAIN = { 0: { shut: 0.3, tone: (q, i, n) => V.dot(n, V.norm([-0.35, 0.80, 0.45])) > 0.75 ? 0.5 : 0.3 } };
const CALM = { 0: { brush: 0.10, shut: 0.4 } };
const TUBE = { 0: { shut: 0, under: 0, tone: (q, i, n) => { const l = V.dot(n, V.norm([-0.35, 0.80, 0.45])); return l > 0.86 ? 0.85 : l > 0.05 ? 0.5 : 0.2; } } };
const IRON = { big: 6, axis: 2, light: [-0.35, 0.80, 0.45], scratches: 5 }, ROUND = { big: 6, axis: 2, round: true, light: [-0.35, 0.80, 0.45], scratches: 0 };
const HOW = {
	hand_round_r: hand(1), hand_gun_r: hand(1), hand_open_r: hand(1), hand_round_l: hand(-1), hand_fist_l: hand(-1), hand_claw_l: hand(-1),
	forearm_r: { big: 3.5, light: [0.45, 0.1, 0.85], stuff: ARM, scratches: 12, long: 0.045 }, forearm_l: { big: 3.5, light: [-0.45, 0.1, 0.85], stuff: ARM, scratches: 12, long: 0.045 },
	upper_arm_r: { big: 3.0, light: [0.45, 0.1, 0.85], stuff: SLEEVE, scratches: 4, long: 0.06 }, upper_arm_l: { big: 3.0, light: [-0.45, 0.1, 0.85], stuff: SLEEVE, scratches: 4, long: 0.06 },
	guard: { big: 6, light: [0.3, 0.8, 0.4], axis: 2, scratches: 4 }, grip: { big: 6, round: true, shines: 0.3, light: [0.5, 0.8, 0.1], axis: 2, scratches: 5 }, wraps: { big: 6, round: true, shines: 0.12, light: [0.5, 0.8, 0.1], axis: 2, scratches: 0, apart: 0.012, long: 0.030 },
	bands: { big: 6, round: true, shines: 0.5, light: [0.5, 0.8, 0.1], axis: 2, scratches: 0 }, collars: { big: 8, round: true, shines: 0.5, light: [0.5, 0.8, 0.1], axis: 2, scratches: 0 }, cap: { big: 6, round: true, light: [0.5, 0.8, 0.3], axis: 2, scratches: 1 }, blade,
	pistol_rails: IRON, pistol_frame: { ...IRON, scratches: 9 }, pistol_butt: { ...IRON, stuff: PLAIN, scratches: 3 }, pistol_claw: { ...IRON, scratches: 3 }, pistol_grip: { ...IRON, axis: 1, stuff: PLAIN, scratches: 5 },
	pistol_drum: { ...ROUND, scratches: 6, shines: 0.5 }, pistol_coils: { ...ROUND, shines: 0.5 }, pistol_collars: { ...ROUND, big: 8, shines: 0.4 }, pistol_plugs: ROUND, pistol_hoses: { ...ROUND, stuff: TUBE, shines: 0, apart: 0.03 },
	hook_shell: { ...IRON, stuff: CALM }, hook_rails: { ...IRON, stuff: CALM }, hook_fist: { ...IRON, stuff: CALM, scratches: 4 }, hook_reel: { ...ROUND, scratches: 4 }, hook_hub: { ...ROUND, big: 4 }, hook_finger: { ...IRON, big: 3, scratches: 4 },
	ar_rails: IRON, ar_frame: { ...IRON, scratches: 9 }, ar_spine: { ...IRON, stuff: CALM, scratches: 5 }, ar_claw: { ...IRON, scratches: 3 }, ar_mag: { ...IRON, scratches: 6 }, ar_block: { ...IRON, scratches: 5 }, ar_launcher: { ...ROUND, scratches: 5, shines: 0.4 }, ar_bolt: { ...IRON, stuff: CALM },
	ar_bands: { ...ROUND, shines: 0.4 }, ar_collar: { ...ROUND, big: 8, shines: 0.4 }, ar_head: { ...ROUND, shines: 0.4 }, ar_coils: { ...ROUND, shines: 0.5 }, ar_pipes: { ...ROUND, shines: 0.4, scratches: 3 }, ar_plugs: ROUND, ar_handle: { ...ROUND, shines: 0.5 }, ar_hoses: { ...ROUND, stuff: TUBE, shines: 0, apart: 0.03 }, ar_grip: { ...IRON, axis: 1, stuff: PLAIN, scratches: 5 },
};
module.exports = { metal, sides, chains, along, length };   // (body.js: all of you, seen from behind)
if (require.main === module) require('fs').mkdirSync(OUT, { recursive: true });
if (require.main === module) for (const name of ONLY.length ? ONLY : Object.keys(HOW)) { start(name); const t = Date.now(), said = typeof HOW[name] === 'function' ? HOW[name]() : metal(name, HOW[name]); console.log(name, said, Date.now() - t, 'ms'); }
