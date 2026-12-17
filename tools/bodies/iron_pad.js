// A jump pad of iron: six plates hinged on a ring, beaten up from below by what's under them.
//   node tools/bodies/sculpt.js iron_pad <folder>, then save_meshes.gd (as sculpt.js says).
// 1 m across its radius. A plate's hinge is its origin (along X), its tip points to +Z: turned round X it flies open.
const { V, spike, tube, join } = require('./sculpt.js');
const { noise, solid, paint } = require('./solid.js');
const APO = 0.80, len3 = (x, y, z) => Math.hypot(x, y, z), IRON = c => [0.6, c[1], 0, 0];
const hex = (x, z) => { let d = -9; for (let i = 0; i < 6; i++) { const a = i / 6 * Math.PI * 2; d = Math.max(d, x * Math.sin(a) + z * Math.cos(a)); } return d; };
function rim() {
	const f = p => {
		const r = Math.hypot(p[0], p[2]), a = Math.atan2(p[2], p[0]), bite = Math.max(0, noise(Math.cos(a) * 3 + 5, Math.sin(a) * 3 + 5, 2) - 0.60) * 0.16;
		let d = Math.max(r - 1.05 + bite + Math.max(0, p[1] - 0.05) * 0.5, APO + 0.015 - hex(p[0], p[2]), p[1] - 0.085, -0.04 - p[1]);
		for (let i = 0; i < 6; i++) { const b = (i + 0.5) / 6 * Math.PI * 2; d = Math.min(d, Math.max(len3(p[0] - Math.sin(b) * 0.965, (p[1] - 0.085) * 1.2, p[2] - Math.cos(b) * 0.965) - 0.045, 0.02 - p[1])); }
		return d;
	};
	const parts = [solid(f, [-1.1, -0.05, -1.1], [1.1, 0.14, 1.1], 0.024)];
	for (let i = 0; i < 9; i++) {   // claws that hold it down in the floor
		const a = (i + 0.35 * Math.sin(i * 5)) / 9 * Math.PI * 2, d = [Math.sin(a), 0, Math.cos(a)], p = (r, y) => V.add(V.mul(d, r), [0, y, 0]), l = 1.20 + 0.07 * Math.sin(i * 3.3);
		parts.push(paint(tube([p(0.96, 0.05), p(0.98, 0.075), p(1.07, 0.11), p(l - 0.05, 0.085), p(l, 0.02), p(l + 0.015, -0.05)], [0.01, 0.055, 0.052, 0.040, 0.026, 0.006], 7, 1, {}), IRON));
	}
	return join(parts);
}
function plate(k) {   // each bent its own way
	const R = n => noise(k * 7.3 + n * 3.1, n * 1.7, 0.5), up = 0.10 + 0.12 * R(1), lean = (R(2) - 0.5) * 0.10;
	const dents = [[(R(3) - 0.5) * 0.4, 0.22 + 0.15 * R(4), 0.05, 0.10], [(R(5) - 0.5) * 0.2, 0.42 + 0.1 * R(6), 0.045, 0.08]];
	const mid = (x, z) => { const t = Math.max(z, 0) / 0.78; let y = 0.052 + up * Math.pow(t, 2.4) + lean * x * t; for (const [dx, dz, h, r] of dents) y += h * Math.exp(-((x - dx) ** 2 + (z - dz) ** 2) / (r * r)); return y; };
	const wide = z => Math.tan(Math.PI / 6) * (APO - z) - 0.014, strap = 0.24 + 0.06 * R(7);
	const f = p => {
		const [x, y, z] = p, m = mid(x, z), rag = noise(x * 13, z * 13, k + 2) * 0.05;
		const side = (Math.abs(x) - wide(z)) * 0.866 + rag * 0.55 * Math.min(1, Math.max(0, z) * 3), tip = z - 0.70 + rag * 2.2 + 0.10 * R(8);
		let d = Math.max((Math.abs(y - m) - 0.017) * 0.85, side, tip, -0.005 - z);
		const bar = Math.max(Math.abs(y - m - 0.026) - 0.013, Math.abs(z - strap - x * 0.12) - 0.045, side + 0.03);
		d = Math.min(d, bar);
		for (const s of [-0.75, -0.25, 0.25, 0.75]) { const rx = s * (wide(strap) - 0.05), rz = strap + rx * 0.12; d = Math.min(d, len3(x - rx, (y - mid(rx, rz) - 0.036) * 1.3, z - rz) - 0.021); }
		const gaps = Math.abs(((x + 2) % 0.22) - 0.11) - 0.095;   // its hinge, in knuckles
		return Math.min(d, Math.max(Math.hypot(y - 0.055, z) - 0.036, Math.abs(x) - 0.40, gaps));
	};
	return solid(f, [-0.5, -0.02, -0.06], [0.5, 0.40, 0.76], 0.017);
}
exports.build = () => ({ rim: rim(), plate1: plate(1), plate2: plate(2), plate3: plate(3) });
