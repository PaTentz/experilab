// The guests of the VOW's wedding: they sat down three hundred years ago and nobody told them it was over. Tallow, in what is left of
// their best clothes. Each sits with its seat at the origin and looks toward -Z; what's over its neck can turn (wax.gdshader, "watches").
const { V, MEAT, BONE, DARK, GUM, hole, skin, tube, join, rnd, bez } = require('./sculpt.js');
const { S } = require('./wedding.js');
const K = 1.25;   // (bigger than you)
const jit = a => (rnd() - 0.5) * 2 * a;

function guest(o) {
	const lean = o.lean || 0, back = o.back || 0, X = y => lean * y, Z = y => back * y, C = o.coat ?? DARK;
	const p = (x, y, z) => [(x + X(y)) * K, y * K, (z + Z(y)) * K], s = (a, m, b, r0, r1, r2, k, kk) => S(p(...a), m && p(...m), p(...b), r0 * K, r1 * K, r2 * K, k, { k: kk * K });
	const parts = [
		s([0, 0.06, 0.04], [0, 0.34, 0.09], [0, 0.60, 0.06], 0.165, 0.175 * (o.wide || 1), 0.15, C, 0.07),
		s([-0.20, 0.61, 0.05], null, [0.20, 0.61, 0.05], 0.082, 0.10, 0.082, C, 0.06),
		s([0, 0.62, 0.05], null, [0, 0.80, 0.02], 0.066, 0.058, 0.06, MEAT, 0.05),
	];
	for (const q of [1, -1]) {
		const hand = o.hands === 'apart' ? [q * 0.17, 0.14, -0.34] : [q * 0.05, 0.13, -0.30];
		parts.push(s([q * 0.235, 0.60, 0.05], [q * 0.30, 0.42, 0.06], [q * 0.27, 0.20, 0.0], 0.072, 0.066, 0.052, C, 0.04), s([q * 0.27, 0.20, 0.0], null, hand, 0.054, 0.048, 0.036, C, 0.035));
		parts.push(s(hand, null, V.add(hand, [-q * 0.04, -0.01, -0.08]), 0.036, 0.042, 0.022, MEAT, 0.02));
		parts.push(s([q * 0.09, 0.04, 0.02], null, [q * 0.12, 0.03, -0.42], 0.10, 0.10, 0.078, C, 0.05), s([q * 0.12, 0.03, -0.42], null, [q * 0.12, -0.30, -0.40], 0.076, 0.062, 0.05, C, 0.04));
	}
	// the head: wax over a skull, hollow eyes, the mouth hanging open
	const h = o.head || [0, 0], H = (x, y, z) => [x + h[0] * (y - 0.78), y + z * h[1] * 0.5, z - (y - 0.78) * h[1]];
	const f = (a, m, b, r0, r1, r2, k, kk) => s(H(...a), m && H(...m), H(...b), r0, r1, r2, k, kk);
	parts.push(f([0, 1.00, 0.03], [0, 1.02, -0.02], [0, 0.94, -0.05], 0.088, 0.102, 0.078, MEAT, 0.04), f([0, 0.90, -0.05], null, [0, 0.79, -0.075], 0.070, 0.062, 0.048, MEAT, 0.035),
		f([-0.055, 0.975, -0.105], null, [0.055, 0.975, -0.105], 0.020, 0.024, 0.020, MEAT, 0.02), f([0, 0.955, -0.12], null, [0, 0.905, -0.135], 0.013, 0.016, 0.014, MEAT, 0.012));
	const holes = [1, -1].map(q => hole(p(...H(q * 0.040, 0.940, -0.085)), p(...H(q * 0.044, 0.935, -0.19)), 0.026 * K, 0.029 * K, 0.012 * K));
	holes.push(hole(p(...H(0, 0.835, -0.07)), p(...H(0, 0.815, -0.20)), 0.030 * K, 0.034 * K, 0.014 * K));
	// what ran off them
	const drip = (x, z, y0, y1, r, k = MEAT) => parts.push(s([x * 0.9, y0, z * 0.9], [x, (y0 + y1) / 2, z], [x * 1.05, y1, z * 1.1], r, r * 0.8, r * 1.15, k, 0.03));
	for (const [x, z, y0, y1, r] of o.drips) drip(x, z, y0, y1, r);
	const out = [skin([...parts, ...holes], 0.050)];
	if (o.hat) {   // (he kept it on)
		const q = (x, y, z) => p(...H(x + (y - 1.05) * 0.18, y, z)), lathe = [[0.165, 1.045], [0.170, 1.060], [0.105, 1.072], [0.098, 1.16], [0.106, 1.285], [0.100, 1.30], [0.001, 1.295]];
		out.push(tube(lathe.map(([, y]) => q(0, y, 0.0)), lathe.map(([r]) => r * K), 14, DARK, { dark: 1, ao: 0.9 }));
	}
	if (o.veil) {   // (a mantilla of wax: it went over her face)
		for (let i = 0; i < 9; i++) { const a = (i / 8 - 0.5) * 4.4 + Math.PI, c = Math.sin(a), d = Math.cos(a); out.push(tube(bez(p(...H(c * 0.06, 1.10, 0.02 + d * 0.06)), p(...H(c * 0.135, 1.02, d * 0.13)), p(c * 0.21, 0.52 + jit(0.06), 0.04 + d * 0.16), 6), [0.03, 0.045, 0.05, 0.046, 0.042, 0.034, 0.012].map(x => x * K), 6, GUM, { ao: 0.85, tendon: 0.45, flat: 0.4 })); }
	}
	return join(out);
}
const D = (n, k = 1) => Array.from({ length: n }, (_, i) => { const a = i / n * 6.28 + jit(0.4), r = 0.10 + 0.05 * rnd(); return [Math.sin(a) * r, Math.cos(a) * r * 0.8 + 0.02, 0.98 - 0.1 * rnd(), 0.80 - 0.30 * rnd() * k, 0.018 + 0.014 * rnd()]; });
exports.build = () => ({
	a: guest({ back: 0.14, head: [0.05, 0.10], drips: D(6), hands: 'apart' }),
	b: guest({ back: -0.12, lean: 0.10, head: [0.25, -0.28], drips: D(7, 1.3), wide: 0.92, veil: true }),
	c: guest({ back: 0.05, lean: -0.13, head: [-0.30, -0.05], drips: D(5), hat: true, wide: 1.12, hands: 'apart' }),
});
