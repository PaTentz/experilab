// The Undertaker: a throat that comes up out of the floor. A column of the people it swallowed, five
// petals full of ribs for a mouth, and the last one it ate sitting in it. The floor is y = 0.
const { V, MEAT, BONE, DARK, GUM, muscle, ball, hole, fan, skin, tube, spike, bez, tatter, both, join, rnd } = require('./sculpt.js');
const { turn, place, face, upperArm, foreArm, openHand } = require('./people.js');

const TOP = 2.15;
const round = (a, r, y) => [Math.sin(a) * r, y, Math.cos(a) * r];
function column() {
	const s = [muscle([0, -0.4, 0], [0, 1.0, 0], [0, TOP, 0], 0.62, 0.50, 0.46, DARK, { k: 0.05 })], parts = [];
	for (let i = 0; i < 11; i++) {   // (its muscles wind up round it)
		const a = i / 11 * Math.PI * 2, t = 0.55;
		s.push(muscle(round(a, 0.64, -0.4), round(a + t * 0.5, 0.60, 0.8), round(a + t, 0.47, 1.9), 0.12, 0.15, 0.09, i % 4 === 0 ? GUM : MEAT, { out: round(a + t * 0.5, 1, 0) }));
	}
	for (let i = 0; i < 9; i++) { const a = (i + 0.5) / 9 * Math.PI * 2; s.push(muscle(round(a, 0.46, 1.70), round(a + 0.1, 0.60, 1.95), round(a + 0.2, 0.50, TOP + 0.08), 0.07, 0.11, 0.08, MEAT, { out: round(a, 1, 0) })); }   // (lips under the petals)
	s.push(hole([0, TOP - 0.15, 0], [0, TOP + 0.5, 0], 0.26, 0.34, 0.05));
	parts.push(skin(s, 0.056));
	for (let i = 0; i < 4; i++) { const y = 0.35 + i * 0.38, r = 0.735 - i * 0.04; for (let k = 0; k < 2; k++) { const a = i * 0.8 + k * Math.PI; parts.push(tube([0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.1, 2.4].map(t => round(a + t, r + 0.035 * Math.sin(t * 1.3), y - t * 0.10)), [0.018, 0.028, 0.034, 0.036, 0.036, 0.034, 0.03, 0.024, 0.012], 7, BONE, { ao: 0.8 })); } }
	// who it ate: faces pressed out of it, arms that still reach
	for (const [a, y, tilt, open] of [[2.7, 1.25, 0.3, 1], [-0.5, 0.75, -0.4, 0.7], [4.4, 1.60, 0.15, 0.9]]) { const p = round(a, 0.56 - y * 0.05, y); parts.push(place(place(face({ open, hair: 5, cell: 0.021 }), [0, 0, 0], [-0.1, 0, tilt], 1.75), p, [0, a + Math.PI, 0])); }
	const limb = (a, y, up, side, bend) => {
		const base = round(a, 0.50, y), way = (p, yaw) => [Math.PI / 2 + p, yaw, 0];   // (-Y turned out along the radius, `p` up)
		const dir = r => turn(r)([0, -1, 0]);
		const r1 = way(up, a + side + Math.PI), e = V.add(base, V.mul(dir(r1), 0.50)), r2 = way(up + bend, a + side * 0.2 + Math.PI), w = V.add(e, V.mul(dir(r2), 0.48));
		parts.push(place(upperArm(0.50, 1.5, 0.036), base, r1), place(foreArm(0.48, 1.5, 0.032), e, r2), place(openHand(1.7, 0.5, 0.09, 0.027), w, r2));
	};
	limb(0.4, 1.35, 0.1, 0.5, 0.9); limb(1.7, 0.85, -0.2, -0.5, 1.0); limb(3.4, 1.55, 0.2, 0.4, 0.8); limb(4.0, 0.55, 0.0, -0.4, 1.1); limb(5.5, 1.10, 0.1, 0.6, 0.8);
	for (let i = 0; i < 12; i++) { const a = rnd() * 6.28; parts.push(tatter(round(a, 0.6, 0.7 + rnd() * 1.2), 0.4 + rnd() * 0.5, 0.05, round(a, 0.06, 0))); }
	return join(parts);
}
// One petal, hinged at the origin, standing up; its inside looks along -Z.
function petal() {
	const L = 1.50, s = [], parts = [];
	const at = (t, x, z = 0) => [x * Math.sin(Math.PI * (0.20 + 0.72 * t)) * 1.0, t * L, 0.16 * Math.sin(t * Math.PI) - 0.14 * t * t + z];
	for (const x of [-0.26, -0.09, 0.09, 0.26]) s.push(muscle(at(-0.06, x * 0.9, 0.04), at(0.5, x * 1.15, 0.05), at(0.97, x * 0.4, 0.02), 0.085, 0.10, 0.045, MEAT, { out: [0, 0, 1] }));
	for (const x of [-0.17, 0, 0.17]) s.push(muscle(at(0.0, x, -0.05), at(0.5, x * 1.1, -0.07), at(0.93, x * 0.4, -0.04), 0.07, 0.085, 0.04, GUM, { tendon: 0.2, out: [0, 0, -1] }));
	parts.push(skin(s, 0.040, false));
	for (let i = 0; i < 8; i++) {   // (ribs for teeth, down both edges and bent in)
		const t = 0.16 + i * 0.103, l = 0.34 + 0.16 * Math.sin(t * Math.PI);
		for (const q of [1, -1]) { const b = at(t, q * 0.30, 0.0); parts.push(tube(bez(b, V.add(b, [q * 0.16, 0.05, -l * 0.35]), V.add(b, [q * -0.02, 0.12, -l]), 7), [0.034, 0.034, 0.032, 0.029, 0.025, 0.019, 0.012, 0.003], 7, BONE, { ao: 0.9 })); }
	}
	for (const x of [-0.10, 0, 0.10]) parts.push(spike(at(0.95, x, 0), V.norm([x * 2, 1, -0.5]), x ? 0.22 : 0.36, 0.04, [0, 0, -0.10], 7, { n: 4 }));
	for (let i = 0; i < 12; i++) { const t = 0.15 + rnd() * 0.7, b = at(t, (rnd() - 0.5) * 0.34, -0.13); parts.push(spike(b, V.norm([0, -0.4, -1]), 0.07 + rnd() * 0.06, 0.016, [0, -0.02, 0], 5, { n: 2 })); }
	return join(parts);
}
// The one in its mouth: a person from the waist up, its arms out to you. Looks along -Z.
function eaten() {
	const s = [
		muscle([0, -0.35, 0], [0, 0.05, 0.02], [0, 0.42, 0.02], 0.20, 0.21, 0.20, DARK, { k: 0.04 }),
		...fan(3, [0.02, 0.46, -0.16], [0.02, 0.30, -0.18], [0.26, 0.50, -0.02], [0.24, 0.34, -0.05], [0, 0, -0.05], 0.035, 0.07, 0.045),
		muscle([0.06, -0.40, -0.12], null, [0.05, 0.24, -0.16], 0.07, 0.065, 0.05), muscle([0.16, -0.40, 0], null, [0.19, 0.30, 0], 0.08, 0.085, 0.06),
		ball([0.29, 0.46, 0], 0.095), muscle([0.03, 0.46, 0.08], null, [0.26, 0.50, 0.03], 0.08, 0.08, 0.06),
		muscle([0.03, 0.46, 0.03], null, [0.025, 0.74, -0.03], 0.07, 0.06, 0.06),
	];
	const parts = [skin(s, 0.030, true)];
	for (let i = 0; i < 5; i++) { const y = 0.30 - i * 0.075; parts.push(...both(tube(bez([0.02, y - 0.02, -0.19], [0.28, y, -0.16], [0.16, y + 0.05, 0.16], 7), Array(8).fill(0.013), 6, BONE, { ao: 0.8 }))); }
	const dir = r => turn(r)([0, -1, 0]);
	for (const q of [1, -1]) { const b = [0.31 * q, 0.46, 0], r1 = [-0.75, q * -0.5, 0], e = V.add(b, V.mul(dir(r1), 0.42)), r2 = [q > 0 ? -1.75 : -1.45, q * 0.25, 0], w = V.add(e, V.mul(dir(r2), 0.42)); parts.push(place(upperArm(0.42, 1.25, 0.030), b, r1), place(foreArm(0.42, 1.25, 0.028), e, r2), place(openHand(1.45, 0.5, 0.06, 0.023), w, r2)); }
	for (let i = 0; i < 8; i++) parts.push(tatter([(rnd() - 0.5) * 0.4, 0.1 - rnd() * 0.3, (rnd() - 0.5) * 0.4], 0.4, 0.04, [0, 0, 0]));
	return join(parts);
}
// The lump it makes under the floor: the floor broken into slabs and pushed up, earth between them.
function slab(w, d, h) {   // (a broken plate lying flat, its edges torn, `h` thick)
	const n = 5 + Math.floor(rnd() * 3), P = [], N = [], UV = [], C = [], idx = [], rim = [];
	for (let i = 0; i < n; i++) { const a = i / n * 6.283 + rnd() * 0.5, r = 0.72 + rnd() * 0.4; rim.push([Math.sin(a) * w * r, Math.cos(a) * d * r]); }
	const tri = (a, c, b) => { const u = V.add(b, V.mul(a, -1)), v = V.add(c, V.mul(a, -1)), m = V.norm([u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]); for (const q of [a, c, b]) { idx.push(P.length); P.push(q); N.push(m); UV.push([q[0], q[2]]); C.push([0, 0.9, 0, 0]); } };
	for (let i = 0; i < n; i++) { const [x, z] = rim[i], [x2, z2] = rim[(i + 1) % n], k = 0.86; tri([0, h, 0], [x2 * k, h, z2 * k], [x * k, h, z * k]); tri([x * k, h, z * k], [x2 * k, h, z2 * k], [x2, 0, z2]); tri([x * k, h, z * k], [x2, 0, z2], [x, 0, z]); tri([0, -h, 0], [x, 0, z], [x2, 0, z2]); }
	return { P, N, UV, C, idx };
}
function mound() {
	const parts = [skin([muscle([0, -0.14, 0.42], null, [0, -0.08, -0.30], 0.32, 0.42, 0.36, MEAT, { k: 0.12 })], 0.07)];
	for (const [n, r, y, lean, w] of [[14, 0.98, 0.02, 0.28, 0.21], [11, 0.70, 0.14, 0.62, 0.21], [8, 0.42, 0.27, 0.72, 0.19], [4, 0.16, 0.38, 0.45, 0.16]]) for (let i = 0; i < n; i++) {
		const a = i / n * 6.283 + rnd() * 0.5, q = r * (0.88 + rnd() * 0.24);
		parts.push(place(slab(w * (0.8 + rnd() * 0.5), w * (0.8 + rnd() * 0.5), 0.045), round(a, q, y + (rnd() - 0.5) * 0.06), [lean + (rnd() - 0.5) * 0.5, a, (rnd() - 0.5) * 0.4]));
	}
	return join(parts);
}
function fingers() {   // (hands that stick out of it as it goes)
	const parts = [];
	for (const [x, z, t, l] of [[0.02, -0.30, 0.2, 1.5], [-0.34, 0.05, -0.5, 1.25], [0.36, 0.20, 0.6, 1.3]]) parts.push(place(openHand(l, 0.5, 0.08, 0.024), [x, 0.22, z], [Math.PI - 0.35, t, 0]), place(foreArm(0.4, l * 0.85, 0.032), [x, -0.16, z + 0.10], [Math.PI - 0.25, t, 0]));
	for (let i = 0; i < 5; i++) parts.push(spike([0, 0.26 - i * 0.035, -0.12 + i * 0.17], V.norm([0, 1, 0.5]), 0.26 - i * 0.03, 0.035, [0, 0, 0.05], 6, { n: 3 }));
	return join(parts);
}
exports.build = () => {
	const f = place(face({ open: 1, long: 1.15, hair: 9, eyes: false, cell: 0.016 }), [0, 0, 0], [0, 0, 0], 1.55);
	const { ballMesh } = require('./people.js');
	return { column: column(), petal: petal(), eaten: eaten(), head: f, eyes: join(both(place(ballMesh([0.046, 0.026, -0.108], 0.0165), [0, 0, 0], [0, 0, 0], 1.55))), mound: mound(), fingers: fingers() };
};
