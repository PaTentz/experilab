// The park's hedges, a piece at a time: old, never clipped straight, on bare stems. A piece lies along X, its foot at 0; any piece fits on any other (new_park.gd sets them side by side
// where the game has its green boxes; what's solid stays the game's). high: the park's border, 2.4 long, 3.4 high, 1.2 thick; low: by the gate, 2.0 long, 0.9 high, 1.0 thick. Each as it is near, with a third of its leaves, and as one leafy mass.
const { add, sub, mul, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, limb, shape, skin, join } = require('./carve.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + 3.1, p[2] * f + 7.7), tint = (c, k) => c.map(x => x * k);
const GREENS = [[0.075, 0.17, 0.045], [0.13, 0.29, 0.065], [0.24, 0.42, 0.09], [0.42, 0.56, 0.15]];
const green = t => { t = clamp(t) * 2.999; return lerp(GREENS[Math.floor(t)], GREENS[Math.floor(t) + 1], t % 1); };
const BARK = { kind: 6, bump: p => 0.012 * (n3([p[0], p[1] * 0.3, p[2]], 26) - 0.5), col: (p, n, i) => tint([0.26, 0.20, 0.14], (0.75 + 0.5 * n3(p, 20)) * (1 - 0.5 * i.ink)) };
function hedge(L, H, D, seed, which) {
	const T = Math.PI * 2 / L, lumps = (x, y, z, f, o) => noise(Math.cos(x * T) * L / 6.283 * f + o, y * f + Math.sin(x * T) * L / 6.283 * f + 5.5, z * f + 9.1);   // (the same at both ends)
	const mid = x => Math.pow(Math.cos(x / L * Math.PI), 2);   // (only in its middle: what makes one piece differ from another)
	const out = (x, y, z) => 0.30 * (lumps(x, y, z, 1.15, 3) - 0.52) + 0.11 * (lumps(x, y, z, 3.4, 8) - 0.5) + mid(x) * 0.26 * (n3([x, y, z], 1.5, seed) - 0.52);
	const R = Math.min(D, H) * 0.26, box = (x, y, z, inn) => {
		const o = out(x, y, z), w = D / 2 - inn - 0.10 * step(0.55, 0.0, y / H), a = Math.abs(z) - w + R, b = Math.max(y - (H - inn) + R, 0), e = Math.max(0.14 + inn * 0.5 - y, 0);
		return Math.min(Math.max(a, b), 0) + Math.hypot(Math.max(a, 0), b) - R - o + e * 0.9;
	};
	const body = (inn, stuff) => shape(stuff, (x, y, z) => Math.max(box(x, y, z, inn) * 0.85, Math.abs(x) - L / 2 - 0.10), [-L / 2 - 0.14, 0.02, -D / 2 - 0.25], [L / 2 + 0.14, H + 0.25, D / 2 + 0.25]);
	const patch = (p, n) => clamp(0.20 + 0.50 * lumps(p[0], p[1], p[2], 1.7, 21) + 0.24 * n[1] + 0.12 * step(0.35, 1.0, p[1] / H));
	let mass = null;
	if (which === 'far') {
		const MASS = { kind: 7, bump: p => 0.16 * (lumps(p[0], p[1], p[2], 6.5, 2) - 0.5), col: (p, n, i) => tint(green(patch(p, n) + 0.35 * (i.out - 0.5)), 0.62 * (1 - 0.40 * i.ink)) };
		mass = skin([body(0.07, MASS)], H > 2 ? 0.17 : 0.13, { ink: 0.10, big: 3 });
	}
	reseed(seed * 131 + 7);
	const DARK = { kind: 7, col: (p, n, i) => tint([0.055, 0.125, 0.032], 0.7 + 0.6 * n3(p, 7)) }, stems = [];
	for (let i = 0; i < Math.round(L * 2.2); i++) { const x = (i + 0.5 + (rnd() - 0.5) * 0.7) / Math.round(L * 2.2) * L - L / 2, z = (rnd() - 0.5) * D * 0.5; stems.push(limb(BARK, [x, -0.08, z], [x + (rnd() - 0.5) * 0.12, 0.22, z + (rnd() - 0.5) * 0.1], [x + (rnd() - 0.5) * 0.5, Math.min(0.62, H * 0.6), z * 1.5], 0.040, 0.026, 0.018, { k: 0.02 })); }
	const inside = which === 'end' ? [] : mass ? [mass] : [skin([body(0.13, DARK)], H > 2 ? 0.16 : 0.12, { ink: 0.1, big: 3 }), skin(stems, 0.022, { ink: 0.02 })];
	const m = { P: [], N: [], C: [], UV: [], K: [], idx: [], F: [] }, some = which === 'few' ? 0.36 : mass ? 0.12 : 1, around = 2 * H + D, many = Math.round((which === 'end' ? H * D * 1.6 : L * around) * (H > 2 ? 175 : 300));
	for (let i = 0; i < many; i++) {
		const x = (rnd() - 0.5) * L, u = rnd() * around, deep = Math.pow(rnd(), 1.7), big = (H > 2 ? 0.125 : 0.088) + rnd() * 0.055, id = 0.001 + 0.999 * rnd(), r = [rnd(), rnd(), rnd(), rnd(), rnd()];
		let p = u < H ? [x, u, -D / 2] : u < H + D ? [x, H, u - H - D / 2] : [x, u - H - D, D / 2];
		if (id > some || p[1] < 0.10 + 0.30 * r[4] * r[4]) continue;
		for (let k = 0; k < 4; k++) { const e = 0.02, d = box(...p, 0.0), g = norm([box(p[0] + e, p[1], p[2], 0) - d, box(p[0], p[1] + e, p[2], 0) - d, box(p[0], p[1], p[2] + e, 0) - d]); p = sub(p, mul([0, g[1], g[2]], d * 0.9)); }
		if (which === 'end') { p = [L / 2, 0.08 + rnd() * H, (rnd() - 0.5) * (D + 0.2)]; const q = box(...p, 0.02); if (q > 0) continue; p[0] += 0.10 + 0.13 * step(0.0, -0.22, q); }   // (leaves over where it ends)
		const e = 0.03, d = box(...p, 0), n = which === 'end' ? norm([1, 0.25, (p[2] / D) * 1.2]) : norm([box(p[0] + e, p[1], p[2], 0) - d, box(p[0], p[1] + e, p[2], 0) - d, box(p[0], p[1], p[2] + e, 0) - d]);
		p = sub(p, mul(n, 0.02 + 0.13 * deep));
		const way = norm(add(mul(n, 0.75), [(r[0] - 0.5) * 1.7, (r[1] - 0.62) * 1.5, (r[2] - 0.5) * 1.7])), l = big, w = l * (0.27 + 0.10 * r[3]), X = norm(cross(way, add(n, [0, 0.4, 0]))), nn = norm(add(n, [0, 0.35, 0]));
		const sprout = r[4] > 0.90 && deep < 0.35, c = tint(green(patch(p, n) + (r[3] - 0.5) * 0.40 + (sprout ? 0.35 : 0)), 0.86 + 0.28 * r[0]), light = clamp((0.34 + 0.70 * (1 - deep)) * mix(0.55, 1, step(0.0, H * 0.45, p[1])) * mix(0.72, 1, step(-0.12, 0.10, out(...p)))), b = m.P.length;
		for (const [f, side] of [[0, 0.16], [0.42, 1]]) for (const s of [-1, 1]) { m.P.push(add(add(p, mul(way, l * f)), mul(X, s * side * w))); m.UV.push([s * side * w, f * l]); }
		m.P.push(add(p, mul(way, l))); m.UV.push([0, l]);
		for (let j = 0; j < 5; j++) { m.F.push([...p, id]); m.N.push(nn); m.C.push([...c.map(v => clamp(v * (0.86 + 0.07 * j))), light]); m.K.push([7, clamp(0.55 * deep)]); }
		m.idx.push(b, b + 1, b + 2, b + 1, b + 3, b + 2, b + 2, b + 3, b + 4);
	}
	if (which === 'end') { for (const k of ['P', 'F']) m[k] = m[k].map(p => [p[0] - L / 2, ...p.slice(1)]); return { ...join([m]), F: m.F, plain: true }; }
	const core = join(inside); return { ...join([m, core]), F: [...m.F, ...core.P.map(() => [0, 0, 0, 0])], plain: true };
}
module.exports = { pieces: {} };
for (const [name, ...a] of [['a', 2.4, 3.4, 1.2, 3], ['b', 2.4, 3.4, 1.2, 8], ['low', 2.0, 0.9, 1.0, 5]]) for (const w of ['near', 'few', 'far']) module.exports.pieces[name + '_' + w] = () => hedge(...a, w);
module.exports.pieces.end = () => hedge(2.4, 3.4, 1.2, 3, 'end'); module.exports.pieces.low_end = () => hedge(2.0, 0.9, 1.0, 5, 'end');
