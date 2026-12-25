// Draws ink on all of you, as you're seen from behind (third person) and as friends see you: the brush of hands.js, held further away, so its lines are as
// thick on your screen as an enemy's. And the folds of your coat, a sheet of their own that goes round and round.
//   node tools/comic/drawings/body.js <folder with unwrap_body.gd's raw numbers> [body] [folds]
const path = require('path'), fs = require('fs'), { Piece, png, V, clamp, mix, step, noise, h3, rnd, start } = require('./draw.js'), { metal } = require('./hands.js');
const RAW = process.argv[2], ONLY = process.argv.slice(3), OUT = path.join(process.env.OUT, 'you'), BIG = 1.35;
fs.mkdirSync(OUT, { recursive: true });

// What he's made of (unwrap_body.gd, KINDS): armour, alloy, steel, dark, boot, leather, rubber, suit, vest.
const STUFF = {
	0: { round: 0.34 }, 1: { up: 0.06, round: 0.42 }, 2: { round: 0.36 }, 3: { dark: 0.12, shine: 0.6 },
	4: { round: 0.44, brush: 0.30, soft: true, up: 0.02 }, 5: { soft: true, brush: 0.30 }, 6: { soft: true, brush: 0.16, shut: 0.3 }, 7: { soft: true, under: 0.55, round: 0.48 }, 8: { soft: true, under: 0.40, round: 0.44 },
};
function body() {
	return metal('whole_body', { big: BIG, kinds: 15, limbs: 2, light: [-0.25, 0.55, 0.62], stuff: STUFF, thin: 0.0032, apart: 0.017, long: 0.045, scratches: 40, shines: 0.6,
		piece: () => new Piece('whole_body', { raw: RAW, out: OUT, big: BIG, fine: 0.045, all: true }) });
}

// Folds: across the sheet is round him (it goes round), down is down the cloth. Black wedges that start thick where the cloth is gathered and run out downwards, others that
// come up from the hem; pale edges next to some. Red = ink (how far inside a line), green = the strokes light breaks up into, blue = which paint.
function folds() {
	const W = 1024, H = 1024, ink = new Float32Array(W * H).fill(-1), pale = new Float32Array(W * H).fill(-1), REACH = 0.010;   // (one = the whole sheet)
	const put = (to, pts, wide) => { for (let s = 0; s + 1 < pts.length; s++) { const a = pts[s], b = pts[s + 1], R = Math.max(wide[s], wide[s + 1]) + REACH, dx = b[0] - a[0], dy = b[1] - a[1], dd = dx * dx + dy * dy || 1e-9;
		for (let y = Math.max(0, Math.floor((Math.min(a[1], b[1]) - R) * H)); y <= Math.min(H - 1, Math.ceil((Math.max(a[1], b[1]) + R) * H)); y++) for (let x = Math.floor((Math.min(a[0], b[0]) - R) * W); x <= Math.ceil((Math.max(a[0], b[0]) + R) * W); x++) {
			const px = (x + 0.5) / W - a[0], py = (y + 0.5) / H - a[1], t = clamp((px * dx + py * dy) / dd, 0, 1), d = mix(wide[s], wide[s + 1], t) - Math.hypot(px - dx * t, py - dy * t), i = y * W + ((x % W) + W) % W; if (d > to[i]) to[i] = d; } } };
	const bend = (x, y) => (noise(x * 3 + 5, y * 2.2, 1) - 0.5) * 0.05 + (noise(9, y * 5, x * 7) - 0.5) * 0.018;
	const fold = (to, x, y0, long, wide, shape) => { const N = 26, pts = [], w = []; for (let k = 0; k <= N; k++) { const t = k / N, y = y0 + long * t; pts.push([x + bend(x, y), y]); w.push(wide * shape(t)); } put(to, pts, w); };
	const down = t => Math.pow(1 - t, 0.8) * (0.75 + 0.25 * Math.sin(t * 9)), up = t => Math.pow(t, 1.4), both = t => Math.pow(Math.sin(Math.PI * clamp(t, 0.02, 0.98)), 0.8);
	const MANY = 13; for (let i = 0; i < MANY; i++) {
		const x = (i + 0.5 + (rnd() - 0.5) * 0.55) / MANY, big = 0.55 + rnd() * 0.75;
		fold(ink, x, -0.03, 0.40 + rnd() * 0.45, 0.0105 * big, down);                                    // gathered at his waist
		if (rnd() < 0.8) fold(ink, x + 0.022 + rnd() * 0.02, 0.45 + rnd() * 0.25, 0.60, 0.0140 * big, up);   // up from the hem
		if (rnd() < 0.7) fold(pale, x - 0.016 - 0.006 * rnd(), 0.05 + rnd() * 0.25, 0.30 + rnd() * 0.35, 0.0042, both);
		for (let k = 0; k < 3; k++) if (rnd() < 0.6) fold(ink, x + (0.013 + 0.010 * k) * (rnd() < 0.5 ? 1 : -1), -0.02 + rnd() * 0.5, 0.10 + rnd() * 0.22, 0.0034, both);   // thin ones beside it
	}
	const out = Buffer.alloc(W * H * 3), clean = v => clamp(Math.round((clamp(v / REACH, -1, 1) * 0.5 + 0.5) * 255), 0, 255), turn = (x, f) => mix(f(x), f(x - 1), step(0.9, 1, x));   // (its last tenth goes over into its beginning)
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
		const i = y * W + x, u = x / W, v = y / H, soft = turn(u, a => noise(a * 9 + 20, v * 1.6, 3) * 0.65 + noise(a * 26 + 40, v * 3.4, 8) * 0.35);
		out[i * 3] = clean(ink[i]); out[i * 3 + 1] = clamp(Math.round(255 * (0.5 + 0.9 * (turn(u, a => noise(a * 60 + 90, v * 5, 5)) - 0.5))), 0, 255);
		out[i * 3 + 2] = clamp(Math.round(255 * Math.max(0.50 + (soft - 0.5) * 0.75, pale[i] > 0 ? 0.9 : 0)), 0, 255);
	}
	png(path.join(OUT, 'folds.png'), W, H, out);
	return MANY + ' folds';
}
const HOW = { body, folds };
for (const name of ONLY.length ? ONLY : Object.keys(HOW)) { start(name); const t = Date.now(), said = HOW[name](); console.log(name, said, Date.now() - t, 'ms'); }
