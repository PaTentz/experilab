// High Horse: a starved black horse on legs ten metres long with too many knees. Its pieces; metres; it looks along -Z, up is Y.
//   bash tools/comic/make.sh high_horse
const { V, MEAT, BONE, DARK, muscle, ball, hole, spike, tube, bez, both, join, field, tag, skin, bar, eye, mirrored, clamp, mix } = require('../comic/kit.js');
const COAT = 0, HIDE = 1, HAIR = 2, HOOF = 3, TOOTH = 4, EYE = 5, PUPIL = 6, FLESH = 7;   // (coat and hide run into each other on one skin: they have to be neighbours)
// How long each bone of a leg is, and how high its fetlock stands over the floor (the rig has the same numbers).
const LEG = { a: 2.4, b: 2.8, c: 2.9, d: 2.7, e: 2.1 }, SOLE = 0.84, NECK = 1.0;

const bump = (t, at, wide) => Math.exp(-(((t - at) / wide) ** 2));
const turnOff = (a, b) => { let d = (a - b) % (Math.PI * 2); if (d > Math.PI) d -= Math.PI * 2; if (d < -Math.PI) d += Math.PI * 2; return d; };
// A long thin thing hanging down from its top, made of rings: `at(t)` = its middle [x, z], `r(t, a)` = how thick it is there (a = 0 in front, a quarter turn = its right), `lit(t, a)` = 1 lit, 0 = a groove.
function shaft(long, rings, sides, r, o = {}) {
	const m = { P: [], N: [], UV: [], C: [], idx: [] }, at = o.at ?? (() => [0, 0]), from = o.from ?? 0, to = o.to ?? 1;
	const point = (t, a) => { const c = at(t), k = r(t, a); return [c[0] + Math.sin(a) * k, -long * t, c[1] - Math.cos(a) * k]; };
	for (let i = 0; i <= rings; i++) {
		const t = mix(from, to, i / rings);
		for (let s = 0; s <= sides; s++) {
			const a = s / sides * Math.PI * 2, e = 0.002;
			m.P.push(point(t, a));
			const u = V.sub(point(t, a + 0.04), point(t, a - 0.04)), v = V.sub(point(t + e, a), point(t - e, a));
			m.N.push(V.norm(V.cross(u, v)));
			m.UV.push([0, 0]); m.C.push([0, clamp(o.lit ? o.lit(t, a) : 1, 0.05, 1), 0, (o.id ? o.id(t, a) : COAT) / 10]);
		}
	}
	for (let i = 0; i < rings; i++) for (let s = 0; s < sides; s++) { const p = i * (sides + 1) + s, q = p + sides + 1; m.idx.push(p, q, p + 1, p + 1, q, q + 1); }
	return m;
}
// Other materials for some of its points: way(point, normal) gives one, or nothing.
const paint = (m, way) => { m.C = m.C.map((c, i) => { const id = way(m.P[i], m.N[i]); return id === undefined ? c : [c[0], c[1], c[2], id / 10]; }); return m; };

// ---------------------------------------------------------------- its trunk: middle at 0, chest in front
// Lines laid on what `core` makes, at place z along it, from its back round to its belly: ribs under the skin.
function rib(core, z, lean, r, from = 0.16, to = 0.93) {
	const pts = []; for (let i = 0; i <= 8; i++) {
		const t = mix(from, to, i / 8), a = t * Math.PI, d = [Math.sin(a), Math.cos(a), 0], zz = z + lean * Math.sin(t * Math.PI * 0.9) + lean * 0.7 * t; let k = 0.1;
		while (k < 1.6 && field(core, [d[0] * k, -0.08 + d[1] * k, zz], true) < 0) k += 0.01;
		pts.push([d[0] * k, -0.08 + d[1] * k, zz]);
	}
	return [0, 2, 4, 6].map(i => muscle(pts[i], pts[i + 1], pts[i + 2], i ? r : r * 0.8, r * 1.08, i === 6 ? r * 0.7 : r, MEAT, { k: 0.055, tendon: 0 }));
}
const knobs = (list, k = 0.07) => list.map(([y, z, r, up = 0.10]) => muscle([0, y - 0.12, z], null, [0, y + up, z + 0.03], r * 1.15, r, r * 0.72, MEAT, { k, tendon: 0 }));
function chest() {
	const core = [
		muscle([0, 0.30, -1.80], [0, 0.40, -0.90], [0, 0.32, 0.45], 0.33, 0.46, 0.34, MEAT, { k: 0.2, tendon: 0 }),
		muscle([0.10, -0.05, -1.72], [0.17, -0.12, -0.75], [0.10, 0.02, 0.45], 0.34, 0.53, 0.34, MEAT, { k: 0.2, tendon: 0 }),
		muscle([0, -0.42, -1.80], [0, -0.78, -0.85], [0, -0.26, 0.42], 0.30, 0.37, 0.24, MEAT, { k: 0.2, tendon: 0 }),
	];
	const s = [...core];
	for (let i = 0; i < 8; i++) s.push(...rib(core, -1.22 + i * 0.205, 0.24, 0.060 - i * 0.002));
	s.push(...knobs([[0.86, -1.60, 0.10, 0.12], [0.98, -1.36, 0.11, 0.20], [1.01, -1.12, 0.11, 0.24], [0.98, -0.88, 0.105, 0.19], [0.92, -0.62, 0.10, 0.14], [0.87, -0.36, 0.095, 0.12], [0.82, -0.10, 0.095, 0.11], [0.78, 0.16, 0.09, 0.11]]));
	s.push(
		muscle([0.24, 0.92, -1.02], [0.50, 0.42, -1.42], [0.50, -0.30, -1.80], 0.10, 0.155, 0.15, MEAT, { k: 0.06 }),   // (its shoulder blade: a sharp bone, a hollow on each side)
		muscle([0.30, 0.76, -1.34], [0.44, 0.30, -1.74], [0.46, -0.28, -1.92], 0.07, 0.115, 0.13, MEAT, { k: 0.05 }),
		muscle([0.36, 0.62, -0.86], [0.55, 0.12, -1.16], [0.50, -0.36, -1.62], 0.07, 0.13, 0.12, MEAT, { k: 0.05 }),
		muscle([0, 0.10, -2.02], [0.05, -0.42, -2.20], [0, -0.92, -1.62], 0.20, 0.21, 0.13, MEAT, { k: 0.10 }),          // (its breastbone, sharp like a keel)
		muscle([0.22, 0.16, -2.0], [0.30, -0.20, -2.08], [0.40, -0.44, -1.86], 0.13, 0.18, 0.15, MEAT, { k: 0.05 }),
		muscle([0, 0.42, -1.86], null, [0, 0.36, -2.12], 0.40, 0.37, 0.34, MEAT, { k: 0.14, tendon: 0 }));
	return join([skin(s, 0.115, { mirror: true, id: COAT })]);
}
function loin() {   // sucked in: hardly more than its spine
	const s = [
		muscle([0, 0.36, 0.18], [0, 0.40, 0.85], [0, 0.44, 1.62], 0.35, 0.26, 0.33, MEAT, { k: 0.16, tendon: 0 }),
		muscle([0.05, 0.02, 0.18], [0.03, 0.20, 0.85], [0.05, 0.22, 1.60], 0.35, 0.20, 0.27, MEAT, { k: 0.16, tendon: 0 }),
		muscle([0, -0.24, 0.16], [0, 0.03, 0.78], [0, 0.10, 1.55], 0.24, 0.12, 0.16, MEAT, { k: 0.14, tendon: 0 }),
		muscle([0.42, 0.24, 0.12], [0.24, 0.38, 0.86], [0.50, 0.58, 1.55], 0.045, 0.050, 0.075, MEAT, { k: 0.05 }),     // (its skin, stretched from the last rib to the hip bone)
		muscle([0.36, -0.16, 0.10], [0.16, 0.14, 0.82], [0.40, 0.28, 1.60], 0.040, 0.040, 0.06, MEAT, { k: 0.05 }),
		...knobs([[0.76, 0.42, 0.09, 0.11], [0.74, 0.68, 0.09, 0.11], [0.74, 0.94, 0.09, 0.11], [0.77, 1.20, 0.09, 0.12]]),
	];
	return join([skin(s, 0.108, { mirror: true, id: COAT })], [0, 0.3, 0.3]);
}
function hips() {
	const s = [
		muscle([0, 0.46, 1.42], [0, 0.56, 1.85], [0, 0.34, 2.52], 0.33, 0.36, 0.20, MEAT, { k: 0.14, tendon: 0 }),
		muscle([0.20, 0.16, 1.55], [0.30, 0.08, 1.95], [0.22, 0.10, 2.40], 0.26, 0.33, 0.20, MEAT, { k: 0.12, tendon: 0 }),
		muscle([0.10, 0.72, 1.70], [0.40, 0.72, 1.50], [0.68, 0.62, 1.40], 0.10, 0.095, 0.145, MEAT, { k: 0.05 }),      // (the hip bones stick out through it)
		ball([0.70, 0.62, 1.40], 0.15, MEAT, { k: 0.05 }),
		muscle([0.64, 0.54, 1.46], [0.56, 0.34, 1.78], [0.52, 0.02, 1.98], 0.085, 0.10, 0.17, MEAT, { k: 0.05 }),
		muscle([0.14, 0.72, 1.92], [0.32, 0.50, 2.26], [0.34, 0.14, 2.58], 0.08, 0.10, 0.12, MEAT, { k: 0.05 }), ball([0.33, 0.12, 2.60], 0.135, MEAT, { k: 0.05 }),
		ball([0.50, -0.02, 1.98], 0.27, MEAT, { k: 0.08 }),
		...knobs([[0.82, 1.46, 0.10, 0.14], [0.88, 1.72, 0.105, 0.17], [0.82, 1.98, 0.10, 0.14], [0.70, 2.22, 0.09, 0.11], [0.56, 2.42, 0.08, 0.09]]),
		muscle([0, 0.40, 2.46], [0, 0.40, 2.66], [0, 0.26, 2.82], 0.13, 0.10, 0.075, MEAT, { k: 0.05 }),
	];
	return join([skin(s, 0.104, { mirror: true, id: COAT })], [0, 0.4, 1.5]);
}

// ---------------------------------------------------------------- its neck: five pieces, each hangs from its top; -Z is its crest, +Z its throat
function neck(i) {
	const wide = mix(0.31, 0.175, i / 5), deep = mix(0.50, 0.25, i / 5), w1 = mix(0.31, 0.175, (i + 1) / 5), d1 = mix(0.50, 0.25, (i + 1) / 5);
	const r = (t, a) => {
		const w = mix(wide, w1, t), d = mix(deep, d1, t), e = 1 / Math.hypot(Math.sin(a) / w, Math.cos(a) / d), knuckle = 1 + 0.17 * bump(t, 0.0, 0.17) + 0.17 * bump(t, 1.0, 0.17) - 0.05 * bump(t, 0.5, 0.25);
		let k = e * knuckle;
		k += 0.055 * bump(turnOff(a, 0), 0, 0.20) * (1 + 0.5 * bump(t, 0.02, 0.12));                                     // (the crest)
		for (const s of [-1, 1]) { k += 0.050 * bump(turnOff(a, s * 1.12 + (t - 0.5) * 0.7 * s), 0, 0.22) + 0.040 * bump(turnOff(a, s * 1.95 - (t - 0.5) * 0.5 * s), 0, 0.20); k -= 0.050 * bump(turnOff(a, s * 1.52 + (t - 0.5) * 0.2 * s), 0, 0.17) + 0.05 * bump(turnOff(a, s * 2.55), 0, 0.14); }   // (two cords down each side, hollow between them)
		k += 0.035 * bump(turnOff(a, Math.PI), 0, 0.30) * (0.55 + 0.45 * Math.cos(t * Math.PI * 2 * 6));                 // (the rings of its windpipe)
		return k;
	};
	const lit = (t, a) => 1 - 0.75 * Math.max(...[-1, 1].map(s => Math.max(bump(turnOff(a, s * 1.52 + (t - 0.5) * 0.2 * s), 0, 0.13) * (0.4 + 0.6 * bump(t, 0.5, 0.36)), 0.9 * bump(turnOff(a, s * 2.55), 0, 0.10)))) - 0.35 * bump(turnOff(a, Math.PI), 0, 0.3) * (0.5 - 0.5 * Math.cos(t * Math.PI * 2 * 6));
	return shaft(NECK, 13, 22, r, { from: -0.10, to: 1.10, lit });
}

// ---------------------------------------------------------------- its head: origin where the neck holds it, its nose along -Z
const LIP = t => { const u = 1 - t, a = [0, -0.265, -1.92], b = [0.215, -0.275, -1.90], c = [0.205, -0.20, -0.98]; return [0, 1, 2].map(k => u * u * a[k] + 2 * u * t * b[k] + t * t * c[k]); };
function teeth(line, n, size, up) {   // long and flat, with gaps
	const out = []; for (let i = 0; i < n; i++) {
		const t = (i + 0.5) / n * 0.97, p = line(t), q = line(t + 0.02), way = V.norm([q[0] - p[0], 0, q[2] - p[2]]), front = t < 0.42, w = (front ? 0.056 : 0.048) * size, l = (front ? 0.215 : 0.135 - (t - 0.42) * 0.10) * size, lean = ((i * 7) % 5 - 2) * 0.012;
		const pts = [[0, -0.06, 0], [0, l * 0.35, 0], [0, l * 0.86, 0], [0, l, 0]].map((d, k) => V.add(p, [way[0] * lean * k + (front ? 0 : 0.0), -up * d[1], (front ? -0.030 * k * size : 0) + way[2] * lean * k]));
		out.push(...both(tag(tube(pts, [w * 0.86, w, w * 1.02, w * 0.62], 7, BONE, { flat: 0.62, up: V.cross(way, [0, 1, 0]), ao: 1 }), TOOTH)));
	} return out;
}
function head() {
	const s = [
		muscle([0, 0.02, 0.06], [0, 0.10, -0.34], [0, 0.08, -0.86], 0.20, 0.265, 0.185, MEAT, { k: 0.10, tendon: 0 }),
		muscle([0, 0.05, -0.76], [0, 0.03, -1.26], [0, -0.09, -1.76], 0.185, 0.125, 0.125, MEAT, { k: 0.08, tendon: 0 }),       // (the long bone of its nose)
		muscle([0.07, -0.10, -0.72], [0.07, -0.13, -1.25], [0.07, -0.18, -1.74], 0.19, 0.13, 0.135, MEAT, { k: 0.08, tendon: 0 }),
		muscle([0.08, 0.18, -0.30], [0.235, 0.185, -0.52], [0.235, 0.09, -0.78], 0.06, 0.085, 0.055, MEAT, { k: 0.045 }),        // (the ridge over its eye)
		muscle([0.18, -0.02, -0.28], [0.285, -0.06, -0.54], [0.195, -0.065, -1.10], 0.075, 0.075, 0.035, MEAT, { k: 0.040 }),     // (its cheek bone, a long sharp edge)
		muscle([0.13, 0.00, -1.70], [0.155, -0.04, -1.80], [0.10, -0.13, -1.89], 0.055, 0.070, 0.060, MEAT, { k: 0.035 }),        // (its nostrils, wide open)
		muscle(V.add(LIP(0), [0, 0.045, 0.03]), V.add(LIP(0.5), [0.0, 0.050, 0.03]), V.add(LIP(1), [-0.01, 0.045, 0.02]), 0.062, 0.058, 0.042, MEAT, { k: 0.028, tendon: 0 }),   // (its lip, rolled up off the teeth)
		muscle(V.add(LIP(0.35), [-0.01, 0.13, 0.05]), V.add(LIP(0.6), [0.01, 0.12, 0.05]), V.add(LIP(0.9), [0.0, 0.10, 0.02]), 0.026, 0.030, 0.020, MEAT, { k: 0.02 }),
		hole([0.17, 0.055, -0.60], [0.40, 0.050, -0.66], 0.120, 0.150, 0.03),
		hole([0.120, -0.045, -1.80], [0.205, -0.045, -1.90], 0.040, 0.052, 0.02),
		Object.assign(muscle([0.30, -0.16, -0.72], [0.285, -0.12, -1.10], [0.25, -0.09, -1.45], 0.06, 0.09, 0.03, MEAT), { cut: true, k: 0.07 }),   // (its cheeks have fallen in)
	];
	const m = [skin(s, 0.060, { mirror: true, id: COAT })];
	paint(m[0], p => p[2] < -1.50 + p[1] * 0.4 || (p[1] < -0.165 && p[2] < -0.95) ? HIDE : undefined);
	m.push(tag(tube(Array.from({ length: 13 }, (_, i) => { const t = -1 + i / 6, p = LIP(Math.abs(t)); return [Math.sign(t) * p[0] * 0.90, p[1] + 0.005, p[2] + 0.055]; }), Array(13).fill(0.052), 6, MEAT, { up: [0, 1, 0], ao: 0.85 }), FLESH));   // (its gums)
	m.push(...teeth(t => V.add(LIP(t), [-0.012, -0.030, 0.050]), 9, 1.0, 1));
	m.push(...both(eye([0.226, 0.055, -0.615], [0.066, 0.092, 0.104], EYE, { n: 12, m: 8 })), ...both(eye([0.284, 0.050, -0.625], [0.014, 0.024, 0.058], PUPIL, { n: 8, m: 6 })));
	return join(m);
}
function jaw() {   // origin: its hinge, under the ear
	const line = t => { const p = LIP(t); return [p[0] * 0.90, -0.20 + (1 - t) * 0.0 + 0.02 * t, p[2] + 0.36]; };
	const s = [
		muscle([0.16, 0.02, 0.02], [0.20, -0.22, -0.04], [0.12, -0.33, -0.34], 0.10, 0.185, 0.09, MEAT, { k: 0.06 }),            // (its jowl: a round plate)
		muscle([0.12, -0.30, -0.22], [0.115, -0.30, -0.85], [0.055, -0.285, -1.42], 0.10, 0.070, 0.075, MEAT, { k: 0.05, tendon: 0 }),
		muscle([0.0, -0.31, -1.05], null, [0, -0.29, -1.48], 0.075, 0.08, 0.085, MEAT, { k: 0.05, tendon: 0 }), ball([0, -0.37, -1.42], 0.075, MEAT, { k: 0.05 }),
		muscle(V.add(line(0), [0, -0.055, 0.035]), V.add(line(0.5), [0.005, -0.055, 0.03]), V.add(line(1), [0, -0.05, 0.0]), 0.058, 0.052, 0.034, MEAT, { k: 0.03, tendon: 0 }),
	];
	const m = [skin(s, 0.078, { mirror: true, id: COAT })]; paint(m[0], p => p[2] < -0.72 ? HIDE : undefined);
	m.push(tag(tube(Array.from({ length: 13 }, (_, i) => { const t = -1 + i / 6, p = line(Math.abs(t)); return [Math.sign(t) * p[0] * 0.90, p[1] - 0.02, p[2] + 0.05]; }), Array(13).fill(0.046), 6, MEAT, { up: [0, 1, 0], ao: 0.85 }), FLESH), ...teeth(t => V.add(line(t), [-0.010, 0.0, 0.045]), 8, 0.88, -1));
	return join(m);
}
function ear() {   // origin: its root; it stands up along Y, its opening forward
	const pts = [], rad = []; for (let i = 0; i <= 7; i++) { const t = i / 7; pts.push([0.05 * t * t, 0.60 * t, 0.05 * Math.sin(t * 2.6)]); rad.push(0.012 + 0.090 * Math.pow(Math.sin(Math.PI * (0.18 + 0.82 * t)), 0.9)); }
	const m = tag(tube(pts, rad, 10, MEAT, { flat: 0.42, up: [0, 0, 1], ao: 0.95 }), COAT);
	m.C = m.C.map((c, i) => [0, m.N[i][2] < -0.35 && m.P[i][1] > 0.06 && m.P[i][1] < 0.5 ? 0.12 : 1, 0, COAT / 10]); return m;
}

// ---------------------------------------------------------------- its legs: each bone hangs from its joint; -Z is the side its shin bone is on
function haunch(hind) {   // the first bone, with what is left of its muscle
	const k = hind ? 1.18 : 1, s = [
		ball([0, 0, 0], 0.30 * k, MEAT, { k: 0.10 }), muscle([0, 0.0, 0], [0.03, -0.75, 0], [0, -LEG.a, 0], 0.27 * k, 0.215 * k, 0.135, MEAT, { k: 0.07, tendon: 0 }),
		muscle([0.05, 0.05, -0.15 * k], [0.10, -0.70, -0.23 * k], [0, -1.75, -0.08], 0.13 * k, 0.17 * k, 0.05, MEAT, { k: 0.05 }), muscle([0, 0.02, 0.17 * k], [0.03, -0.62, 0.28 * k], [0, -1.60, 0.09], 0.15 * k, 0.18 * k, 0.045, MEAT, { k: 0.05 }),
		muscle([0.14 * k, -0.04, 0], [0.22 * k, -0.58, 0.03], [0.05, -1.45, 0.02], 0.09 * k, 0.13 * k, 0.04, MEAT, { k: 0.045 }),
		muscle([0, -1.62, 0], null, [0, -LEG.a, 0], 0.115, 0.13, 0.17, MEAT, { k: 0.05, tendon: 0 }),
	];
	return join([skin(s, 0.095, { id: COAT })]);
}
// One of the thin bones: a knob of a knee at its top, a hard shin edge in front, two cords standing off behind it. `pale` = how far down its hide has gone grey.
function bone(long, r0, r1, knob, pale) {
	const cord = 0.42, back = [Math.PI - cord, Math.PI + cord];
	const r = (t, a) => {
		const y = t * long, mid = mix(r0, r1, t), top = bump(y, 0.0, 0.20), end = bump(y, long, 0.17), gone = 1 - Math.max(top, end);
		let k = mid * (1 + 0.10 * Math.cos(2 * a)) + knob * 0.24 * top + knob * 0.22 * end;
		k += 0.040 * bump(turnOff(a, 0), 0, 0.30) * gone;                                                                  // (the shin)
		k += knob * 0.62 * bump(turnOff(a, 0), 0, 0.55) * bump(y, 0.02, 0.17) + knob * 0.44 * bump(turnOff(a, Math.PI), 0, 0.42) * bump(y, -0.03, 0.11);   // (its knee cap; and one behind too)
		for (const s of [-1, 1]) k += knob * 0.50 * bump(turnOff(a, s * 1.40), 0, 0.42) * bump(y, 0.06, 0.12) - knob * 0.12 * bump(turnOff(a, s * 0.72), 0, 0.20) * bump(y, 0.02, 0.14);
		for (const c of back) k += (0.045 * Math.sin(Math.PI * clamp(t * 1.15 - 0.05, 0, 1)) + 0.012) * bump(turnOff(a, c), 0, 0.23);
		for (const s of [-1, 1]) k -= 0.032 * bump(turnOff(a, s * 1.85), 0, 0.26) * gone;
		return k;
	};
	const lit = (t, a) => { const y = t * long, gone = clamp(1 - 1.2 * Math.max(bump(y, 0, 0.17), bump(y, long, 0.12)), 0, 1); return 1 - 0.80 * gone * Math.max(bump(turnOff(a, 1.88), 0, 0.17), bump(turnOff(a, -1.88), 0, 0.17), 0.8 * bump(turnOff(a, Math.PI), 0, 0.12)) - 0.60 * bump(y, 0.25, 0.045) * (0.4 + 0.6 * bump(turnOff(a, 0), 0, 1.0)) - 0.55 * bump(y, 0.02, 0.13) * Math.max(bump(turnOff(a, 0.72), 0, 0.13), bump(turnOff(a, -0.72), 0, 0.13), bump(turnOff(a, 2.2), 0, 0.13), bump(turnOff(a, -2.2), 0, 0.13)); };
	const id = (t, a) => t * long < 0.20 + 0.05 * Math.cos(a * 3) || t * long > long - 0.10 || (pale > 0 && t > 1 - pale + 0.05 * Math.sin(a * 5) + 0.03 * Math.cos(a * 9)) ? HIDE : COAT;
	const ys = [-0.24, -0.15, -0.06, 0.04, 0.13, 0.23, 0.36], down = 5, all = [...ys]; for (let i = 1; i <= down; i++) all.push(mix(0.36, long - 0.34, i / down)); all.push(long - 0.18, long - 0.02, long + 0.12);
	return shaftAt(long, all.map(y => y / long), 16, (t, a) => r(t, a) * (t * long < 0 ? Math.sqrt(Math.max(1 - (t * long / 0.26) ** 2, 0.03)) : t > 1 ? Math.sqrt(Math.max(1 - ((t - 1) * long / 0.14) ** 2, 0.03)) : 1), { lit, id });
}
// (a shaft with its rings where you say: close together at the knees)
function shaftAt(long, ts, sides, r, o) {
	const at = t => { const k = clamp(t, 0, 1) * (ts.length - 1), i = Math.min(Math.floor(k), ts.length - 2); return mix(ts[i], ts[i + 1], k - i); };
	const m = shaft(1, ts.length - 1, sides, (u, a) => r(at(u), a), { lit: (u, a) => o.lit(at(u), a), id: (u, a) => o.id(at(u), a) });
	m.P = m.P.map((p, i) => [p[0], -long * at(Math.floor(i / (sides + 1)) / (ts.length - 1)), p[2]]);
	for (let i = 0; i < ts.length; i++) for (let s = 0; s <= sides; s++) {   // (its normals, now that its rings have moved)
		const q = (j, k) => m.P[clamp(j, 0, ts.length - 1) * (sides + 1) + (k + sides) % sides], u = V.sub(q(i, s + 1), q(i, s - 1)), v = V.sub(q(i + 1, s), q(i - 1, s)); m.N[i * (sides + 1) + s] = V.norm(V.cross(u, v));
	}
	return m;
}
function hoof() {   // origin: the fetlock; it stands SOLE over the floor; two big claws, split to the top
	const claw = [
		muscle([0.09, -0.30, 0.06], [0.19, -0.48, -0.04], [0.24, -0.72, -0.10], 0.115, 0.165, 0.215, BONE, { k: 0.05, tendon: 0 }),
		muscle([0.20, -0.52, -0.10], [0.255, -0.68, -0.40], [0.17, -0.80, -0.78], 0.16, 0.165, 0.045, BONE, { k: 0.06, tendon: 0 }),
		muscle([0.17, -0.52, 0.08], null, [0.23, -0.76, 0.18], 0.14, 0.17, 0.16, BONE, { k: 0.05, tendon: 0 }),
		Object.assign(muscle([0, -0.36, -0.98], null, [0, -0.90, -0.34], 0.05, 0.07, 0.045, BONE), { cut: true, k: 0.02 }),
		Object.assign(muscle([0, -0.36, -0.24], null, [0, -0.90, 0.40], 0.03, 0.04, 0.05, BONE), { cut: true, k: 0.02 }),
	];
	const c = skin(claw, 0.108, { mirror: true, id: HOOF });
	c.P.forEach((p, i) => { if (p[1] < -SOLE) { p[1] = -SOLE; c.N[i] = V.norm([c.N[i][0], -1, c.N[i][2]]); } });
	const s = [ball([0, 0, 0], 0.175, MEAT, { k: 0.05 }), muscle([0, 0, 0], [0, -0.18, -0.02], [0, -0.40, 0.0], 0.15, 0.125, 0.19, MEAT, { k: 0.05, tendon: 0 }), muscle([0.05, 0.02, 0.10], null, [0.10, -0.16, 0.19], 0.07, 0.08, 0.05, MEAT, { k: 0.04 })];
	const m = [c, skin(s, 0.10, { mirror: true, id: HIDE }), ...both(tag(spike([0.10, -0.10, 0.17], V.norm([0.25, -0.75, 0.6]), 0.24, 0.05, [0, -0.02, 0], 6, { n: 3, root: 0 }), HOOF))];
	for (const [a, l, w] of [[0.5, 0.50, 0.05], [1.05, 0.62, 0.06], [1.6, 0.56, 0.055], [2.15, 0.66, 0.06], [2.7, 0.60, 0.055]]) for (const k of [-1, 1]) {   // (wet hair over it, front to back)
		const d = [Math.sin(a) * k, 0, -Math.cos(a)], p = [d[0] * 0.13, 0.05, d[2] * 0.13]; m.push(tag(tube([p, V.add(p, [d[0] * 0.10, -l * 0.35, d[2] * 0.10]), V.add(p, [d[0] * 0.17, -l * 0.72, d[2] * 0.17]), V.add(p, [d[0] * 0.17 + 0.03 * k, -l, d[2] * 0.19])], [w * 0.8, w, w * 0.62, 0.004], 5, MEAT, { flat: 0.55, up: d, ao: 0.95 }), HAIR));
	}
	return join(m);
}

// ---------------------------------------------------------------- its hair: a wet lock, one metre of it. Every strand starts and ends in a point, past the
// ends of its piece: laid one over the other along a string, no joint shows.
function lock(tips) {
	const m = [], n = 4;
	for (const [x, z, w, top, end, wave] of tips ? [[-0.15, 0.02, 0.060, 0.26, 0.82, 0.05], [-0.07, -0.05, 0.072, 0.34, 1.22, -0.05], [0.02, 0.05, 0.075, 0.22, 1.02, 0.06], [0.09, -0.03, 0.068, 0.36, 1.34, 0.04], [0.16, 0.03, 0.056, 0.20, 0.72, -0.04]]
		: [[-0.18, 0.00, 0.062, 0.10, 1.12, 0.05], [-0.10, -0.06, 0.074, 0.20, 1.40, -0.05], [-0.01, 0.06, 0.080, 0.06, 1.26, 0.06], [0.07, -0.05, 0.074, 0.24, 1.46, 0.05], [0.14, 0.04, 0.066, 0.12, 1.18, -0.06], [0.20, -0.01, 0.052, 0.02, 1.32, -0.04]]) {
		const pts = [], rad = [], sides = tips ? 0.55 : 0.85;   // (wet: the strands come together toward its end)
		for (let i = 0; i <= n; i++) {
			const t = i / n, s = mix(1, sides, t);
			pts.push([x * s + Math.sin(t * Math.PI * 1.7) * wave, top - (top + end) * t, z * s + Math.sin(t * Math.PI * 1.3 + x * 9) * 0.03]);
			rad.push(i === n ? 0.004 : w * (i === 0 ? 0.25 : 1.08 - 0.55 * t * t));
		}
		m.push(tag(tube(pts, rad, 4, MEAT, { flat: 0.55, up: [0, 0, 1], ao: 0.95 }), HAIR));
	}
	return join(m);
}
// Where a leg has snapped: splinters of bone out of dark meat. Along -Y from the break.
function snap() {
	const m = [tag(tube([[0, 0.12, 0], [0, -0.02, 0], [0.01, -0.13, 0], [0, -0.20, 0.01]], [0.15, 0.20, 0.155, 0.02], 9, MEAT, { ao: 0.7 }), FLESH)];
	for (const [x, z, l, r, bx] of [[0.02, -0.03, 0.62, 0.062, 0.03], [-0.07, 0.03, 0.40, 0.045, -0.05], [0.07, 0.05, 0.34, 0.040, 0.06], [-0.01, 0.09, 0.27, 0.035, 0]]) m.push(tag(spike([x, -0.06, z], [0, -1, 0], l, r, [bx, 0, 0.02], 5, { n: 3, root: 0 }), TOOTH));
	for (let i = 0; i < 6; i++) { const a = i / 6 * Math.PI * 2 + 0.3, d = [Math.sin(a), 0, Math.cos(a)], l = 0.24 + (i * 5 % 4) * 0.07; m.push(tag(tube([V.mul(d, 0.13), V.add(V.mul(d, 0.20), [0, -l * 0.5, 0]), V.add(V.mul(d, 0.17), [0, -l, 0])], [0.05, 0.036, 0.003], 5, MEAT, { flat: 0.4, up: d, ao: 0.7 }), FLESH)); }
	return join(m);
}

exports.build = () => {
	const o = { chest: chest(), loin: loin(), hips: hips(), head: head(), jaw: jaw(), ear_r: ear(), ear_l: mirrored('ear_r'), snap: snap(), lock_a: lock(false), lock_b: lock(true) };
	for (let i = 0; i < 5; i++) o['neck_' + (i + 1)] = neck(i);
	for (const [k, m] of Object.entries({ fore: haunch(false), hind: haunch(true), b: bone(LEG.b, 0.125, 0.105, 0.26, 0), c: bone(LEG.c, 0.115, 0.098, 0.25, 0), d: bone(LEG.d, 0.108, 0.092, 0.25, 0.22), e: bone(LEG.e, 0.100, 0.092, 0.24, 0.62), hoof: hoof() })) { o[k + '_r'] = m; o[k + '_l'] = mirrored(k + '_r'); }
	return o;
};
const thin = long => ({ nicks: 3, rings: [[-0.34, 3, 0.12], [-long * 0.93, 3, 0.10]] });
exports.comic = {
	big: 0.28, texel: 0.0042,
	ink: { shut: 0.85, black: 0.52, nicks: 6, light: 0.02, mats: { [HAIR]: { shut: 0.6, folds: 1.6, under: 0, light: 0.10 }, [HOOF]: { shut: 0.5, light: 0.04 }, [TOOTH]: { shut: 0.4, folds: 1.0, under: 0, light: 0.10 }, [EYE]: { plain: true, light: 0.2 }, [PUPIL]: { plain: true }, [HIDE]: { shut: 0.7, light: 0.03 }, [FLESH]: { shut: 0.6 } } },
	pieces: { chest: { nicks: 10 }, head: { nicks: 4 }, hoof_r: { nicks: 3 }, lock_a: { nicks: 2, axis: 2 }, lock_b: { nicks: 2, axis: 2 }, fore_r: { ridge: 0, folds: 0.3, forms: 1.1 }, hind_r: { ridge: 0, folds: 0.3, forms: 1.1 }, snap: { nicks: 0 }, ear_r: { nicks: 0 }, b_r: thin(LEG.b), c_r: thin(LEG.c), d_r: thin(LEG.d), e_r: thin(LEG.e) },
	//        its dark places, its own colour, where it catches light, (how much it shines by itself)
	paints: [['110f16', '272331', '625683'], ['35303f', '6f6880', 'a49db0'], ['98949f', 'c6c3c8', 'f1efec'], ['6d5d44', 'b7a67f', 'e6dab6'], ['8d7d55', 'dccda0', 'f6edcc'], ['c9b24a', 'f0dd7c', 'fff6bf', 0.6], ['1a1408', '1a1408', '1a1408'], ['10060a', '260c15', '41202b']],
};
