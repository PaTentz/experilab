// A right hand hanging down from its wrist at [0, w, 0]: palm toward -X, thumb toward -Z. Four fingers of three bones each, and one thumb. Used by consultant.js and wild.js.
const { add, sub, mul, norm, cross, limb, ball, egg } = require('./carve.js');
// curl: how far each joint bends. open: hanging at rest. fist: closed round something that goes through it along Z, at FIST (times k).
const CURL = { open: [0.22, 0.42, 0.40], fist: [1.12, 1.62, 1.15] }, FIST = [-0.0215, -0.0865, 0];
function hand(A, w, how, o = {}) {
	const k = o.k ?? 1, knob = o.knob ?? 1, shapes = [], nails = [], rings = [], at = (x, y, z) => [x * k, w + y * k, z * k], fist = how === 'fist';
	const L = (a, m, b, r0, r1, r2, q) => shapes.push(limb(A, a, m, b, r0 * k, r1 * k, r2 * k, { k: q * k }));
	const Z = [-0.0365, -0.0122, 0.0120, 0.0345], LONG = [0.078, 0.088, 0.082, 0.064], THICK = [0.0122, 0.0126, 0.0120, 0.0106];
	for (let i = 0; i < 4; i++) L(at(0.001, 0.002, Z[i] * 0.52), at(0.006, -0.050, Z[i] * 0.92), at(0.004, -0.092, Z[i]), 0.0185, 0.0180, 0.0150, 0.016);   // the palm
	L(at(-0.003, -0.018, -0.022), null, at(-0.013, -0.052, -0.030), 0.0170, 0.0170, 0.0155, 0.014); L(at(-0.004, -0.030, 0.026), null, at(-0.006, -0.066, 0.030), 0.0145, 0.0145, 0.0130, 0.014);   L(at(-0.002, -0.030, -0.004), null, at(-0.002, -0.070, 0.002), 0.0165, 0.0165, 0.0150, 0.014);   // its two pads, and the middle between them
	for (let i = 0; i < 4; i++) {
		let p = at(0.006, -0.096 + 0.004 * Math.abs(i - 1), Z[i]), a = 0; const r = THICK[i], fan = fist ? 0 : (i - 1.4) * 0.055, long = LONG[i] * (fist ? 1.0 : 1);
		shapes.push(ball(A, add(p, mul([0.0030, 0.002, 0], k)), 0.0142 * k * (0.9 + 0.1 * knob), { k: 0.007 * k }));   // (knuckle)
		[0.47, 0.30, 0.25].forEach((share, j) => {
			a += CURL[how][j] * (fist ? 1 : 0.8 + 0.18 * i); const way = norm([-Math.sin(a), -Math.cos(a), fan]), q = add(p, mul(way, long * share * k)), r0 = r * (1 - 0.07 * j), r1 = r * (1 - 0.07 * (j + 1));
			L(p, null, q, r0, (r0 + r1) / 2 * 0.95, r1, 0.0022); if (knob > 1 && j < 2) shapes.push(ball(A, q, r1 * k * knob, { k: 0.004 * k }));
			const back = norm([Math.cos(a), -Math.sin(a), 0]);   // (the side its nail is on)
			if (j === 0 && (o.rings || []).includes(i)) rings.push([add(p, mul(way, long * share * k * 0.55)), way, r * k * 1.06]);
			if (j === 2) nails.push([add(add(p, mul(way, long * share * k * 0.80)), mul(back, r1 * k * 0.80)), a, r1 * k, way, back]);
			p = q;
		});
	}
	const T = fist ? [at(0.0, -0.020, -0.030), at(-0.026, -0.050, -0.0605), at(-0.0535, -0.0850, -0.0350)] : [at(-0.002, -0.018, -0.030), at(-0.012, -0.050, -0.0600), at(-0.022, -0.096, -0.0640)];
	L(T[0], T[1], T[2], 0.0165, 0.0142, 0.0112, 0.006); if (knob > 1) shapes.push(ball(A, T[1], 0.0142 * k * knob, { k: 0.004 * k }));
	const tw = norm(sub(T[2], T[1])), tb = norm(cross(tw, fist ? [0.3, 0.6, 0] : [1, 0, 0.2])), out = tb[2] < 0 ? tb : mul(tb, -1);
	nails.push([add(T[2], mul(out, 0.0092 * k)), null, 0.0112 * k, tw, out]);
	return { shapes, nails, rings, thumb: T };
}
module.exports = { hand, FIST };
