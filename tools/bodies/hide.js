// The Hide: Rawhide's empty skin, torn off in one piece. It lies flat in XZ, its head toward -Z, what was
// the inside of it down (-Y). A flat shape with ragged edges: hide.gdshader makes it wave, curl and drop.
const { V, BONE, spike, both, join, rnd } = require('./sculpt.js');
const { place, ballMesh } = require('./people.js');

const CELL = 0.036;
const seg = (p, a, b, r0, r1) => { const d = [b[0] - a[0], b[1] - a[1]], t = Math.min(Math.max(((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1] || 1), 0), 1); return Math.hypot(p[0] - a[0] - d[0] * t, p[1] - a[1] - d[1] * t) - (r0 + (r1 - r0) * t); };
const ell = (p, c, rx, rz) => { const x = (p[0] - c[0]) / rx, z = (p[1] - c[1]) / rz, k = Math.hypot(x, z); return (k - 1) * Math.min(rx, rz); };
const smin = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k / 4; };
const hash = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y); let f = x - i, g = y - j; f = f * f * (3 - 2 * f); g = g * g * (3 - 2 * g); return (hash(i, j) * (1 - f) + hash(i + 1, j) * f) * (1 - g) + (hash(i, j + 1) * (1 - f) + hash(i + 1, j + 1) * f) * g; };
const TEARS = [[0.42, 0.30, 0.10, 0.20], [-0.30, 0.62, 0.07, 0.17], [-0.62, -0.22, 0.15, 0.06], [0.16, 0.95, 0.05, 0.14], [-0.12, -0.12, 0.05, 0.11], [0.80, -0.42, 0.06, 0.10]];
// How far inside the skin a point is (metres, positive = skin).
function inside(x, z) {
	const p = [Math.abs(x), z];
	let d = ell(p, [0, 0.15], 0.60, 0.85);
	d = smin(d, seg(p, [0.30, -0.42], [1.05, -0.72], 0.26, 0.15), 0.25);   // (front legs, spread)
	d = smin(d, seg(p, [1.05, -0.72], [1.42, -1.08], 0.16, 0.16), 0.12);
	d = smin(d, seg(p, [0.26, 0.75], [0.78, 1.32], 0.24, 0.13), 0.25);   // (hind legs)
	d = smin(d, seg(p, [0.78, 1.32], [0.98, 1.82], 0.12, 0.07), 0.12);
	d = smin(d, seg(p, [0.45, -0.2], [0.55, 0.75], 0.30, 0.26), 0.35);   // (the sides of it, between the legs)
	d = smin(d, seg([x, z], [0, 1.0], [0.08, 2.0], 0.09, 0.02), 0.15);   // (its tail)
	d = smin(d, seg(p, [0, -0.5], [0, -0.95], 0.26, 0.20), 0.18);   // (neck and face)
	d = smin(d, ell(p, [0, -1.15], 0.29, 0.40), 0.10);
	for (let i = 0; i < 4; i++) d = Math.min(d, seg(p, [1.40 + i * 0.015, -1.05 + i * 0.05], [1.50 + i * 0.07, -1.32 + i * 0.12], 0.030, 0.008));   // (its toes)
	d += (noise(x * 5 + 9, z * 5) - 0.5) * 0.13 + (noise(x * 17, z * 17 + 4) - 0.5) * 0.06;
	const h = Math.max(-ell(p, [0.125, -1.20], 0.060, 0.085), -ell(p, [0, -0.93], 0.135, 0.125));   // (eyes; its mouth)
	d = Math.max(d, h);
	for (const [a, b, r, q] of TEARS) d = Math.max(d, -ell([x, z], [a + (noise(x * 12, z * 12) - 0.5) * 0.06, b], r, q));
	return -d;
}
// The face still has its shape: the skin stands off there.
const relief = (x, z) => { const f = Math.max(0, 1 - Math.hypot(x / 0.30, (z + 1.15) / 0.42)), brow = Math.max(0, 1 - Math.hypot((Math.abs(x) - 0.12) / 0.12, (z + 1.31) / 0.06)), snout = Math.max(0, 1 - Math.hypot(x / 0.11, (z + 1.06) / 0.14)); return Math.sqrt(f) * 0.17 + brow * 0.05 + snout * 0.09 + Math.max(0, 1 - Math.abs(x) / 0.10) * 0.035 * (z > -0.6 && z < 1.1 ? 1 : 0) + (noise(x * 6, z * 6) - 0.5) * 0.05; };
function sheet() {
	const X0 = -1.95, Z0 = -1.75, nx = Math.ceil(3.9 / CELL), nz = Math.ceil(4.0 / CELL), m = { P: [], N: [], UV: [], C: [], idx: [] }, id = new Map(), at = (i, j) => [X0 + i * CELL, Z0 + j * CELL], val = [];
	for (let j = 0; j <= nz; j++) for (let i = 0; i <= nx; i++) val.push(inside(...at(i, j)));
	const v = (i, j) => val[j * (nx + 1) + i];
	const vert = (i, j) => { const key = j * (nx + 1) + i; if (!id.has(key)) { const [x, z] = at(i, j), e = CELL; id.set(key, m.P.length); const gx = (relief(x + e, z) - relief(x - e, z)) / (2 * e), gz = (relief(x, z + e) - relief(x, z - e)) / (2 * e); m.P.push([x, relief(x, z), z]); m.N.push(V.norm([-gx, 1, -gz])); m.UV.push([x, z]); m.C.push([Math.min(Math.max(0.5 + v(i, j) * 4, 0), 1), noise(x * 3, z * 3), noise(x * 9 + 3, z * 9), 1]); } return id.get(key); };
	for (let j = 0; j < nz; j++) for (let i = 0; i < nx; i++) if (Math.max(v(i, j), v(i + 1, j), v(i, j + 1), v(i + 1, j + 1)) > 0) { const a = vert(i, j), b = vert(i + 1, j), c = vert(i + 1, j + 1), d = vert(i, j + 1); m.idx.push(...((i + j) % 2 ? [a, b, c, a, c, d] : [a, b, d, b, c, d])); }
	return m;
}
// What's left in it: its claws and a few teeth (they move with the skin: hide.gdshader).
function bits() {
	const parts = [];
	for (let i = 0; i < 4; i++) parts.push(...both(spike([1.43 + i * 0.07, 0.0, -1.19 + i * 0.10], V.norm([0.7 + i * 0.25, -0.3, -1 + i * 0.2]), 0.24, 0.026, [0, -0.06, 0], 6, { n: 4 })));
	for (let i = 0; i < 5; i++) parts.push(...both(spike([0.02 + i * 0.026, 0.10 - i * 0.006, -1.035 + i * i * 0.006], [0.05, -0.55, 1], 0.085 - i * 0.008, 0.013, [0, 0, 0], 5, { n: 2 })), ...both(spike([0.02 + i * 0.026, 0.09, -0.815 - i * i * 0.006], [0.05, -0.55, -1], 0.075 - i * 0.008, 0.012, [0, 0, 0], 5, { n: 2 })));
	return join(parts);
}
exports.build = () => ({ skin: sheet(), bits: bits(), eyes: join(both(place(ballMesh([0.125, -0.02, -1.20], 0.03), [0, 0, 0], [0, 0, 0], 1))) });
