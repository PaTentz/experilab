// The park's leprechauns as wild men of the woods, knee-high (the user, 2026-12-25: a bit more like "jungle" people, a bit more primitive; not only old, some could be young too).
// WHO says which: lorcan.js (old), dermot.js (in his twenties). Made about a metre tall and saved at SIZE of that. Head: its own middle at 0,0,0. The other pieces hang from their joint.
const { add, sub, mul, dot, len, norm, cross, mix, lerp, clamp, step, rnd, reseed, noise, ridge, field, limb, ball, egg, block, shape, flip, pair, skin, tube, bez, lock, leaf, join, mirror } = require('./carve.js');
// WHO also says: mane (ring: bald on top, all, strip: shaved, but down the middle), beard (long, short, big, braid, tache), wear (what's on his head), form (his body: pelt, cape, thin, round), nose [how big, how long, how low], woad (blue paint).
const SIZE = 0.54, W = global.WHO, OLD = W.old, AGE = OLD ? 1 : 0;
const MANE = W.mane ?? (OLD ? 'ring' : 'all'), BEARDED = W.beard ?? (OLD ? 'long' : 'short'), WEAR = W.wear ?? (OLD ? 'wreath' : 'sticks'), FORM = W.form ?? (OLD ? 'pelt' : 'cape'), NOSE = W.nose ?? [1, 0, 0], TOP = W.top ?? 9;
const { hand: made } = require('./hands.js');
const n3 = (p, f, o = 0) => noise(p[0] * f + o, p[1] * f + 3.1, p[2] * f + 7.7);
const tint = (c, k) => c.map(x => x * k);

// ---------------------------------------------------------------- stuffs
const WOAD = [0.10, 0.23, 0.44], worn = (p, k) => k * (0.62 + 0.38 * step(0.30, 0.55, n3(p, 48, 60)));   // (blue paint, rubbed off here and there)
const SKIN = W.skin, RED = [0.70, 0.30, 0.24], PURPLE = [0.50, 0.31, 0.33], SPOT = [0.46, 0.29, 0.19], PALE = [0.86, 0.68, 0.55];
const MUD = [0.25, 0.18, 0.105], mud = (p, low) => { const v = n3([p[0], p[1] * 0.28, p[2]], 13, 30) * 0.8 + n3([p[0], p[1] * 0.4, p[2]], 34, 6) * 0.2; return 0.9 * step(0.66 - low * 0.50, 1.02 - low * 0.50, v); };   // (low 0: a smear here and there; 1: caked)
const near = (p, c, r0, r1) => 1 - step(r0, r1, len(sub([Math.abs(p[0]), p[1], p[2]], c)));
const FACE = {
	kind: 0,
	bump: p => {
		const x = Math.abs(p[0]); let b = 0;
		const front = step(0.0, -0.05, p[2]);
		// his forehead: five deep folds, broken and crooked
		const fy = (p[1] - 0.040 + 0.010 * n3(p, 22) + 0.16 * x * x * 10) / 0.0125, f0 = step(0.040, 0.050, p[1]) * step(0.110, 0.090, p[1]) * step(0.070, 0.050, x) * front;
		b -= 0.0036 * f0 * Math.pow(1 - ridge(fy + 0.5), 3) * step(0.28, 0.5, n3([p[0], Math.floor(fy + 0.5), 0], 26, 9));
		// two between his eyebrows
		b -= 0.0036 * Math.pow(clamp(1 - Math.abs(x - 0.0065 - 0.05 * (p[1] - 0.03)) / 0.0035), 2) * step(0.012, 0.022, p[1]) * step(0.056, 0.042, p[1]) * front;
		// crow's feet: out from the corner of his eye
		const ex = x - 0.047, ey = p[1] - 0.004, r = Math.hypot(ex, ey), a = Math.atan2(ey, ex);
		b -= 0.0028 * step(0.010, 0.018, r) * step(0.046, 0.026, r) * step(0.0, 0.010, ex) * Math.pow(1 - ridge(a * 2.2 + 0.5), 2.4) * 0.8 * step(0.02, -0.02, p[2]);
		// his cheeks: long creases down
		const cr = (x * 1.0 + p[1] * 0.35 + 0.006 * n3(p, 30, 5)) / 0.013;
		b -= 0.0024 * Math.pow(1 - ridge(cr), 3) * step(-0.015, -0.035, p[1]) * step(0.030, 0.042, x) * step(0.03, -0.02, p[2]);
		b *= OLD ? 1 : 0.10;
		b += 0.0012 * (n3(p, 60) - 0.5) + 0.0024 * (n3(p, 24, 4) - 0.5);
		return b;
	},
	col: (p, n, i) => {
		let c = lerp(SKIN, PALE, step(0.03, 0.09, p[1]) * 0.6);
		const nose = near(p, [0, -0.030, -0.120], 0.016, 0.034), cheek = near(p, [0.050, -0.018, -0.075], 0.010, 0.034), ear = step(0.074, 0.084, Math.abs(p[0])) * step(-0.03, 0.0, p[2]);
		c = lerp(c, RED, clamp((nose * 0.85 + cheek * 0.62 * (0.6 + 0.8 * n3(p, 90)) + ear * 0.55) * (OLD ? 1 : 0.48)));
		c = lerp(c, PURPLE, clamp(near(p, [0.032, -0.010, -0.088], 0.012, 0.027) * (OLD ? 0.75 : 0.22)));
		const veins = Math.pow(ridge(n3(p, 70) * 3.2), 14) * clamp(nose + cheek); c = lerp(c, [0.52, 0.12, 0.13], veins * 0.7 * AGE);
		c = OLD ? lerp(c, SPOT, step(0.62, 0.68, n3(p, 62, 20) * 0.6 + n3(p, 130, 2) * 0.4) * 0.7 * step(0.0, 0.04, Math.abs(p[1] + 0.02))) : lerp(c, SPOT, step(0.70, 0.78, n3(p, 210, 20)) * 0.45 * clamp(cheek + nose + 0.3));   // (spots; freckles on a young one)
		c = tint(c, 0.86 + 0.28 * n3(p, 34, 8));
		if (W.woad) c = lerp(c, WOAD, worn(p, W.woad(p)));
		c = lerp(c, MUD, mud(p, 0.10 + 0.14 * step(0.05, 0.09, p[1])) * 0.62);
		return tint(c, 1 - 0.62 * step(0.10, 0.62, i.ink)).map((x, k) => x * (k === 0 ? 1 : 1 - 0.18 * step(0.1, 0.6, i.ink)));
	},
};
const MOUTH = { kind: 0, col: () => [0.10, 0.025, 0.025] };
const EYE = { kind: 4, col: p => [0.86, 0.80, 0.62] };
const HAIR = { kind: 3, col: (p, n, i) => { const k = 0.62 + 0.42 * n3(p, 120) + (i.along ?? 0.5) * 0.10, stain = near(p, [0.014, -0.066, -0.110], 0.012, 0.036); return tint(lerp(W.hair[0], W.hair[1], clamp(stain * 0.8 * AGE + (OLD ? 0.25 : 0.8) * step(0.5, 0.8, n3(p, 40)))), k * (1 - 0.45 * i.ink)); } };
const FUZZ = { ...HAIR, kind: 3.25 };   // (hairs thinner than a pixel from a few steps away: the material drops them there)
const LEAF = { kind: 7, col: (p, n, i) => { const c = lerp(lerp([0.15, 0.30, 0.10], [0.34, 0.42, 0.13], i.id), [0.36, 0.22, 0.09], step(0.70, 0.78, i.id) * 0.9), dry = step(0.55, 1.0, i.along + 0.5 * (n3(p, 60) - 0.5)); return tint(lerp(c, [0.40, 0.30, 0.13], dry * 0.55), (0.62 + 0.45 * i.along) * (i.side ? 0.85 + 0.3 * n3(p, 110) : 1.18)); } };
const TWIG = { kind: 5, col: (p, n, i) => tint([0.24, 0.17, 0.11], 0.7 + 0.6 * n3(p, 120)) };
const BONE = { kind: 4, col: (p, n, i) => tint([0.78, 0.72, 0.56], (0.75 + 0.35 * n3(p, 50)) * (1 - 0.5 * i.ink)) };
const WOOD = { kind: 5, col: (p, n, i) => tint([0.30, 0.15, 0.075], 0.7 + 0.6 * n3([p[0], p[1] * 0.2, p[2]], 90)) };
const TEETH = { kind: 4, col: (p, n, i) => tint(lerp(OLD ? [0.74, 0.62, 0.34] : [0.80, 0.75, 0.60], [0.36, 0.22, 0.09], (step(-0.0585, -0.0525, p[1]) * 0.9 + 0.5 * step(0.55, 0.75, n3(p, 130))) * (OLD ? 1 : 0.35)), 1) };

// ---------------------------------------------------------------- his head
function head() {
	reseed(5);
	const S = FACE, s = [
		egg(S, [0, 0.034, 0.014], [0.076, 0.084, 0.094], [0, 0, 0], { k: 0.02 }),
		limb(S, [0, 0.004, -0.040], null, [0, -0.082, -0.052], 0.060, 0.054, 0.040, { k: 0.03 }),
		// brow: heavy, hanging over his eyes
		...pair(limb(S, [0.004, 0.026, -0.090], [0.036, 0.038, -0.088], [0.068, 0.014, -0.050], 0.0115, 0.0135, 0.0105, { k: 0.012 })),
		// cheekbones, jowls, the fold from his nose to his mouth
		...pair(limb(S, [0.034, -0.020, -0.081], [0.056, -0.016, -0.066], [0.072, -0.004, -0.024], 0.0150, 0.0150, 0.010, { k: 0.014 })),
		...pair(limb(S, [0.028, -0.032, -0.085], [0.047, -0.056, -0.070], [0.048, -0.092, -0.046], 0.0120, OLD ? 0.0165 : 0.0115, OLD ? 0.017 : 0.013, { k: OLD ? 0.007 : 0.016 })),
		...pair(limb(S, [0.052, -0.055, -0.030], null, [0.050, -0.098, -0.020], 0.018, 0.020, 0.016, { k: 0.015 })),
		...(OLD ? [   // under his eyes: two bags
		...pair(limb(S, [0.013, -0.007, -0.089], [0.033, -0.017, -0.093], [0.053, -0.004, -0.072], 0.0045, 0.0065, 0.004, { k: 0.004 })),
		...pair(limb(S, [0.017, -0.016, -0.088], [0.036, -0.029, -0.088], [0.057, -0.012, -0.068], 0.004, 0.0060, 0.004, { k: 0.004 }))] : []),
		// a drinker's nose; a young one's is broken
		limb(S, [0, 0.020, -0.092], [0.0015, -0.002, -0.108], [0.003, -0.027 - NOSE[2], -0.121 - NOSE[1]], 0.0105, 0.0125 * NOSE[0], (OLD ? 0.0195 : 0.0140) * NOSE[0], { k: 0.010 }),
		...(OLD ? [ball(S, [0.012, -0.031 - NOSE[2], -0.122 - NOSE[1]], 0.0120 * NOSE[0], { k: 0.007 }), ball(S, [-0.009, -0.036 - NOSE[2], -0.124 - NOSE[1]], 0.0115 * NOSE[0], { k: 0.007 }), ball(S, [0.003, -0.017 - NOSE[2], -0.124 - NOSE[1]], 0.0085, { k: 0.006 })] : [ball(S, [-0.003, 0.004, -0.106], 0.0098, { k: 0.007 }), ...pair(limb(S, [0.056, -0.050, -0.030], [0.062, -0.086, -0.036], [0.026, -0.108, -0.074], 0.018, 0.019, 0.018, { k: 0.016 }))]),
		...pair(limb(S, [0.017, -0.032, -0.101], null, [0.013, -0.040, -0.112], 0.0100, 0.0105, 0.007, { k: 0.005 })),
		// lips, chin, a wart
		limb(S, [-0.028, -0.071, -0.093], [0, -0.080, -0.104], [0.030, -0.069, -0.092], 0.005, 0.0070, 0.005, { k: 0.006 }),
		ball(S, [0, -0.100, -0.084], 0.021, { k: 0.016 }),
		...(OLD ? [ball(S, [0.044, -0.024, -0.090], 0.0055, { k: 0.003 }), ball(S, [-0.021, 0.063, -0.079], 0.0040, { k: 0.003 })] : []),
		// his neck, all cords
		limb(S, [0, -0.060, 0.020], null, [0, -0.135, 0.050], OLD ? 0.048 : 0.056, OLD ? 0.044 : 0.056, OLD ? 0.046 : 0.060, { k: 0.02 }),
		...pair(limb(S, [0.036, -0.055, 0.0], null, [0.012, -0.135, 0.004], 0.008, 0.008, 0.007, { k: 0.008 })),
	];
	for (const q of [1, -1]) {   // big ears that stand out, the right one bent
		const t = q > 0 ? 0 : 0.012, E = (x, y, z) => [q * x, y, z];
		s.push(egg(S, E(0.086, -0.004 - t, 0.012), [0.0085, 0.037, 0.025], [0.15, q * 0.55, q * -0.22], { k: 0.008 }), limb(S, E(0.078, 0.022 - t, -0.006), E(0.102 + t * 0.4, 0.040 - t, 0.018), E(0.103, -0.004 - t, 0.036), 0.0052, 0.0062, 0.0052, { k: 0.004 }), limb(S, E(0.103, 0.004 - t, 0.035), null, E(0.084, -0.045 - t, 0.004), 0.0052, 0.0055, 0.0095, { k: 0.004 }));
		s.push(egg(S, E(0.0935, -0.002 - t, 0.006), [0.010, 0.019, 0.011], [0.15, q * 0.55, q * -0.22], { k: 0.006, cut: true }));
	}
	const cut = o => ({ ...o, cut: true });
	s.push(...pair(ball(S, [0.0325, 0.0075, -0.104], 0.0205, cut({ k: 0.010 }))), ...pair(limb(S, [0.0085, -0.043, -0.108], null, [0.011, -0.030, -0.106], 0.0052, 0.005, 0.003, cut({ k: 0.003 }))));
	s.push(limb(S, [-0.030, -0.057, -0.100], [0, -0.069, -0.112], [0.033, -0.053, -0.098], 0.0045, 0.0105, 0.0045, cut({ k: 0.004 })), ...(OLD ? pair : () => [])(limb(S, [0.024, -0.036, -0.100], [0.036, -0.052, -0.094], [0.038, -0.076, -0.082], 0.0022, 0.0030, 0.0022, cut({ k: 0.006 }))));
	s.push(egg(MOUTH, [0, -0.062, -0.074], [0.036, 0.018, 0.022]));
	for (const q of [1, -1]) {   // his eyes: small, wet, the left one half shut
		const c = [q * 0.0315, 0.0065, -0.0735], sh = OLD ? (q > 0 ? 0.0010 : 0.0042) : (q > 0 ? 0.0002 : 0.0016);
		s.push(ball(EYE, c, 0.0165));
		const lid = (dn, r) => shape(S, (x, y, z) => { const a = x - c[0], b = y - c[1], d = z - c[2], l = Math.hypot(a, b, d) - r; return Math.max(l, dn ? (b + 0.0068 - d * 0.10) : -(b - 0.0045 + sh + q * a * 0.16 - d * 0.05)); }, sub(c, [0.02, 0.02, 0.02]), add(c, [0.02, 0.02, 0.02]), { k: 0.0035, late: true });
		s.push(lid(false, 0.0190), lid(true, 0.0186));
	}
	const T = (x, y, z, w, h, r) => block(TEETH, [x, y, z], [w, h, 0.0030], [0.12, x * -9, r], 0.0022);
	s.push(T(-0.0175, -0.0560, -0.0945, 0.0040, 0.0062, 0.16), T(-0.0072, -0.0575, -0.1000, 0.0048, 0.0078, -0.10), T(0.0035, -0.0572, -0.1010, 0.0046, 0.0066, 0.14), T(0.0215, -0.0545, -0.0935, 0.0040, 0.0070, -0.22), T(-0.0115, -0.0710, -0.0960, 0.0040, 0.0050, -0.18), T(0.0090, -0.0718, -0.0975, 0.0042, 0.0062, 0.22));
	// his beard: a mass with locks cut into it, and loose hairs at its edge
	const grain = (p, w, k) => { const a = Math.atan2(p[0], 0.045 - p[2]); return Math.pow(ridge((a * (4.6 - 9 * Math.min(0, p[1] + 0.08)) + 0.75 * noise(p[1] * 15, a * 2, w)) * k + w), 0.7); };
	const BEARD = { ...HAIR, bump: p => (0.0080 * (grain(p, 0, 1) - 0.6) + 0.0030 * (grain(p, 0.4, 2.7) - 0.5)) * step(0.03, -0.03, p[1]) - 0.001, uv: p => [Math.atan2(p[0], 0.05 - p[2]) * 0.1, p[1]] };
	const H = (a, m, b, r0, r1, r2, k = 0.016) => limb(BEARD, a, m, b, r0, r1, r2, { k });
	if (BEARDED === 'big') s.push(H([0, -0.100, -0.066], [0, -0.155, -0.098], [0.006, -0.236, -0.098], 0.050, 0.072, 0.026, 0.03), ...pair(H([0.056, -0.088, -0.040], [0.074, -0.140, -0.056], [0.050, -0.212, -0.078], 0.034, 0.048, 0.018, 0.03)));
	if (BEARDED === 'braid') s.push(...pair(H([0.074, 0.020, -0.012], [0.078, -0.040, -0.026], [0.050, -0.100, -0.050], 0.008, 0.016, 0.022)), H([-0.030, -0.106, -0.072], [0, -0.114, -0.092], [0.030, -0.106, -0.072], 0.020, 0.024, 0.020), ...[1, -1].flatMap(q => PLAIT(q).map((p, i) => egg(BEARD, add(p, [(i % 2 ? 1 : -1) * 0.0062, 0, 0]), [0.0150 - i * 0.0008, 0.0150, 0.0135 - i * 0.0007], [0, 0, (i % 2 ? 1 : -1) * 0.65], { k: 0.0035 }))));
	if (BEARDED === 'long') s.push(...pair(H([0.074, 0.020, -0.012], [0.079, -0.040, -0.026], [0.054, -0.108, -0.046], 0.008, 0.017, 0.026)), H([-0.030, -0.106, -0.072], [0, -0.112, -0.090], [0.030, -0.106, -0.072], 0.020, 0.022, 0.020), H([0, -0.108, -0.074], [0.004, -0.170, -0.090], [0.010, -0.232, -0.078], 0.036, 0.045, 0.012, 0.03), ...pair(H([0.040, -0.110, -0.052], [0.042, -0.160, -0.062], [0.022, -0.212, -0.066], 0.032, 0.034, 0.010, 0.03)));
	if (BEARDED === 'tache') s.push(...pair(H([0.002, -0.0455, -0.113], [0.034, -0.0480, -0.113], [0.060, -0.112, -0.090], 0.0080, 0.0125, 0.0080, 0.005)), ...pair(H([0.060, -0.112, -0.090], null, [0.064, -0.172, -0.092], 0.0080, 0.0070, 0.0025, 0.004)));
	else if (OLD) s.push(...pair(H([0.002, -0.0465, -0.112], [0.028, -0.0480, -0.112], [0.058, -0.088, -0.084], 0.0065, 0.0090, 0.0040, 0.005)));   // moustache
		// the pipe, in the left corner of his mouth
	const pipe = [tube(BONE, bez([0.020, -0.062, -0.094], [0.036, -0.075, -0.135], [0.044, -0.084, -0.166], 6), [0.0042, 0.0038, 0.0036, 0.0038, 0.0042, 0.0048, 0.0060], 7)];   // (a bone and a knot of wood)
	if (MANE === 'all') s.push(egg(BEARD, [0, 0.044, 0.030], [0.0805, 0.084, 0.0905], [0, 0, 0], { k: 0.01 }), ...(TOP < 0.1 ? [] : [egg(BEARD, [0, 0.085, -0.015], [0.0730, 0.046, 0.0780], [0.25, 0, 0], { k: 0.01 })]));
	if (MANE === 'strip') s.push(limb(BEARD, [0, 0.112, -0.052], [0, 0.128, 0.030], [0, 0.040, 0.104], 0.016, 0.021, 0.018, { k: 0.006 }));
	if (WEAR === 'cap') s.push(shape(CAP, (x, y, z) => { const r = Math.hypot(x / 0.092, (y - 0.044) / 0.096, (z - 0.018) / 0.108); return Math.max((r - 1) * 0.092, 0.052 + 0.10 * Math.max(0, z) * -0.6 + 0.006 * noise(x * 40, 1, z * 40) - y); }, [-0.13, 0.0, -0.13], [0.13, 0.17, 0.15], { k: 0.004 }), ...pair(limb(CAP, [0.090, 0.060, 0.012], [0.099, 0.010, 0.012], [0.094, -0.058, 0.0], 0.012, 0.022, 0.012, { k: 0.012, flat: [[1, 0, 0], 0.4] })));
	if (WEAR === 'moss') s.push(shape(MOSS, (x, y, z) => { const r = Math.hypot(x / 0.080, (y - 0.040) / 0.086, (z - 0.018) / 0.096); return Math.max((r - 1) * 0.080 - 0.010 * noise(x * 34 + 3, y * 34, z * 34), 0.050 + 0.034 * (noise(x * 30, 5, z * 30) - 0.5) - 0.55 * Math.max(0, z) - y); }, [-0.13, -0.05, -0.13], [0.13, 0.17, 0.15], { k: 0.006 }), ...[[0.050, 0.104, -0.030, 0.026], [-0.046, 0.112, 0.012, 0.030], [0.020, 0.122, 0.038, 0.030], [-0.066, 0.066, 0.040, 0.026], [0.070, 0.066, 0.036, 0.024], [0.0, 0.112, -0.050, 0.022]].map(([x, y, z, r]) => ball(MOSS, [x, y, z], r, { k: 0.012 })));
	if (!OLD) s.push(...pair(limb(BEARD, [0.012, 0.030, -0.104], [0.030, 0.040, -0.098], [0.056, 0.027, -0.074], 0.0062, 0.0074, 0.0040, { k: 0.004 })));   // (hair under his hair, so no skin shows; thick eyebrows)
	if (W.pipe ?? OLD) s.push(shape(WOOD, (x, y, z) => { const a = Math.hypot(x - 0.046, z + 0.172), h = y + 0.072; return Math.max(Math.max(a - 0.0145 - h * 0.05, Math.abs(h) - 0.020), -Math.max(a - 0.0095, -(h - 0.004))) - 0.0014; }, [0.026, -0.098, -0.192], [0.066, -0.046, -0.152]));
	const parts = [skin(s, +(process.env.CELL || 0.0040), { ink: 0.0065 })];
	parts.push(...[1, -1].map(q => { const c = [q * 0.0305, 0.0045, -0.0898]; const I = { kind: 4, col: (p, n, i) => i.along > 0.55 ? [0.03, 0.03, 0.03] : [0.30, 0.36, 0.38] }; return tube(I, [0, 0.35, 0.55, 0.56, 1].map(t => add(c, [0, 0, -0.0016 * t])), [0.0078, 0.0076, 0.0050, 0.0044, 0.0002], 12, { up: [0, 1, 0] }); }));
	if (WEAR === 'hat') parts.push(hat());
	// hair: eyebrows, ears, nose, beard's edge, the back of his head
	for (const q of [1, -1]) {
		for (let i = 0; i < 30; i++) { const t = i / 29, a = [q * mix(0.010, 0.066, t), 0.034 + 0.012 * Math.sin(t * 2.6) - 0.016 * t * t, -0.100 + 0.046 * t * t]; parts.push(lock(HAIR, add(a, [0, rnd() * 0.006 - 0.003, 0]), norm([q * (0.3 + 0.8 * t), 0.5 + rnd() * 0.5, -0.9]), (0.020 + rnd() * 0.016) * (OLD ? 1 : 0.62), 0.0021, [q * 0.6, -0.7, -0.2], { n: 4 })); }
		if (OLD) for (let i = 0; i < 12; i++) parts.push(lock(FUZZ, [q * (0.088 + rnd() * 0.006), -0.004 + rnd() * 0.016, -0.002 + rnd() * 0.012], norm([q * 1.0, rnd() - 0.4, -0.7 + rnd() * 0.5]), 0.016 + rnd() * 0.014, 0.0012, [q * 0.3, -0.6, -0.2], { n: 3 }));
		if (OLD) for (let i = 0; i < 5; i++) parts.push(lock(FUZZ, [q * (0.007 + rnd() * 0.005), -0.042, -0.111 + rnd() * 0.004], [q * 0.2, -1, -0.2], 0.010 + rnd() * 0.006, 0.0009, [0, -1, 0], { n: 2 }));
		// his mane: from his temples round the back, all ways out; bald on top
		if (MANE === 'strip') for (let i = 0; i < 95; i++) { const t = rnd(), a = add(bez([0, 0.108, -0.066], [0, 0.165, 0.030], [0, 0.020, 0.116], 1)[0], [0, 0, 0]), at = [q * rnd() * 0.013, 0.034 + 0.090 * Math.cos(-0.72 + t * 2.35), 0.014 + 0.098 * Math.sin(-0.72 + t * 2.35)], o = [q * 0.10, Math.cos(-0.72 + t * 2.35), Math.sin(-0.72 + t * 2.35)]; parts.push(lock(HAIR, at, norm(add(o, [(rnd() - 0.5) * 0.5, (rnd() - 0.5) * 0.4, 0.25 + rnd() * 0.3])), 0.052 + rnd() * 0.040, 0.0060 + rnd() * 0.0030, [q * 0.25, -0.35, 0.8], { n: 4, sides: 3, ao: 0.45 + 0.5 * rnd() })); }
		else if (MANE === 'all') for (let i = 0; i < 230; i++) {   // (a young one: all over his head, matted, up and back)
			const u = rnd(), t = -1.35 + rnd() * 2.9, h = mix(-0.025, 0.115, u), r = Math.sqrt(Math.max(0.0004, 1 - Math.pow((h - 0.034) / 0.086, 2))), a = [q * Math.cos(t) * 0.074 * r, h + 0.016 * step(0.080, 0.105, h), 0.016 + Math.sin(t) * 0.092 * r - 0.012 * step(0.080, 0.105, h)]; if (a[2] < -0.045 && h < 0.082 || a[2] < -0.012 && h < 0.030 || h > TOP) continue;
			const o = norm([q * Math.cos(t) * r, 0.5 + 1.0 * u, Math.sin(t) * r + 0.25]); parts.push(lock(HAIR, a, norm(add(o, [(rnd() - 0.5) * 0.9, (rnd() - 0.5) * 0.7, (rnd() - 0.5) * 0.9])), 0.050 + rnd() * 0.055, 0.0062 + rnd() * 0.0032, [q * Math.cos(t) * 0.9, -0.55, Math.sin(t) * 0.9 + 0.2], { n: 4, sides: 3, ao: 0.45 + 0.5 * rnd() }));
		}
		else for (let i = 0; i < 150; i++) { const t = -0.35 + rnd() * 1.95, y = 0.058 - rnd() * 0.105, r = Math.sqrt(Math.max(0.0007, 1 - Math.pow((y - 0.034) / 0.094, 2))), a = [q * Math.cos(t) * 0.073 * r, y, 0.020 + Math.sin(t) * 0.088 * r], o = [q * Math.cos(t), 0.20 + 1.1 * (y > 0.02 ? 1 : 0) * rnd(), Math.sin(t) + 0.15]; parts.push(lock(HAIR, a, norm(add(o, [(rnd() - 0.5) * 0.8, (rnd() - 0.5) * 0.9, (rnd() - 0.5) * 0.8])), 0.050 + rnd() * 0.055, 0.0054 + rnd() * 0.0028, [q * Math.cos(t) * 0.8, -0.75, Math.sin(t) * 0.8], { n: 4, sides: 3, ao: 0.45 + 0.5 * rnd() })); }
	}
	if (BEARDED === 'tache') for (let i = 0; i < 46; i++) { const q = i % 2 ? 1 : -1, t = rnd(), a = [q * mix(0.022, 0.062, Math.min(1, t * 1.6)), mix(-0.050, -0.150, t), mix(-0.114, -0.092, t)]; parts.push(lock(HAIR, a, norm([q * 0.35, -1, -0.15]), 0.026 + rnd() * 0.026, 0.0028, [q * 0.1, -1, 0], { n: 3, sides: 3, ao: 0.5 + 0.5 * rnd() })); }
	else if (BEARDED === 'short') for (let i = 0; i < 440; i++) {   // (a young one's: short and scruffy, on his jaw and round his mouth)
		const u = rnd() * 2 - 1, side = Math.abs(u), a = u * 1.70, y = mix(-0.112, mix(-0.078, 0.004, step(0.35, 1, side)), rnd()), r = mix(0.060, 0.070, step(-0.10, -0.05, y)), p = [Math.sin(a) * r * 1.02, y, -0.030 - Math.cos(a) * r]; if (side < 0.42 && y > -0.082) continue;
		parts.push(lock(HAIR, p, norm([Math.sin(a) * 0.7 + (rnd() - 0.5) * 0.7, -0.8, -Math.cos(a) * 0.9]), 0.015 + rnd() * 0.017, 0.0028 + rnd() * 0.0014, [Math.sin(a) * 0.3 + (rnd() - 0.5) * 0.8, -1, -0.1], { n: 2, sides: 3, ao: 0.5 + 0.5 * rnd() }));
	}
	else for (let i = 0; i < { long: 250, big: 340, braid: 120 }[BEARDED]; i++) {   // (the beard's locks: from his ears down and out over his chest)
		const u = rnd() * 2 - 1, a = u * 1.75, low = rnd(), side = Math.abs(u), top = mix(-0.088, 0.012, step(0.45, 1, side)), y = mix(top, mix(BEARDED === 'braid' ? -0.112 : BEARDED === 'big' ? -0.205 : -0.185, BEARDED === 'big' ? -0.13 : -0.075, side), low * low * 0.9), r = 0.074 - 0.010 * low + (BEARDED === 'big' ? 0.028 * step(-0.06, -0.12, y) : 0) + 0.10 * Math.max(0, -0.10 - y) * (1 - side), p = [Math.sin(a) * r, y, -0.028 - Math.cos(a) * (r + 0.004)];
		parts.push(lock(HAIR, p, norm([Math.sin(a) * 0.8, -0.8, -Math.cos(a) * 0.7]), 0.042 + rnd() * 0.050, 0.0044 + rnd() * 0.0026, [Math.sin(a) * 0.35 + (rnd() - 0.5) * 0.6, -1, -0.05], { n: 4, sides: 3, ao: 0.45 + 0.55 * rnd() }));
	}
	for (const q of [1, -1]) for (let i = 0; i < 60; i++) { const t = rnd(), a = add(bez([q * 0.004, -0.0465, -0.124], [q * 0.030, -0.046, -0.128], [q * 0.060, -0.088, -0.088], 1)[0], mul([q * 0.054, -0.040, 0.036], t)); parts.push(lock(HAIR, a, norm([q * 0.8, -0.5, -0.5]), (0.024 + rnd() * 0.024) * (OLD ? 1 : 0.55), OLD ? 0.0022 : 0.0018, [q * 0.7, -1, 0], { n: 3, sides: 3, ao: 0.6 + 0.4 * rnd() })); }
	if (BEARDED === 'braid') for (const q of [1, -1]) { const p = PLAIT(q), e = p[p.length - 1]; parts.push(tube(BONE, [add(e, [0, 0.002, 0]), add(e, [0, -0.012, 0])], [0.0125, 0.0115], 9)); for (let i = 0; i < 14; i++) parts.push(lock(HAIR, add(e, [(rnd() - 0.5) * 0.012, -0.010, (rnd() - 0.5) * 0.012]), norm([(rnd() - 0.5) * 0.7, -1, (rnd() - 0.5) * 0.7]), 0.030 + rnd() * 0.022, 0.0034, [0, -1, 0], { n: 3, sides: 3, ao: 0.6 + 0.4 * rnd() })); }
	parts.push(...({ king, bloom, cap: antlers, moss: mushrooms, hat: () => [], none: () => [] }[WEAR] ?? wreath)());
	return join([...parts, ...((W.pipe ?? OLD) ? pipe : [])], { size: SIZE });
}
// What the others have on their heads.
const PLAIT = q => Array.from({ length: 9 }, (_, i) => [q * (0.026 + 0.0016 * i + 0.010 * Math.sin(i * 0.4)), -0.118 - i * 0.0165, -0.092 - 0.004 * Math.sin(i * 0.5)]);
const CAP = { kind: 2.75, bump: p => 0.0050 * (Math.pow(ridge(n3([p[0], p[1] * 0.4, p[2]], 50) * 3), 1.2) - 0.5), col: (p, n, i) => tint(lerp([0.30, 0.20, 0.12], [0.15, 0.10, 0.07], step(0.45, 0.6, n3(p, 14, 4))), (0.7 + 0.6 * n3(p, 40)) * (1 - 0.5 * i.ink)) };
const MOSS = { kind: 2.75, bump: p => 0.0050 * (n3(p, 46) - 0.5) + 0.0030 * (n3(p, 110) - 0.5), col: (p, n, i) => tint(lerp(lerp([0.13, 0.25, 0.07], [0.36, 0.44, 0.13], step(0.35, 0.9, i.out ?? 0.5)), [0.44, 0.40, 0.20], 0.7 * step(0.62, 0.72, n3(p, 22, 9))), (0.7 + 0.6 * n3(p, 70)) * (1 - 0.55 * (i.ink ?? 0))) };
const GOLD = { kind: 8, col: (p, n, i) => tint(lerp([0.80, 0.56, 0.18], [0.46, 0.27, 0.10], step(0.45, 0.75, n3(p, 40))), 0.75 + 0.5 * n3(p, 90)) };
const round = (a, r = 1, up = 0) => [Math.sin(a) * 0.082 * r, 0.060 + up + 0.010 * Math.cos(a), 0.014 - Math.cos(a) * 0.100 * r];
// A crown: a thin band of beaten gold, and bones, tusks and claws stood up in it.
function king() {
	const out = [], ring = Array.from({ length: 41 }, (_, i) => round(i / 40 * Math.PI * 2, 1.0 + 0.012 * Math.sin(i * 1.9)));
	for (const h of [-0.007, 0, 0.007]) out.push(tube(GOLD, ring.map((p, i) => add(p, [0, h + 0.0012 * Math.sin(i * 2.7), 0])), ring.map(() => 0.0046), 6));
	for (let i = 0; i < 13; i++) { const a = i / 13 * Math.PI * 2 + (rnd() - 0.5) * 0.12, p = round(a, 1.045, -0.008), l = (i % 3 === 0 ? 0.088 : 0.056) * (0.85 + rnd() * 0.3), o = [Math.sin(a), 0, -Math.cos(a)], side = (rnd() - 0.5) * 0.016, e = add(p, [o[0] * 0.014 + side, l, o[2] * 0.014]); out.push(i % 3 === 0 ? tube(BONE, bez(p, add(p, [o[0] * 0.020, l * 0.55, o[2] * 0.020]), e, 6), [0.0076, 0.0074, 0.0066, 0.0054, 0.0038, 0.0020, 0.0004], 7) : tube(BONE, [p, add(p, [0, l * 0.12, 0]), add(p, [side * 0.5, l * 0.5, 0]), add(p, [side * 0.9, l * 0.84, 0]), add(p, [side, l * 0.93, 0]), add(p, [side, l, 0])], [0.0062, 0.0046, 0.0036, 0.0044, 0.0068, 0.0030], 7)); }
	return out;
}
// Wild flowers on a vine, and a few in his beard.
const PETALS = [[0.86, 0.36, 0.52], [0.92, 0.74, 0.18], [0.88, 0.87, 0.80], [0.52, 0.36, 0.74]].map(c => ({ kind: 1, col: (p, n, i) => tint(c, (0.72 + 0.36 * (i.along ?? 0.5)) * (0.9 + 0.2 * n3(p, 120))) }));
const HEART = { kind: 1, col: p => tint([0.50, 0.33, 0.09], 0.7 + 0.6 * n3(p, 200)) };
function flower(p, o, r, c) {
	const out = [], x = norm(cross(o, Math.abs(o[1]) > 0.8 ? [1, 0, 0] : [0, 1, 0])), y = cross(o, x), many = c === 2 ? 11 : 6;
	for (let i = 0; i < many; i++) { const a = (i + rnd() * 0.3) / many * Math.PI * 2, w = add(mul(x, Math.cos(a)), mul(y, Math.sin(a))); out.push(leaf(PETALS[c], add(p, mul(w, r * 0.12)), norm(add(w, mul(o, 0.35))), o, r * (0.9 + rnd() * 0.2), r * (c === 2 ? 0.17 : 0.36), { droop: 0.25, fold: 0.15 })); }
	out.push(tube(HEART, [add(p, mul(o, -0.002)), add(p, mul(o, r * 0.16)), add(p, mul(o, r * 0.24))], [r * 0.26, r * 0.26, r * 0.05], 7)); return out;
}
function bloom() {
	const out = [], ring = Array.from({ length: 27 }, (_, i) => round(i / 26 * Math.PI * 2, 1.06));
	for (const o of [0, 2.1]) out.push(tube(TWIG, ring.map((p, i) => add(p, [Math.sin(i * 1.3 + o) * 0.004, Math.cos(i * 1.3 + o) * 0.005, 0])), ring.map(() => 0.0036), 5));
	for (let i = 0; i < 30; i++) { const a = rnd() * 6.28, o = [Math.sin(a), 0, -Math.cos(a)]; out.push(leaf(LEAF, round(a, 1.05), norm(add(o, [(rnd() - 0.5) * 1.6, rnd() - 0.4, (rnd() - 0.5) * 1.6])), norm(add(o, [0, 0.6, 0])), 0.034 + rnd() * 0.022, 0.011)); }
	for (let i = 0; i < 17; i++) { const a = i / 17 * Math.PI * 2, o = norm([Math.sin(a), 0.35 + 0.5 * rnd(), -Math.cos(a)]); out.push(...flower(add(round(a, 1.10, 0.006 + (i % 2) * 0.012), mul(o, 0.004)), o, 0.019 + 0.010 * rnd(), [0, 2, 1, 0, 3, 2, 1][i % 7])); }
	for (const [x, y, z, c] of [[0.034, -0.094, -0.098, 1], [-0.028, -0.112, -0.096, 2], [-0.054, -0.078, -0.078, 0]]) out.push(...flower([x, y, z], norm([x * 6, -0.1, -1]), 0.015, c));
	return out;
}
// A cap of fur with a deer's antlers tied on.
function antlers() {
	const out = [], H = { kind: 4, col: (p, n, i) => tint(lerp([0.42, 0.30, 0.18], [0.80, 0.72, 0.54], step(0.45, 1, i.along)), (0.75 + 0.4 * n3([p[0], p[1] * 0.3, p[2]], 70))) };
	for (const q of [1, -1]) {
		const m = bez([q * 0.046, 0.112, 0.006], [q * 0.170, 0.175, 0.060], [q * 0.118, 0.330, -0.010], 9); out.push(tube(H, m, m.map((_, i) => 0.0118 - 0.0098 * Math.pow(i / 9, 1.4)), 8));
		for (const [k, w, l] of [[1, [q * 0.25, 0.75, -0.95], 0.070], [4, [q * 0.95, 0.75, -0.15], 0.082], [6, [q * 0.75, 0.9, -0.45], 0.060]]) { const a = m[k], v = norm(w); out.push(tube(H, bez(a, add(a, mul(v, l * 0.55)), add(add(a, mul(v, l * 0.95)), [0, l * 0.28, 0]), 5), [0.0084, 0.0078, 0.0066, 0.0050, 0.0030, 0.0005], 7)); }
		for (let i = 0; i < 3; i++) out.push(tube(VINE, Array.from({ length: 13 }, (_, j) => { const a = j / 12 * Math.PI * 2; return add([q * (0.054 + i * 0.006), 0.115 + i * 0.004, 0.009], [Math.sin(a) * 0.012 * -0.5, Math.cos(a) * 0.012, Math.sin(a) * 0.013]); }), Array(13).fill(0.0030), 5));
	}
	const r = Array.from({ length: 25 }, (_, i) => { const a = i / 24 * Math.PI * 2; return [Math.sin(a) * 0.094, 0.064 + 0.006 * Math.cos(a), 0.018 - Math.cos(a) * 0.110]; }); out.push(tube(VINE, r, r.map(() => 0.0050), 6));
	return out;
}
// Moss for hair, and mushrooms in it.
function mushrooms() {
	const out = [], CAPS = { kind: 4, col: (p, n, i) => tint(lerp([0.62, 0.42, 0.20], [0.84, 0.68, 0.42], i.along ?? 0.5), 0.8 + 0.35 * n3(p, 90)) }, STEM = { kind: 0, col: (p, n, i) => tint([0.84, 0.78, 0.62], 0.75 + 0.3 * (i.along ?? 0.5)) };
	for (const [x, y, z, r, l, wx, wz] of [[0.034, 0.128, -0.014, 0.027, 0.052, 0.25, -0.1], [0.060, 0.112, 0.016, 0.018, 0.038, 0.7, 0.1], [0.010, 0.136, 0.012, 0.017, 0.040, -0.2, 0.2], [-0.058, 0.110, -0.012, 0.021, 0.034, -0.8, -0.2], [-0.070, 0.090, 0.024, 0.013, 0.026, -1.0, 0.2], [0.048, 0.124, -0.036, 0.011, 0.026, 0.4, -0.6]]) {
		const a = [x, y - 0.012, z], w = norm([wx, 1, wz]), m = add(add(a, mul(w, l * 0.5)), [wx * -0.004, 0, 0]), b = add(m, mul(norm([wx * 0.5, 1, wz * 0.5]), l * 0.6)), up = norm(sub(b, m));
		out.push(tube(STEM, bez(a, m, b, 4), [0.24, 0.21, 0.19, 0.18, 0.18].map(k => k * r), 7), tube(CAPS, [-0.10, -0.16, -0.10, 0.12, 0.34, 0.50, 0.56].map(h => add(b, mul(up, h * r))), [0.20, 0.96, 1.06, 0.98, 0.72, 0.36, 0.01].map(k => k * r), 14));
	}
	for (let i = 0; i < 90; i++) { const a = rnd() * 6.28, h = rnd(), r = Math.sqrt(1 - h * h * 0.9), p = [Math.sin(a) * 0.082 * r, 0.050 + 0.082 * h, 0.018 + Math.cos(a) * 0.096 * r]; if (p[2] < -0.05 && h < 0.4) continue; const o = norm([Math.sin(a) * r, 0.6 + h, Math.cos(a) * r]); out.push(lock({ ...MOSS, col: (p, n, i) => tint(lerp([0.20, 0.33, 0.09], [0.50, 0.54, 0.18], i.along ?? 0.5), 0.8 + 0.4 * n3(p, 80)) }, p, norm(add(o, [(rnd() - 0.5), 0, (rnd() - 0.5)])), 0.018 + rnd() * 0.020, 0.0030, [o[0], -0.8, o[2]], { n: 2, sides: 3, ao: 0.6 + 0.4 * rnd() })); }
	return out;
}
// Somebody's top hat, found long ago: crushed, torn, a vine for a band, things stuck in it.
function hat() {
	const FELT = { kind: 1, bump: p => 0.0030 * (n3(p, 34) - 0.5) + 0.0016 * (n3(p, 110) - 0.5), col: (p, n, i) => { const green = step(0.55, 0.72, n3(p, 26, 14) + 0.25 * step(0.3, 1, n[1])); return tint(lerp(lerp([0.085, 0.125, 0.085], [0.26, 0.30, 0.18], 0.8 * step(0.45, 1, i.out)), [0.24, 0.33, 0.10], 0.75 * green), (0.75 + 0.45 * n3(p, 60)) * (1 - 0.55 * i.ink)); } };
	const lean = [-0.10, 0.08], at = (x, y, z) => { const h = y - 0.074; x -= -0.10 * h + 0.9 * h * Math.max(0, h - 0.07) * 1.6; z -= 0.018 + 0.16 * h; return [x, h, z]; };
	const hat = shape(FELT, (X, Y, Z) => {
		const [x, h, z] = at(X, Y, Z), a = Math.atan2(x, -z), dent = 0.016 * step(0.5, 1, Math.cos(a - 0.9)) * step(0.03, 0.09, h) * step(0.17, 0.10, h), r = Math.hypot(x / 0.93, z / 1.06), R = 0.0855 + 0.05 * h * h * 10 * 0.45 - 0.010 * Math.sin(Math.min(1, h / 0.16) * Math.PI) - dent + 0.0022 * Math.sin(a * 5 + h * 40);
		const brim = 0.020 * Math.pow(Math.abs(Math.sin(a)), 2) * Math.max(0, r - 0.085) * 26 + 0.005 * Math.sin(a * 3 + 1) * step(0.09, 0.13, r) - 0.012 * step(0.1, 0.14, r) * Math.max(0, Math.cos(a)), edge = 0.139 + 0.006 * noise(a * 3, 4, 2) - 0.034 * step(0.93, 0.99, Math.cos(a + 1.35));
		const crown = Math.max(Math.abs(r - R) - 0.0042, h - 0.172 + 0.022 * Math.cos(a - 2.2), -h), lid = Math.max(r - R, Math.abs(h - 0.166 + 0.022 * Math.cos(a - 2.2) * (r / 0.085) + 0.020 * step(0.08, 0.0, r)) - 0.0042), flat = Math.max(r - edge, 0.076 - r, Math.abs(h - brim) - 0.0042);
		return Math.min(crown, lid, flat) - 0.0012;
	}, [-0.19, 0.02, -0.20], [0.19, 0.29, 0.25]);
	const band = Array.from({ length: 31 }, (_, i) => { const a = i / 30 * Math.PI * 2, h = 0.016 + 0.003 * Math.sin(a * 3); return [Math.sin(a) * 0.087 - 0.10 * h, 0.074 + h, 0.018 + 0.16 * h - Math.cos(a) * 0.099]; }), out = [skin([hat], 0.0045, { ink: 0.007 })];
	for (const o of [0, 2.4]) out.push(tube(VINE, band.map((p, i) => add(p, [0, 0.0045 * Math.sin(i * 1.4 + o), 0])), band.map(() => 0.0046), 5));
	for (let i = 0; i < 9; i++) { const a = 0.6 + rnd() * 1.3 + (i > 5 ? 2.6 : 0), o = [Math.sin(a), 0, -Math.cos(a)], p = [o[0] * 0.092, 0.092, 0.020 + o[2] * 0.104]; out.push(leaf(LEAF, p, norm([o[0] * 0.5 + (rnd() - 0.5) * 0.8, 1.0, o[2] * 0.5 + (rnd() - 0.5) * 0.5]), norm(o), 0.052 + rnd() * 0.03, 0.013 + rnd() * 0.005, { droop: 0.15 })); }
	return join(out);
}
// Round his bald head: a vine, leaves and twigs stuck in it, two of them like crooked horns.
function wreath() {
	const out = [], at = a => [Math.sin(a) * 0.080, 0.062 + 0.010 * Math.cos(a) + 0.006 * Math.sin(a * 2), 0.014 - Math.cos(a) * 0.098], ring = [];
	for (let i = 0; i <= 26; i++) ring.push(at(i / 26 * Math.PI * 2));
	for (const o of [0, 1.6, 3.2]) out.push(tube(TWIG, ring.map((p, i) => add(p, [Math.sin(i * 1.3 + o) * 0.0045, Math.cos(i * 1.3 + o) * 0.0055, 0])), ring.map(() => 0.0036), 5));
	if (!OLD) { for (let i = 0; i < 9; i++) { const a = (i / 8 - 0.5) * 2.5, p = at(a), l = 0.050 - 0.008 * Math.abs(i - 4) + rnd() * 0.012; out.push(tube(TWIG, bez(add(p, [0, -0.008, 0]), add(p, [Math.sin(a) * 0.012, l * 0.5, -Math.cos(a) * 0.012]), add(p, [Math.sin(a) * 0.020, l, -Math.cos(a) * 0.016]), 4), [0.0050, 0.0046, 0.0036, 0.0024, 0.0004], 5)); } for (let i = 0; i < 5; i++) { const a = 1.7 + i * 0.75; out.push(leaf(LEAF, at(a), norm([Math.sin(a), 0.4, -Math.cos(a)]), [0, 1, 0], 0.045, 0.014)); } return out; }   // (a young one's: sticks, like a crown)
	for (let i = 0; i < 44; i++) { const a = (i + rnd() * 0.8) / 44 * Math.PI * 2, o = [Math.sin(a), 0, -Math.cos(a)], t = [Math.cos(a), 0, Math.sin(a)], w = norm(add(add(mul(o, 0.35 + rnd() * 0.7), mul(t, (rnd() - 0.5) * 2.2)), [0, rnd() * 1.3 - 0.35, 0])); out.push(leaf(LEAF, at(a), w, norm(add(o, [0, 0.6, 0])), 0.036 + rnd() * 0.030, 0.011 + rnd() * 0.006, { droop: 0.2 + rnd() * 0.4 })); }
	const twig = (a, way, l, r, d) => { const m = add(a, mul(way, l * 0.5)), b = add(add(m, mul(way, l * 0.45)), [(rnd() - 0.5) * l * 0.5, (rnd() - 0.2) * l * 0.4, (rnd() - 0.5) * l * 0.5]), pts = bez(a, m, b, 5); out.push(tube(TWIG, pts, [1, 0.9, 0.8, 0.66, 0.5, 0.2].map(k => r * k), 5)); if (d > 0) for (const k of [2, 3, 4]) if (rnd() < 0.8) twig(pts[k], norm(add(way, [(rnd() - 0.5) * 2, rnd() * 0.9, (rnd() - 0.5) * 2])), l * 0.42, r * 0.6, d - 1); };
	twig([0.060, 0.074, -0.020], norm([0.62, 1, 0.10]), 0.105, 0.0056, 2); twig([-0.058, 0.074, -0.012], norm([-0.75, 0.9, 0.25]), 0.088, 0.0054, 2);
	for (let i = 0; i < 7; i++) { const a = 1 + rnd() * 4.3; twig(at(a), norm([Math.sin(a) + rnd() - 0.5, 0.5 * rnd(), -Math.cos(a) + rnd() - 0.5]), 0.05 + rnd() * 0.03, 0.0030, 1); }
	return out;
}

// ---------------------------------------------------------------- the rest of him
const folds = (p, a, f = 9, o = 0) => { const n = noise(p[0] * f + o, p[1] * f * 0.8 + 2, p[2] * f), m = noise(p[0] * f * 2.1, p[1] * f * 2.3 + o, p[2] * f * 2.1); return a * (Math.pow(ridge(n * 2.6), 2) - 0.35 + 0.45 * (Math.pow(ridge(m * 2.2), 2) - 0.35)); };
const dirt = (p, i, low) => (1 - 0.55 * step(0.12, 0.7, i.ink)) * (0.82 + 0.30 * n3(p, 18)) * (0.62 + 0.38 * step(low - 0.05, low + 0.09, p[1]));
const cloth = (c, o = {}) => ({ kind: 1, bump: o.bump || (p => folds(p, 0.004)), col: (p, n, i) => { let q = o.pattern ? o.pattern(p, c) : c; q = lerp(q, tint(q, 1.45).map(x => x + 0.03), 0.6 * step(0.35, 0.8, i.out) * (0.5 + n3(p, 60))); return tint(q, dirt(p, i, o.low ?? -9)); } });
const LEATHER = { kind: 2, bump: p => folds(p, 0.0022, 26, 2), col: (p, n, i) => tint(lerp([0.20, 0.125, 0.075], [0.42, 0.29, 0.18], 0.8 * step(0.35, 0.9, i.out) * step(0.3, 0.6, n3(p, 50))), (0.7 + 0.5 * n3(p, 30)) * (1 - 0.6 * step(0.1, 0.7, i.ink))) };
const FUR = { kind: 2.75, bump: p => 0.0042 * (Math.pow(ridge(n3([p[0], p[1] * 0.35, p[2]], 60) * 3), 1.2) - 0.5) + 0.004 * (n3(p, 20) - 0.5), col: (p, n, i) => { const k = n3(p, 26, 3), patch = step(0.52, 0.60, n3(p, 15, 12)); return tint(lerp(lerp([0.33, 0.24, 0.155], [0.19, 0.135, 0.09], patch), [0.62, 0.54, 0.41], (i.along ?? 0) * 0.55), (0.7 + 0.5 * k) * (1 - 0.5 * i.ink)); } };
const VINE = { kind: 5, bump: p => 0.0026 * (ridge((Math.atan2(p[0], p[2]) * 0.075 * 1.0 + p[1] * 0.9) / 0.016) - 0.5), col: (p, n, i) => tint(lerp([0.34, 0.29, 0.15], [0.22, 0.27, 0.10], step(0.4, 0.6, n3(p, 30))), (0.75 + 0.4 * n3(p, 90)) * (1 - 0.6 * step(0.1, 0.7, i.ink))) };
const ARMSKIN = { kind: 0, bump: p => 0.0018 * (n3(p, 40) - 0.5) + 0.0012 * Math.pow(ridge(n3(p, 22) * 3), 8), col: (p, n, i) => { let c = lerp(SKIN, RED, 0.18 + 0.40 * step(0.3, 0.8, i.out)); c = lerp(c, SPOT, 0.25 * step(0.4, 0.9, n3(p, 16, 20))); c = lerp(c, [0.36, 0.38, 0.42], 0.35 * Math.pow(ridge(n3(p, 22) * 3), 8)); c = lerp(c, MUD, mud(p, p.low || 0) * 0.80); return tint(c, (0.85 + 0.3 * n3(p, 40)) * (1 - 0.55 * step(0.12, 0.7, i.ink))); } };
const muddy = (o, low) => ({ ...ARMSKIN, ...o, col: (p, n, i) => (o.paint ? (c => lerp(c, WOAD, worn(p, o.paint(p, n)) * (1 - 0.5 * i.ink))) : c => c)(ARMSKIN.col(Object.assign(p.slice(), { low: low(p) }), n, i)) });   // (low: how much more mud there)
const NAIL = { kind: 4, col: (p, n, i) => tint([0.62, 0.52, 0.30], 1 - 0.5 * i.ink) };

const J = { hip: [0, 0.36, 0], neck: [0, 0.665, -0.030], shoulder: [0.165, 0.622, 0.015], leg: [0.074, 0.355, 0.0] };
const LEN = { arm: 0.165, fore: 0.150, thigh: 0.150, shin: 0.140 };
const WIDE = FORM === 'pelt' || FORM === 'round';
function body() {
	reseed(21);
	const s = [], cut = o => ({ ...o, cut: true }), lo = [-0.24, 0.24, -0.24], hi = [0.24, 0.74, 0.22];
	// a bare old man: a pot belly, ribs, slack breasts, a bent back with its bones showing
	const B = muddy({ paint: W.belly, bump: p => { const x = Math.abs(p[0]), y = p[1], z = p[2]; let b = ARMSKIN.bump(p); b += 0.0034 * Math.pow(ridge((y + 0.35 * x - 0.02 * z) / 0.030), 1.4) * step(0.060, 0.095, x) * step(0.505, 0.525, y) * step(0.615, 0.595, y); b += 0.0055 * Math.pow(ridge(y / 0.034), 2) * step(0.018, 0.004, x) * step(0.05, 0.08, z) * step(0.43, 0.47, y); b -= 0.0040 * Math.pow(1 - ridge((y - 0.505 + 0.5 * x * x) / 0.021 + 0.5), 4) * step(0.09, 0.05, x) * step(0.478, 0.486, y) * step(0.530, 0.522, y) * step(-0.05, -0.09, z); return b; } }, p => 0.12 + 0.20 * step(0.48, 0.40, p[1]));
	const thin = () => [limb(B, [0, 0.450, 0.010], [0, 0.575, 0.034], [0, 0.648, 0.004], 0.078, 0.090, 0.058, { k: 0.03 }), ball(B, [0, 0.600, 0.056], 0.060, { k: 0.05 }), egg(B, [0, 0.425, -0.006], [0.100, 0.100, 0.086], [0, 0, 0], { k: 0.03 }), ...pair(limb(B, [0.04, 0.628, 0.022], [0.10, 0.646, 0.020], [0.160, 0.622, 0.015], 0.044, 0.038, 0.043, { k: 0.026 })), ...pair(egg(B, [0.044, 0.560, -0.058], [0.036, 0.026, 0.022], [0.30, 0, -0.3], { k: 0.012 })), ...pair(limb(B, [0.010, 0.640, -0.054], [0.070, 0.660, -0.042], [0.140, 0.648, -0.004], 0.0085, 0.0095, 0.009, { k: 0.007 })), ball(B, [0.0, 0.420, -0.092], 0.0095, cut({ k: 0.008 }))];
	const round = () => [limb(B, [0, 0.47, 0.0], [0, 0.580, 0.018], [0, 0.650, 0.002], 0.124, 0.112, 0.070, { k: 0.03 }), ...pair(limb(B, [0.04, 0.628, 0.014], [0.10, 0.648, 0.014], [0.160, 0.622, 0.012], 0.056, 0.049, 0.047, { k: 0.03 })), egg(B, [0, 0.462, -0.050], [0.160, 0.132, 0.146], [0.12, 0, 0], { k: 0.035 }), ...pair(egg(B, [0.060, 0.566, -0.090], [0.054, 0.040, 0.038], [0.30, 0, -0.25], { k: 0.014 })), ...pair(egg(B, [0.128, 0.420, 0.0], [0.040, 0.034, 0.070], [0, 0, 0], { k: 0.02 })), ball(B, [0.002, 0.452, -0.197], 0.0130, cut({ k: 0.010 }))];
	const bare = FORM === 'thin' ? thin() : FORM === 'round' ? round() : !OLD ? [limb(B, [0, 0.44, 0.0], [0, 0.565, 0.010], [0, 0.652, 0.002], 0.092, 0.106, 0.066, { k: 0.03 }), egg(B, [0, 0.430, 0.0], [0.104, 0.105, 0.086], [0, 0, 0], { k: 0.03 }), ...pair(limb(B, [0.04, 0.628, 0.012], [0.10, 0.650, 0.012], [0.160, 0.624, 0.012], 0.058, 0.052, 0.054, { k: 0.03 })), ...pair(egg(B, [0.050, 0.578, -0.072], [0.054, 0.036, 0.036], [0.15, 0, -0.18], { k: 0.010 })), ...pair(limb(B, [0.070, 0.540, 0.050], [0.098, 0.575, 0.045], [0.100, 0.620, 0.030], 0.030, 0.040, 0.030, { k: 0.02 })), ...[0.525, 0.490, 0.455, 0.420].flatMap(y => pair(egg(B, [0.024, y, -0.080 + (0.53 - y) * 0.06], [0.0235, 0.0165, 0.014], [0, 0, 0], { k: 0.007 }))), ...pair(limb(B, [0.012, 0.642, -0.058], [0.070, 0.660, -0.044], [0.140, 0.648, -0.006], 0.0080, 0.0080, 0.008, { k: 0.012 })), ball(B, [0.0, 0.404, -0.094], 0.0085, cut({ k: 0.008 }))]
	: [limb(B, [0, 0.47, 0.012], [0, 0.580, 0.036], [0, 0.650, 0.004], 0.116, 0.106, 0.064, { k: 0.03 }), ball(B, [0, 0.605, 0.060], 0.070, { k: 0.05 }), ...pair(limb(B, [0.04, 0.628, 0.022], [0.10, 0.646, 0.020], [0.160, 0.620, 0.015], 0.050, 0.045, 0.045, { k: 0.03 })), egg(B, [0, 0.456, -0.040], [0.146, 0.120, 0.134], [0.10, 0, 0], { k: 0.035 }), ...pair(egg(B, [0.056, 0.558, -0.082], [0.046, 0.034, 0.032], [0.35, 0, -0.3], { k: 0.014 })), ...pair(limb(B, [0.012, 0.642, -0.060], [0.070, 0.658, -0.046], [0.140, 0.646, -0.006], 0.0085, 0.0085, 0.009, { k: 0.010 })), ball(B, [0.002, 0.448, -0.184], 0.0115, cut({ k: 0.010 }))];
	s.push(...bare);
	const f = field(bare);
	// a pelt over his left shoulder, down to his right hip, front and back; its edge torn
	const band = (x, y, z) => { const t = x * 0.80 + (y - 0.535) * 0.60 * 1, w = 0.070 + 0.020 * noise(y * 22, x * 22, z * 10 + 4) + 0.012 * step(0.55, 0.40, y); return Math.abs(t + 0.010) - w; };
	if (FORM === 'thin') s.push(shape(MOSS, (x, y, z) => { const a = Math.atan2(x, -z), low = 0.560 + 0.045 * Math.cos(a) - 0.030 * Math.abs(Math.sin(a)) + 0.050 * noise(a * 3.2, 3, 1) - 0.02; return Math.max(f(x, y, z) - 0.0150 - 0.007 * noise(x * 40, y * 40, z * 40), low - y); }, lo, hi));   // (a cape of moss)
	if (FORM === 'round') s.push(shape(FUR, (x, y, z) => Math.max(f(x, y, z) - 0.020 - 0.010 * noise(x * 26, y * 26, z * 26), Math.hypot(x / 1.12, y - 0.700, z - 0.004) - 0.112 - 0.022 * noise(Math.atan2(x, z) * 3, 2, 7)), lo, hi));   // (a thick fur round his neck)
	if (FORM === 'pelt') s.push(shape(FUR, (x, y, z) => Math.max(f(x, y, z) - 0.0125, band(x, y, z) * 0.85, 0.372 - y), lo, hi));
	// what's round his hips is fur too, all the way
	s.push(limb(FUR, [-0.062, 0.360, 0.012], [0, 0.366, 0.004], [0.062, 0.360, 0.012], WIDE ? 0.096 : 0.082, WIDE ? 0.108 : 0.092, WIDE ? 0.096 : 0.082, { k: 0.02 }), ...pair(limb(FUR, [0.070, 0.360, 0.004], null, [0.074, 0.315, 0.0], 0.072, 0.068, 0.062, { k: 0.02 })));
	// a rope of vine for a belt, knotted
	s.push(shape(VINE, (x, y, z) => { const yy = y - 0.376 - 0.10 * z, r = Math.hypot(x / W.waist[0], (z + 0.002) / W.waist[1]), r2 = r; return Math.hypot((r2 - 1) * 0.130, yy) - 0.0125; }, [-0.17, 0.33, -0.16], [0.17, 0.42, 0.16]), ball(VINE, [0.050, 0.360, 0.002 - W.waist[1]], 0.0185), limb(VINE, [0.050, 0.356, -0.002 - W.waist[1]], [0.062, 0.325, -0.146], [0.058, 0.285, -0.140], 0.0080, 0.0070, 0.0050), limb(VINE, [0.046, 0.356, -0.002 - W.waist[1]], [0.034, 0.330, -0.146], [0.038, 0.305, -0.146], 0.0075, 0.0065, 0.0045));
	const bag = { ...LEATHER, col: (p, n, i) => tint(LEATHER.col(p, n, i), 1.15) };
	if (OLD) s.push(egg(bag, [-0.098, 0.325, -0.110], [0.028, 0.034, 0.021], [0, 0.6, 0.1], { k: 0.01 }), limb(bag, [-0.094, 0.352, -0.106], null, [-0.092, 0.374, -0.100], 0.013, 0.010, 0.016, { k: 0.008 }));
	const parts = [skin(s, 0.0066, { ink: 0.010 })];
	const onto = (x, y, z0) => { let z = z0; for (let i = 0; i < 60; i++) { const d = f(x, y, z); if (Math.abs(d) < 0.0008) break; z += Math.sign(-z0) * clamp(d, -0.01, 0.01); } return z; };
	if (FORM === 'round') for (let i = 0; i < 560; i++) { const a = rnd() * 6.283, up = 0.02 + rnd() * 1.1, r = norm([Math.sin(a), up, -Math.cos(a)]); let d = 0.02; for (let k = 0; k < 50; k++) d += clamp(-(f(r[0] * d, 0.600 + r[1] * d, r[2] * d) - 0.022), -0.008, 0.008); const p = [r[0] * d, 0.600 + r[1] * d, r[2] * d]; if (Math.hypot(p[0] / 1.12, p[1] - 0.700, p[2] - 0.004) > 0.122) continue; parts.push(lock(FUR, p, norm([Math.sin(a) * 1.1 + (rnd() - 0.5) * 0.7, 0.25, -Math.cos(a) * 1.1 + (rnd() - 0.5) * 0.7]), 0.028 + rnd() * 0.026, 0.0032, [Math.sin(a) * 0.6, -1, -Math.cos(a) * 0.6], { n: 3, sides: 3, ao: 0.55 + 0.45 * rnd() })); }
	if (FORM === 'thin') for (let i = 0; i < 190; i++) {   // (the moss hangs down in strings)
		const a = rnd() * 6.283, low = 0.560 + 0.045 * Math.cos(a) - 0.030 * Math.abs(Math.sin(a)), y = low + 0.02 + rnd() * 0.05, r = [Math.sin(a), 0, -Math.cos(a)]; let d = 0.03; for (let k = 0; k < 40; k++) d += clamp(-(f(r[0] * d, y, r[2] * d) - 0.016), -0.01, 0.01); if (d > 0.185) continue;
		parts.push(lock({ ...MOSS, col: (p, n, i) => tint(lerp([0.16, 0.27, 0.08], [0.48, 0.50, 0.22], i.along ?? 0.5), 0.8 + 0.4 * n3(p, 80)) }, [r[0] * d, y, r[2] * d], norm([r[0] * 0.5, -1, r[2] * 0.5]), 0.040 + rnd() * 0.055, 0.0034, [r[0] * 0.05, -1, r[2] * 0.05], { n: 4, sides: 3, ao: 0.6 + 0.4 * rnd() }));
	}
	if (FORM === 'pelt') for (let i = 0; i < 520; i++) {   // (the pelt's hair)
		const back = i % 2, x = (rnd() - 0.5) * 0.31, y = 0.385 + rnd() * 0.31, z = onto(x, y, back ? 0.24 : -0.24); if (band(x, y, z) > 0.004 || Math.abs(f(x, y, z)) > 0.004) continue;
		const o = norm([x * 1.6, 0.0, z]); parts.push(lock(FUR, add([x, y, z], mul(o, 0.010)), norm(add(o, [(rnd() - 0.5) * 0.8, -1.3, 0])), 0.020 + rnd() * 0.022, 0.0024, [(rnd() - 0.5) * 0.6, -1, 0], { n: 2, sides: 3, ao: 0.55 + 0.45 * rnd() }));
	}
	for (let i = 0; i < (OLD ? 90 : 40); i++) { const x = (rnd() - 0.5) * 0.17, y = 0.50 + rnd() * 0.12, z = onto(x, y, -0.24); if (FORM === 'pelt' && band(x, y, z) < 0.01 || FORM === 'thin' && y > 0.56) continue; parts.push(lock(FUZZ, [x, y, z], norm([(rnd() - 0.5) * 1.6, -0.6, -0.5]), 0.016 + rnd() * 0.016, 0.0009, [(rnd() - 0.5) * 1.2, -1, 0], { n: 3, sides: 3 })); }
	// his skirt: leaves, big ones over small ones, tucked in the vine
	for (const [n, l, w, y0, o] of [[22, 0.135, 0.021, 0.372, 0.0], [20, 0.108, 0.023, 0.380, 0.007]]) for (let i = 0; i < n; i++) { const a = (i + rnd() * 0.7) / n * Math.PI * 2, r = [Math.sin(a), 0, -Math.cos(a)], p = [r[0] * (W.waist[0] - 0.002 + o), y0 + 0.012 * r[2] + rnd() * 0.006, r[2] * (W.waist[1] + o)]; parts.push(leaf(LEAF, p, norm([r[0] * 0.42 + (rnd() - 0.5) * 0.3, -1, r[2] * 0.42]), norm([r[0], 0.25, r[2]]), l * (0.8 + rnd() * 0.4), w * (0.85 + rnd() * 0.4), { droop: 0.15 + rnd() * 0.15, fold: 0.3 })); }
	if (FORM === 'round') { for (let i = 0; i < 11; i++) { const a = (i / 10 - 0.5) * 1.7, x = Math.sin(a) * 0.092, y = 0.612 - 0.050 * Math.cos(a), z = onto(x, y, -0.26) - 0.004, l = i % 2 ? 0.020 : 0.034; parts.push(tube(BONE, [[x, y, z], [x * 1.02, y - l * 0.4, z - 0.004], [x * 1.05, y - l, z - 0.001]], i % 2 ? [0.0050, 0.0046, 0.0030] : [0.0050, 0.0042, 0.0006], 6)); } }
	if (FORM === 'cape') {   // a cape of big leaves over his shoulders, on a string of vine; a string of bones on his chest
		const c = a => [Math.sin(a) * 0.098, 0.655 - 0.020 * Math.pow(Math.sin(a), 2) - 0.012 * Math.cos(a), 0.010 - Math.cos(a) * 0.068];
		for (const [n, l, w, y, o] of [[17, 0.150, 0.026, -0.014, 0.012], [15, 0.112, 0.028, 0.004, 0.020]]) for (let i = 0; i < n; i++) { const a = 0.95 + (i + rnd() * 0.6) / n * (Math.PI * 2 - 1.9), r = [Math.sin(a), 0, -Math.cos(a)], side = Math.abs(r[0]); parts.push(leaf(LEAF, add(c(a), [r[0] * o, y + 0.012 * side, r[2] * o]), norm([r[0] * (0.55 + 0.9 * side), -0.72 + 0.35 * side, r[2] * 0.75]), norm([r[0] * 0.6, 1, r[2] * 0.6]), l * (0.85 + rnd() * 0.3), w * (0.85 + rnd() * 0.35), { droop: 0.55 + 0.35 * side, fold: 0.28 })); }
		const ring = Array.from({ length: 25 }, (_, i) => c(i / 24 * Math.PI * 2)); parts.push(tube(VINE, ring, ring.map(() => 0.0060), 5));
		for (let i = 0; i < 9; i++) { const a = (i / 8 - 0.5) * 1.5, x = Math.sin(a) * 0.080, y = 0.628 - 0.055 * Math.cos(a), z = onto(x, y, -0.24) - 0.004, l = 0.022 + 0.010 * Math.cos(a); parts.push(tube(BONE, [[x, y, z], [x * 1.03, y - l * 0.4, z - 0.003], [x * 1.06, y - l, z - 0.001]], [0.0044, 0.0036, 0.0006], 5)); }
	}
	// three small bones on a string at his belt
	if (FORM === 'pelt') for (let i = 0; i < 3; i++) { const x = 0.098 + i * 0.014, z = -0.104 + i * 0.012, y = 0.352; parts.push(tube(BONE, [[x, y, z], [x, y - 0.006, z], [x + 0.001, y - 0.022, z - 0.004], [x + 0.001, y - 0.038, z - 0.004], [x + 0.001, y - 0.045 - i * 0.004, z - 0.003]], [0.0030, 0.0048, 0.0026, 0.0028, 0.0050], 6)); }
	return join(parts, { size: SIZE, pivot: J.hip });
}
const rings = (y, y0, y1, w, a, x = 0) => a * Math.pow(ridge(y / w + x), 1.6) * step(y0, y0 + 0.02, y) * step(y1, y1 - 0.02, y);
const hairs = (n, y0, y1, r, l, spread = 6.28) => Array.from({ length: n }, () => { const a = rnd() * spread, y = mix(y0, y1, rnd()), R = r(y); return lock(FUZZ, [Math.sin(a) * R, y, Math.cos(a) * R], norm([Math.sin(a) * 0.7, -1, Math.cos(a) * 0.7]), l * (0.7 + rnd() * 0.6), 0.0009, [0, -1, 0], { n: 2, sides: 3 }); });
const wind = (stuff, y, r, turns, w, o = {}) => { const pts = []; for (let i = 0; i <= turns * 14; i++) { const a = i / 14 * Math.PI * 2; pts.push([Math.sin(a) * r(y - i / 14 * w), y - i / 14 * w + Math.sin(a * 2.3) * 0.0015, Math.cos(a) * r(y - i / 14 * w)]); } return tube(stuff, pts, pts.map(() => o.r ?? 0.0042), 5); };
function arm() {
	reseed(31);
	const L = LEN.arm, A = muddy({}, p => 0.12 + 0.12 * step(-0.08, -0.16, p[1]));
	return join([skin([ball(A, [0, 0.0, 0], OLD ? 0.045 : 0.054, { k: 0.02 }), limb(A, [0, 0.006, 0], [0.006, -L * 0.42, 0.002], [0, -L, 0], 0.040, OLD ? 0.0375 : 0.042, 0.029, { k: 0.02 }), limb(A, [0.004, -0.030, -0.014], [0.004, -0.080, -0.022], [0, -0.135, -0.010], 0.018, OLD ? 0.024 : 0.032, 0.012, { k: OLD ? 0.018 : 0.010 }), ...(OLD ? [] : [limb(A, [0.004, -0.030, 0.014], [0.004, -0.075, 0.022], [0, -0.130, 0.010], 0.018, 0.026, 0.012, { k: 0.010 })]), limb(A, [0, -L, 0], null, [0, -L + 0.001, 0.010], 0.029, 0.029, 0.024, { k: 0.012 })], 0.0056, { ink: 0.008 }), ...hairs(OLD ? 16 : 4, -0.04, -0.15, y => 0.036, 0.016)], { size: SIZE });
}
// Hangs from his elbow. grip: round a stick that stands in front of him.
function forearm(grip) {
	reseed(41);
	const L = LEN.fore, s = [], A = muddy({}, p => 0.24 + 0.50 * step(-0.06, -0.20, p[1])), parts = [];
	s.push(limb(A, [0, 0.004, 0], [0.004, -L * 0.36, 0], [0, -L, 0], 0.030, OLD ? 0.0325 : 0.0375, 0.0205, { k: 0.01 }), ball(A, [0.012, -L + 0.004, 0.006], 0.0135, { k: 0.008 }));
	parts.push(wind(VINE, -L + 0.044, y => 0.0265, 3, 0.0085));
	// the hand: big knuckles, long nails
	const w = -L, F = (k, way, l, th, bend) => { const a = add(k, mul(way, l * 0.42)), d2 = norm(add(way, mul(bend, 0.9))), b = add(a, mul(d2, l * 0.33)), d3 = norm(add(way, mul(bend, 2.2))), c = add(b, mul(d3, l * 0.25)); s.push(limb(A, k, null, a, th, th * 0.86, th * 0.95, { k: 0.005 }), limb(A, a, null, b, th * 0.95, th * 0.80, th * 0.88, { k: 0.003 }), limb(A, b, null, c, th * 0.88, th * 0.80, th * 0.66, { k: 0.003 }), ball(A, a, th * 1.16, { k: 0.004 }), ball(A, b, th * 1.02, { k: 0.003 })); const up = norm(sub(mul(bend, -1), mul(d3, dot(mul(bend, -1), d3)))); parts.push(tube(NAIL, [add(c, mul(up, th * 0.45)), add(add(c, mul(d3, th * 0.9)), mul(up, th * 0.40)), add(add(c, mul(d3, th * 2.1)), mul(up, th * 0.05))], [th * 0.62, th * 0.60, th * 0.25], 6, { flat: 0.35, up })); };
	if (grip) {   // (closed round a stick that goes through it along Z)
		const h = made(A, w, 'fist', { k: 0.74, knob: 1.16 }); s.push(limb(A, [0, w + 0.020, 0], null, [0, w - 0.004, 0], 0.0205, 0.0200, 0.0205, { k: 0.01 }), ...h.shapes);
		for (const [p, a, r, way, back] of h.nails.slice(4)) parts.push(tube(NAIL, [add(p, mul(way, -r * 0.4)), add(p, mul(way, r * 0.5)), add(p, mul(way, r * 1.5))], [r * 0.72, r * 0.70, r * 0.30], 6, { flat: 0.3, up: back }));
	} else {
		s.push(limb(A, [0, w + 0.004, 0], [0, w - 0.028, 0.002], [0, w - 0.052, 0], 0.020, 0.0265, 0.0245, { k: 0.01, flat: [[1, 0, 0], 0.66] }));
		for (let i = 0; i < 4; i++) { const t = (i - 1.5) / 1.5; F([-0.004, w - 0.058 + 0.006 * Math.abs(t), t * 0.0235], norm([-0.10, -1, t * 0.16]), 0.066 - 0.010 * Math.abs(t - 0.1), 0.0086, [-1, 0, 0]); }
		F([-0.004, w - 0.020, -0.022], norm([-0.35, -0.62, -0.72]), 0.050, 0.0096, [-0.7, -0.4, 0.3]);
	}
	parts.unshift(skin(s, 0.0044, { ink: 0.006 }));
	for (let i = 0; i < (OLD ? 34 : 16); i++) { const a = rnd() * 6.28, y = -0.012 - rnd() * 0.095, r = 0.0310 - Math.max(0, -y - 0.07) * 0.10; parts.push(lock(FUZZ, [Math.sin(a) * r, y, Math.cos(a) * r], norm([Math.sin(a) * 0.6, -1, Math.cos(a) * 0.6]), 0.016 + rnd() * 0.010, 0.0008, [0, -1, 0], { n: 2, sides: 3 })); }
	return join(parts, { size: SIZE });
}
// Half of his skirt hangs on his thighs, so it goes along when he sits.
function thigh() {
	reseed(51);
	const L = LEN.thigh, A = muddy({}, p => 0.22 + 0.20 * step(-0.06, -0.14, p[1])), parts = [skin([limb(A, [0, 0.015, 0], [0.008, -L * 0.5, -0.004], [0, -L, 0], OLD ? 0.062 : 0.066, OLD ? 0.050 : 0.058, OLD ? 0.036 : 0.039, { k: 0.02 }), limb(FUR, [0, 0.018, 0], null, [0.004, -0.050, 0], 0.071, 0.069, 0.061, { k: 0.02 })], 0.0066, { ink: 0.010 }), ...hairs(OLD ? 26 : 12, -0.075, -0.145, y => 0.044, 0.018)];
	for (let i = 0; i < 11; i++) { const a = -2.0 + i / 10 * 4.6, r = [Math.sin(a), 0, -Math.cos(a)]; parts.push(leaf(LEAF, [r[0] * 0.070, 0.004 + rnd() * 0.01, r[2] * 0.070], norm([r[0] * 0.22 + (rnd() - 0.5) * 0.25, -1, r[2] * 0.22]), norm([r[0], 0.2, r[2]]), 0.105 + rnd() * 0.03, 0.021, { droop: 0.12, fold: 0.3 })); }
	return join(parts, { size: SIZE });
}
function shin(foot) {   // (bare: a knob of a knee, a thin shin; the foot, big and flat with long nails, turns at his ankle)
	reseed(foot ? 63 : 61);
	const s = [], parts = [], G = -0.205, A = muddy({}, p => 0.34 + 0.72 * step(-0.02, -0.15, p[1]));   // G: the ground under his knee
	if (!foot) s.push(ball(A, [0, 0, -0.004], 0.0385, { k: 0.02 }), limb(A, [0, -0.004, 0.002], [0.002, -0.055, 0.010], [0, -0.150, 0.004], 0.034, OLD ? 0.0355 : 0.0400, 0.0215, { k: 0.02 }), limb(A, [0, -0.020, -0.020], [0.001, -0.080, -0.020], [0, -0.150, -0.010], 0.012, 0.012, 0.012, { k: 0.012 }));
	if (!foot) { parts.push(skin(s, 0.0050, { ink: 0.007 }), ...hairs(OLD ? 44 : 22, -0.012, -0.135, y => 0.036 - Math.max(0, -y - 0.05) * 0.14, 0.017), wind(VINE, -0.122, y => 0.0245, 2, 0.009)); return join(parts, { size: SIZE }); }
	s.push(ball(A, [0, -0.150, 0.004], 0.0218, { k: 0.02 }), ...[1, -1].map(q => ball(A, [q * 0.019, -0.158, 0.008], 0.0115, { k: 0.010 })), ball(A, [0, -0.182, 0.032], 0.0245, { k: 0.02 }), limb(A, [0, -0.168, 0.010], [0.002, -0.166, -0.040], [0.002, -0.186, -0.098], 0.0270, 0.0260, 0.0185, { k: 0.02, flat: [[0, 1, 0], 0.85] }), limb(A, [-0.018, -0.188, -0.088], null, [0.026, -0.190, -0.080], 0.0185, 0.0180, 0.0150, { k: 0.014 }), limb(A, [0.018, -0.190, 0.022], null, [0.026, -0.191, -0.070], 0.015, 0.014, 0.014, { k: 0.012 }));
	const toes = [[-0.023, 0.0150, 0.038, -0.10], [-0.0015, 0.0112, 0.034, -0.02], [0.0135, 0.0102, 0.029, 0.06], [0.0265, 0.0095, 0.024, 0.16], [0.0375, 0.0092, 0.018, 0.30]];
	for (const [x, r, l, a] of toes) { const z = -0.100 + 0.55 * Math.max(0, x) * 0.9, way = [Math.sin(a), 0, -Math.cos(a)], k = [x, G + r * 1.15 + 0.003, z], b = add(k, mul(way, l)); s.push(limb(A, k, add(add(k, mul(way, l * 0.5)), [0, r * 0.55, 0]), add(b, [0, -r * 0.10, 0]), r * 0.92, r * 0.86, r, { k: 0.005 })); parts.push(tube(NAIL, [add(b, [0, r * 0.62, r * 0.4]), add(add(b, mul(way, r * 0.8)), [0, r * 0.50, 0]), add(add(b, mul(way, r * 1.9)), [0, -r * 0.05, 0])], [r * 0.72, r * 0.74, r * 0.45], 6, { flat: 0.3, up: [0, 1, 0] })); }
	s.push(shape(A, (x, y, z) => y - G - 0.001, [-0.2, -0.4, -0.3], [0.2, G + 0.02, 0.2], { cut: true, k: 0.005 }));
	parts.push(skin(s, 0.0050, { ink: 0.007 }));
	for (let i = 0; i < 12; i++) parts.push(lock(FUZZ, [(rnd() - 0.5) * 0.03, -0.150 - rnd() * 0.014, -0.030 - rnd() * 0.04], norm([(rnd() - 0.5) * 1.4, 0.5, -1]), 0.014, 0.0009, [0, -0.6, -1], { n: 2, sides: 3 }));
	return join(parts, { size: SIZE, pivot: [0, -0.160, 0.004] });
}
function stick() {   // (a branch he broke off: crooked, a fork at its top, a wrap of vine where he holds it; taller than him)
	reseed(71);
	const W = { kind: 5, bump: p => 0.0016 * (n3(p, 60) - 0.5), col: (p, n, i) => tint(lerp([0.17, 0.095, 0.06], [0.40, 0.25, 0.13], step(0.4, 0.9, i.out)), 0.75 + 0.5 * n3([p[0], p[1] * 0.2, p[2]], 90)), uv: p => [Math.atan2(p[0], p[2]) * 0.01, p[1]] };
	const s = [limb(W, [0.012, 0.26, 0.004], [0.004, 0.08, -0.006], [0, -0.06, 0], 0.0125, 0.0115, 0.0105, { k: 0.01 }), limb(W, [0, -0.06, 0], [0.014, -0.20, 0.004], [-0.004, -0.420, 0], 0.0105, 0.0100, 0.0085, { k: 0.01 }), limb(W, [0.012, 0.255, 0.004], [0.026, 0.31, 0.010], [0.056, 0.365, -0.004], 0.0125, 0.0100, 0.0050, { k: 0.012 }), limb(W, [0.012, 0.255, 0.004], [-0.010, 0.31, -0.004], [-0.018, 0.355, -0.020], 0.0115, 0.0085, 0.0045, { k: 0.012 }), ball(W, [0.012, 0.250, 0.0], 0.0185, { k: 0.014 })];
	for (let i = 0; i < 12; i++) { const y = 0.18 - i * 0.045, a = i * 2.3; s.push(ball(W, [0.006 + Math.sin(a) * 0.009, y, Math.cos(a) * 0.009], 0.0065, { k: 0.008 })); }
	return join([skin(s, 0.0050), wind(VINE, 0.075, y => 0.0125, 5, 0.0080, { r: 0.0036 }), leaf(LEAF, [0.036, 0.325, 0.008], norm([0.8, 0.5, 0.3]), [0, 1, 0], 0.045, 0.013), leaf(LEAF, [0.022, 0.300, 0.008], norm([0.6, 0.2, 0.9]), [0, 1, 0], 0.038, 0.012)], { size: SIZE });
}
module.exports = { SIZE, J, LEN, pieces: { head, body, arm, forearm: () => forearm(false), grip: () => forearm(true), thigh, shin: () => shin(false), foot: () => shin(true), stick } };
