// Potluck's sack: one skin of cloth with a rope round its neck, in three shapes: lying flat (the mesh itself: what's left of it when it's dead), "thin" (almost
// empty) and "fat" (full). It is laid out as cloth is: round it goes across the sheet, from the knot down to its bottom goes down it, so the shader knows where on the
// cloth it is (assets/shaders/comic/drawn_sack.gdshader). The sheet holds two drawings, fat above, thin below. Metres; its front is -Z, up is Y, the floor is 0.
//   bash tools/bodies/potluck_sack.sh
const fs = require('fs'), path = require('path');
const { png } = require('../comic/sheet.js');
const RAD = Math.PI / 180, TAU = Math.PI * 2, HERE = path.join(__dirname, '../..');
const clamp = (x, a, b) => Math.min(Math.max(x, a), b), mix = (a, b, t) => a + (b - a) * t, step = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }, bump = (d, w) => Math.exp(-(d * d) / (w * w));
const turn = (a, b) => { let d = (a - b) % 360; if (d > 180) d -= 360; if (d < -180) d += 360; return d; };
let seed = 41; const rnd = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
const h2 = (x, y) => { const s = Math.sin(x * 127.1 + y * 311.7) * 43758.5453; return s - Math.floor(s); };
const noise = (x, y) => { const i = Math.floor(x), j = Math.floor(y), f = x - i, g = y - j, a = f * f * (3 - 2 * f), b = g * g * (3 - 2 * g); return mix(mix(h2(i, j), h2(i + 1, j), a), mix(h2(i, j + 1), h2(i + 1, j + 1), a), b); };
const COLS = 56, KNOT = 0.16, END = 0.94;   // (of the sheet: the knot is above KNOT, the rope below END)

// ---- its outline, from the rope (q = 0) to the middle of its bottom (1): [q, how wide, how high]
const FAT = [[0, .125, 1.74], [.07, .23, 1.655], [.16, .47, 1.53], [.27, .72, 1.335], [.38, .91, 1.09], [.50, 1.02, .81], [.62, 1.07, .53], [.72, 1.03, .28], [.80, .90, .09], [.87, .64, .012], [.94, .31, 0], [1, 0, 0]];
const THIN = [[0, .115, 1.60], [.07, .17, 1.51], [.16, .235, 1.34], [.27, .285, 1.12], [.38, .325, .88], [.50, .38, .61], [.62, .47, .36], [.72, .60, .17], [.80, .67, .06], [.87, .52, .012], [.94, .28, 0], [1, 0, 0]];
const FLAT = [[0, .12, .20], [.07, .20, .165], [.16, .40, .14], [.27, .62, .125], [.38, .82, .115], [.50, 1.00, .10], [.62, 1.14, .075], [.70, 1.20, .035], [.77, 1.14, .008], [.87, .74, .006], [.94, .36, .006], [1, 0, .006]];
const at = (list, q) => { let i = 0; while (i < list.length - 2 && q > list[i + 1][0]) i++; const [a, b, c, d] = [list[Math.max(i - 1, 0)], list[i], list[i + 1], list[Math.min(i + 2, list.length - 1)]], t = clamp((q - b[0]) / (c[0] - b[0]), 0, 1), h = c[0] - b[0]; return [1, 2].map(k => { const m0 = i ? (c[k] - a[k]) / (c[0] - a[0]) : (c[k] - b[k]) / h, m1 = i < list.length - 2 ? (d[k] - b[k]) / (d[0] - b[0]) : (c[k] - b[k]) / h; return (2 * t ** 3 - 3 * t * t + 1) * b[k] + (t ** 3 - 2 * t * t + t) * h * m0 + (3 * t * t - 2 * t ** 3) * c[k] + (t ** 3 - t * t) * h * m1; }); };
// The tuft over the rope: three floppy ends of cloth, folded shut on top. [p, how wide, how high over the rope]
const TUFT = [[0, 0, .24], [.14, .11, .33], [.32, .27, .42], [.50, .385, .39], [.66, .37, .25], [.80, .26, .12], [.91, .16, .04], [1, .125, 0]];

// ---- what's uneven about it
const LUMPS = [[112, .92, .36, .20], [-78, .56, .44, .17], [28, .46, .36, .12], [196, .74, .42, .14], [-142, 1.10, .30, .12], [-22, 1.16, .30, .08], [70, .28, .30, .10]];   // what's in it: [degrees, how high, how big, how far out]
const CORNERS = [[97, .10], [-104, .13]];   // the two corners of a sack: [degrees, how high]
const GATHERS = [[-9, .34], [21, .20], [48, .42], [80, .24], [109, .36], [141, .22], [171, .40], [203, .24], [232, .44], [262, .20], [291, .38], [322, .25]];   // folds from the rope down when it's full: [degrees, how far down]
const FOLDS = [[4, .92], [37, .70], [66, 1.0], [101, .78], [131, .96], [163, .72], [196, 1.0], [226, .76], [259, .95], [292, .74], [327, .98]];   // folds all the way down when it's empty: [degrees, how deep]
const ROUND = [[22, .13], [71, .10], [128, .22], [171, .12], [212, .24], [248, .15], [291, .23], [338, .14]];   // folds that run out from its tied end when it lies there: [degrees, how high]
const FALLEN = [.46, .20];   // its tied end fell over there (to its right, to its back): so the folds don't run out from its middle like a flower
const bent = (d, q) => d + 7 * Math.sin(q * 6 + d * .05) + 4 * Math.sin(q * 15 + d);   // (no fold is a straight line)
const crease = (deg, d, w) => Math.exp(-Math.abs(turn(deg, d)) / w);

function fat(deg, q) {
	let [r, y] = at(FAT, q); const a = deg * RAD;
	for (const [d, h, w, k] of LUMPS) r += k * bump(turn(deg, d) * RAD * Math.max(r, .4), w) * bump(y - h, w) * step(.98, .80, q);
	for (const [d, h] of CORNERS) { const k = bump(turn(deg, d), 13) * bump(y - h, .15) * step(.93, .80, q); r += .30 * k; y += .05 * k; }
	for (const [d, l] of GATHERS) { const e = step(l, l * .25, q); r *= 1 - .34 * e * crease(deg, bent(d, q), 5) + .06 * e * bump(Math.abs(turn(deg, bent(d, q))) - 13, 7); }
	return [r * Math.sin(a) + .12 - .26 * step(.3, 1.7, y), y, -r * Math.cos(a) * .95];
}
// (its top has nothing left to hold it up: from BENDS on it hangs over to one side, further and further)
const BENDS = .42, OVER = 112, HANGS = []; { let [, y0] = at(THIN, BENDS), l = 0, x = 0, y = y0; for (let i = 0; i <= 100; i++) { const q = BENDS * (1 - i / 100), h = at(THIN, q)[1], a = OVER * Math.pow((h - y0) / (at(THIN, 0)[1] - y0), 1.5) * RAD; x += Math.sin(a) * (h - y0 - l); y += Math.cos(a) * (h - y0 - l); l = h - y0; HANGS.push([x, y, a]); } }
const hangs = q => { const i = clamp(1 - q / BENDS, 0, 1) * 100, a = HANGS[Math.floor(i)], b = HANGS[Math.ceil(i)]; return a.map((v, k) => mix(v, b[k], i - Math.floor(i))); };
function thin(deg, q) {
	let [r, y] = at(THIN, q); const a = deg * RAD, low = step(.55, .75, q);
	for (const [d, k] of FOLDS) { const c = bent(d, q); r *= 1 - .30 * k * crease(deg, c, 7) * step(1, .85, q) + .11 * bump(Math.abs(turn(deg, c)) - 16, 8); }
	r *= 1 + .16 * low * Math.sin(a * 3 + 1) + .10 * low * Math.sin(a * 5); y += .05 * low * (1 + Math.sin(a * 7)) * step(1, .82, q);
	for (const [d, h] of CORNERS) r += .20 * bump(turn(deg, d), 14) * bump(y - h, .12) * step(.93, .80, q);
	const [x, h, over] = q < BENDS ? hangs(q) : [0, y, 0], side = r * Math.sin(a) * .92;
	return [side * Math.cos(over) + x - .10, h - side * Math.sin(over), -r * Math.cos(a) * 1.06 + .05 * Math.sin(q * 12)];
}
function flat(deg, q) {
	let [r, y] = at(FLAT, q); const a = deg * RAD, over = step(.74, .62, q);
	const rim = 1 + .06 * Math.sin(a * 2 + 1) + .09 * Math.sin(a * 3 + 2) + .05 * Math.sin(a * 5) + .24 * CORNERS.reduce((s, [d]) => s + bump(turn(deg, d), 12), 0);
	for (const [d, h] of ROUND) y += h * over * step(.04, .30, q) * (.6 + .4 * Math.sin(q * 17 + d)) * Math.exp(-Math.abs(turn(deg, d + 14 * Math.sin(q * 5 + d))) / 6.5);
	const top = step(.62, .04, q);
	return [r * rim * Math.sin(a) * 1.14 + .05 + FALLEN[0] * top, y, -r * rim * Math.cos(a) * .84 + FALLEN[1] * top];
}
const tilt = (p, about, z, x) => { const [cz, sz, cx, sx] = [Math.cos(z * RAD), Math.sin(z * RAD), Math.cos(x * RAD), Math.sin(x * RAD)], a = [p[0] * cz + p[1] * sz, -p[0] * sz + p[1] * cz, p[2]], b = [a[0], a[1] * cx - a[2] * sx, a[1] * sx + a[2] * cx]; return b.map((v, i) => v + about[i]); };   // (over to its right by z, to its back by x)
const SHAPES = {
	flat: { body: flat, neck: p => { const q = tilt(p, [FALLEN[0] + .11, .20, FALLEN[1] + .05], 80, 22); return [q[0], Math.max(.075 + (q[1] - .20) * .20, .012), q[2]]; } },   // (it flopped over, and lies there as flat as the rest)
	thin: { body: thin, neck: p => tilt(p, [HANGS[100][0] - .10, HANGS[100][1], 0], OVER, -6) },
	fat: { body: fat, neck: p => tilt(p, [-.14, 1.74, 0], -17, 4) },
};
// a place on it, in one of its shapes: s < 0 is the tuft (from its middle -1 to the rope 0), s >= 0 the sack
function place(how, deg, s) {
	const a = deg * RAD, S = SHAPES[how];
	if (s < 0) {
		const p = 1 + s, [r0, y0] = at(TUFT, p), lobe = Math.cos((deg - 20) * 3 * RAD), e = step(0, .3, p) * step(1, .75, p), limp = how === 'thin' ? mix(1, .50, step(1, .6, p)) : 1, r = r0 * limp * (1 + e * ((how === 'thin' ? .16 : .34) * lobe - .22 * Math.exp(-(lobe + 1) * 6)));   // (empty, its ends hang down thin)
		return S.neck([r * Math.sin(a), y0 + .09 * lobe * e - .05 * e, -r * Math.cos(a)]);
	}
	const b = S.body(deg, s), e = step(.13, 0, s); if (e <= 0) return b;
	const [r, y] = at(FAT, s); return S.neck([r * Math.sin(a), y - 1.74, -r * Math.cos(a)]).map((v, i) => mix(b[i], v, e));
}

// ---- how far down the cloth each place is: its length when it's full, as a share of the sheet
const LONG = []; { let sum = 0, was = at(FAT, 0); for (let i = 0; i <= 400; i++) { const p = at(FAT, i / 400); sum += Math.hypot(p[0] - was[0], p[1] - was[1]); was = p; LONG.push(sum); } }
const METRES = LONG[400] / (END - KNOT), down = q => KNOT + LONG[Math.round(clamp(q, 0, 1) * 400)] / METRES;   // (METRES: this long is the whole sheet)
const toQ = v => { const l = (v - KNOT) * METRES; let i = 0; while (i < 400 && LONG[i] < l) i++; return i / 400; };
const toS = v => v < KNOT ? v / KNOT - 1 : toQ(v), highFat = y => { let b = 0, best = 9; for (let i = 0; i <= 380; i++) { const d = Math.abs(at(FAT, i / 400)[1] - y); if (d < best) { best = d; b = i / 400; } } return down(b); };

// ---- the mesh
function mesh() {
	const rows = [-1, -.90, -.76, -.62, -.49, -.36, -.23, -.11, 0]; for (let i = 1; i <= 29; i++) rows.push(toQ(KNOT + (END - KNOT) * i / 29));
	const o = { uv: [], c: [], i: [], flat: { p: [], n: [] }, thin: { p: [], n: [] }, fat: { p: [], n: [] } }, W = COLS + 1;
	const v = s => s < 0 ? KNOT * (1 + s) : down(s), sub = (a, b) => a.map((x, k) => x - b[k]), cross = (a, b) => [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]], norm = a => { const l = Math.hypot(...a) || 1; return a.map(x => x / l); };
	for (const s of rows) for (let k = 0; k < W; k++) {
		const deg = k / COLS * 360; o.uv.push(k / COLS, v(s)); o.c.push(0);
		for (const how of ['flat', 'thin', 'fat']) { o[how].p.push(place(how, deg % 360, s)); const h = .02, a = sub(place(how, deg + 3, s), place(how, deg - 3, s)), b = sub(place(how, deg, Math.min(s + h, .995)), place(how, deg, Math.max(s - h, -.995))); o[how].n.push(s === -1 ? norm(sub(place(how, 0, -.9), place(how, 0, -.5))) : s >= .999 ? [0, -1, 0] : norm(cross(b, a))); }
	}
	for (let j = 0; j < rows.length - 1; j++) for (let k = 0; k < COLS; k++) { const a = j * W + k, b = a + W; if (j > 0) o.i.push(a, b, a + 1); if (j < rows.length - 2) o.i.push(a + 1, b, b + 1); }
	// the rope: twice round the neck, and its two ends
	const rope = (pts, thick) => { const base = o.uv.length / 2, S = 5; let run = 0; pts.forEach((p, i) => { const t = norm(sub(pts[Math.min(i + 1, pts.length - 1)], pts[Math.max(i - 1, 0)])), x = norm(cross(t, [.01, 1, .02])), y = cross(x, t); if (i) run += Math.hypot(...sub(p, pts[i - 1])); for (let k = 0; k <= S; k++) { const a = k / S * TAU, n = x.map((c, m) => c * Math.cos(a) + y[m] * Math.sin(a)), q = p.map((c, m) => c + n[m] * thick * (i === 0 || i === pts.length - 1 ? .7 : 1)); o.uv.push(run / 2.6, END + .012 + k / S * (1 - END - .024)); o.c.push(.1); for (const how of ['flat', 'thin', 'fat']) { const put = SHAPES[how].neck, z = put([0, 0, 0]); o[how].p.push(put(q)); o[how].n.push(norm(sub(put(n), z))); } } }); for (let i = 0; i < pts.length - 1; i++) for (let k = 0; k < S; k++) { const a = base + i * (S + 1) + k, b = a + S + 1; o.i.push(a, a + 1, b, a + 1, b + 1, b); } };
	rope(Array.from({ length: 27 }, (_, i) => { const a = i / 26 * TAU * 2.05 + .4; return [Math.sin(a) * .165, -.055 + i / 26 * .11, -Math.cos(a) * .165]; }), .052);
	rope([[.05, 0, -.17], [.12, .03, -.25], [.19, -.04, -.31], [.24, -.16, -.37], [.29, -.27, -.47]], .042); rope([[-.02, 0, -.17], [-.09, .02, -.24], [-.16, -.06, -.29], [-.18, -.17, -.36]], .042);
	return o;
}

// ---- the drawing: a brush on the cloth. Places are [degrees, how far down the sheet]; how wide a stroke is, is in metres.
const W = 2048, H = 1024, REACH = .014;
class Sheet {
	constructor(how) {
		this.how = how; this.ink = new Float32Array(W * H).fill(-1); this.stain = new Float32Array(W * H).fill(-1); this.tone = new Float32Array(W * H); this.wide = [];
		for (let j = 0; j < H; j++) { let r = 0; for (let k = 0; k < 24; k++) { const a = place(how, k * 15, toS((j + .5) / H)), b = place(how, k * 15 + 15, toS((j + .5) / H)); r += Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); } this.wide.push(Math.max(r, .25)); }
	}
	stroke(pts, wide, to = this.ink) {
		for (let s = 0; s + 1 < pts.length; s++) {
			const [a, b] = [pts[s], pts[s + 1]], [wa, wb] = [wide[s], wide[s + 1]], R = Math.max(wa, wb) + REACH, y0 = Math.max(Math.floor((Math.min(a[1], b[1]) - R / METRES) * H), 0), y1 = Math.min(Math.ceil((Math.max(a[1], b[1]) + R / METRES) * H), H - 1);
			for (let y = y0; y <= y1; y++) {
				const g = this.wide[y], ax = a[0] / 360 * g, bx = b[0] / 360 * g, ay = a[1] * METRES, by = b[1] * METRES, dx = bx - ax, dy = by - ay, dd = dx * dx + dy * dy || 1e-9, py = (y + .5) / H * METRES;
				for (let x = Math.floor((Math.min(ax, bx) - R) / g * W); x <= Math.ceil((Math.max(ax, bx) + R) / g * W); x++) { const px = (x + .5) / W * g, t = clamp(((px - ax) * dx + (py - ay) * dy) / dd, 0, 1), v = wa + (wb - wa) * t - Math.hypot(px - ax - dx * t, py - ay - dy * t), i = y * W + ((x % W) + W) % W; if (v > to[i]) to[i] = v; }
			}
		}
	}
	// a line through these places, joined with curves, thickest where `shape` says (0..1 along it)
	line(pts, wide, shape = t => Math.pow(Math.sin(Math.PI * clamp(t, .02, .98)), .7), to) {
		const fine = []; for (let i = 0; i + 1 < pts.length; i++) for (let k = 0; k < 7; k++) { const t = k / 7, a = pts[Math.max(i - 1, 0)], b = pts[i], c = pts[i + 1], d = pts[Math.min(i + 2, pts.length - 1)]; fine.push([0, 1].map(j => .5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3))); } fine.push(pts[pts.length - 1]);
		const s = rnd() * 50; this.stroke(fine, fine.map((p, i) => wide * shape(i / (fine.length - 1)) * (.75 + .5 * noise(s, i * .4))), to);
	}
	down(d, v0, v1, wide, shape, wob = bent) { this.line(Array.from({ length: 9 }, (_, i) => { const v = mix(v0, v1, i / 8); return [wob(d, toQ(v)), v]; }), wide, shape); }
}
const tail = t => Math.pow(1 - t, .7), whole = () => 1;

function drawn(how) {
	seed = 41; const s = new Sheet(how), isFat = how === 'fat', perDeg = v => 360 / s.wide[clamp(Math.round(v * H), 0, H - 1)];
	// flat tones, big and calm: one lit shoulder, one dark side, and what each fold and lump casts
	const GX = 256, GY = 128, grid = new Float32Array((GX + 1) * (GY + 1)), L = [-.45, .72, -.52];
	const nor = (deg, v, e) => { const a = place(how, deg + e, toS(v)), b = place(how, deg - e, toS(v)), c = place(how, deg, toS(Math.min(v + e / 500, .935))), d = place(how, deg, toS(Math.max(v - e / 500, .004))), x = a.map((q, i) => q - b[i]), y = c.map((q, i) => q - d[i]), n = [y[1] * x[2] - y[2] * x[1], y[2] * x[0] - y[0] * x[2], y[0] * x[1] - y[1] * x[0]], l = Math.hypot(...n) || 1; return n.map(q => q / l); };
	for (let j = 0; j <= GY; j++) for (let i = 0; i <= GX; i++) { const v = clamp(j / GY, .01, .93), deg = i / GX * 360, n = nor(deg, v, 3), m = nor(deg, v, 28), dot = q => q[0] * L[0] + q[1] * L[1] + q[2] * L[2]; const wave = (noise(i * .11 + 5, j * .16) - .5) * .22, dark = m[0] * .74 - m[1] * .42 + m[2] * .52 + wave; grid[j * (GX + 1) + i] = .52 + (isFat ? .30 : .55) * (dot(n) - dot(m)) - .34 * step(.44, .62, dark) * (isFat ? 1 : .6) + .30 * step(.80, .92, dot(m) + wave * .5) * (isFat ? 1 : .4) - .34 * bump(v - KNOT, .035); }
	for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const u = x / W * GX, v = y / H * GY, i = Math.floor(u), j = Math.floor(v), f = u - i, g = v - j, q = (a, b) => grid[b * (GX + 1) + a]; s.tone[y * W + x] = mix(mix(q(i, j), q(i + 1, j), f), mix(q(i, j + 1), q(i + 1, j + 1), f), g); }
	// the tuft: a deep line between its three ends, a few that run up from the rope
	for (const d of [80, 200, 320]) s.line([[d, KNOT * .97], [d + 3, KNOT * .7], [d - 3, KNOT * .4], [d, KNOT * .1]], .026, t => 1 - .55 * t);
	for (const [d, l] of [[20, .5], [-6, .30], [44, .34], [140, .5], [116, .28], [166, .36], [260, .5], [236, .32], [286, .28]]) s.line([[d, KNOT * .96], [d + 2, KNOT * (1 - l * .5)], [d + 5, KNOT * (1 - l)]], .017, tail);
	if (isFat) {
		for (const [d, l] of GATHERS) s.down(d, KNOT + .012, down(l), .019 + l * .012, tail);
		for (const [d, h, w, side] of [[112, .92, .36, 1], [-86, .56, .44, -1], [196, .74, .42, 1]]) { const v = highFat(h); s.line([[-.9, .30], [-.62, .66], [-.2, .90], [.25, .94]].map(([x, y]) => [d + side * x * w * perDeg(v), v + y * w / METRES]), .021, t => Math.pow(1 - t, .5) * Math.pow(clamp(t * 6, 0, 1), .6)); }   // (what's in it hangs down in the cloth: a hook under the biggest lumps)
		for (const [d, l, up] of [[-48, 40, .02], [12, 52, .0], [76, 34, .015], [138, 48, .01], [214, 44, .02], [262, 30, .0]]) { const v = highFat(.13) - up; s.line([[d, v - .022], [d + l * .3, v + .004], [d + l * .7, v + .008], [d + l, v - .016]], .021); }   // (it sags on the floor)
	} else {
		for (const [d, k] of FOLDS) { s.down(d, KNOT + .01, down(.60 + .26 * k), .015 + .014 * k, t => Math.pow(Math.sin(Math.PI * clamp(.12 + t * .86, 0, 1)), .6)); if (k > .9) s.down(d + 14, down(.18), down(.42 + .1 * k), .010); }
		for (const [d, l, q] of [[-60, 70, .66], [20, 60, .70], [95, 75, .65], [180, 66, .69], [250, 48, .74], [-20, 44, .80], [140, 54, .79]]) { const v = down(q); s.line([[d, v - .012], [d + l * .3, v + .010], [d + l * .65, v + .004], [d + l, v - .014]], .017); }
	}
	// its seam, sewn up with big crude stitches
	s.down(152, KNOT + .02, .87, .007, t => Math.min((1 - t) * 8, 1)); for (let v = .24, k = 0; v < .84; v += .034, k++) { const d = bent(152, toQ(v)), l = .062 + .016 * rnd(); s.stroke([[d - l * perDeg(v), v + .004 * (rnd() - .5)], [d + l * perDeg(v), v + .007 * (rnd() - .5)]], [.013, .010]); }
	// coarse cloth: in two places, far from each other, the threads show, crossing, no two alike: [degrees, how high, threads across, threads down, how far apart, how they lean]
	for (const [d, y, n, m, gap, slope] of [[74, 1.16, 3, 4, .052, .16], [-128, .52, 4, 2, .046, -.10]]) { const v0 = highFat(y), k = perDeg(v0), put = (x, y, w) => s.line([[d + (x[0] - slope * y[0]) * k, v0 + (y[0] + slope * x[0]) / METRES], [d + (x[1] - slope * y[1]) * k, v0 + (y[1] + slope * x[1]) / METRES]], w, t => 1 - .4 * t); for (let i = 0; i < n; i++) { const o = (i - (n - 1) / 2) * gap; put([-gap * m * (.5 + .3 * rnd()), gap * m * (.5 + .3 * rnd())], [o, o], .010); } for (let i = 0; i < m; i++) { const o = (i - (m - 1) / 2) * gap; put([o, o], [-gap * n * (.5 + .35 * rnd()), gap * n * (.5 + .35 * rnd())], .010); } }
	// what soaked through: all of its bottom at the front, up to its middle, and a small stain on its other side; both run
	const w = isFat ? 1 : .8, runs = (d, y, l, wide) => { const v = highFat(y), n = 6, side = (rnd() - .5) * 5; s.stroke(Array.from({ length: n + 1 }, (_, i) => [d + side * Math.sin(i * 1.1), v + l * i / n / METRES]), Array.from({ length: n + 1 }, (_, i) => wide * w * (i === n ? 1.25 : mix(2.2, .72, step(0, .45, i / n)))), s.stain); };
	for (let d = -92; d <= 66; d += 2) { const e = step(-92, -58, d) * step(66, 34, d), y = .02 + e * (.30 + .34 * bump(turn(d, -22), 26) + .20 * noise(d * .055, 4)), r = .035 + .05 * noise(d * .11, 9); s.stroke([[d, highFat(Math.max(y, .02))], [d, END]], [r, r], s.stain); }
	for (let i = 0; i < 6; i++) { const v = highFat(.92); s.stroke([[164 + (rnd() - .5) * 8, v + (rnd() - .5) * .03], [166, v]], [.09 * w, .11 * w], s.stain); } runs(162, .88, .46, .040); runs(170, .90, .30, .030);
	// the rope: twisted
	for (let x = -4; x < 100; x++) s.line([[x * 3.6, END + .018], [x * 3.6 + 2.6, .97], [x * 3.6 + 4.6, .992]], .011, whole);
	for (const v of [END + .012, .9985]) s.stroke([[-2, v], [362, v]], [.006, .006]);
	return s;
}

// ---- what presses out from inside: three pictures side by side, a hand, a face, another hand. Red: the lines, green: how far in from its edge (.5 = the edge),
// blue: how far out the cloth is there, soft, as cloth goes over it
function presses() {
	const N = 256, many = 3, buf = Buffer.alloc(N * many * N * 3), cap = (p, [a, b, r0, r1]) => { const d = [b[0] - a[0], b[1] - a[1]], t = clamp(((p[0] - a[0]) * d[0] + (p[1] - a[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1] || 1e-9), 0, 1); return Math.hypot(p[0] - a[0] - d[0] * t, p[1] - a[1] - d[1] * t) - mix(r0, r1, t); };
	const blend = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.min(a, b) - h * h * k * .25; };
	// each: the parts that touch the cloth ([a place, a place, how thick at each]; up is up), the lines on it, and what is hollow in it
	const finger = (x, y, deg, long, bend, r) => { const a = deg * RAD, b = (deg + bend) * RAD, k = [x + Math.sin(a) * long * .55, y - Math.cos(a) * long * .55]; return [[[x, y], k, r * 1.04, r * .94], [k, [k[0] + Math.sin(b) * long * .45, k[1] - Math.cos(b) * long * .45], r * .98, r * .90]]; };
	const HAND = [[[-.02, .10], [.0, .19], .125, .11], [[-.085, .03], [.075, .02], .062, .062], ...finger(-.115, .03, -33, .27, -6, .040), ...finger(-.045, -.02, -11, .335, 2, .043), ...finger(.035, -.02, 8, .335, 5, .043), ...finger(.10, .02, 28, .29, 10, .040), ...finger(.08, .16, 66, .25, -22, .046)];
	const CLAW = [[[.03, .11], [.01, .20], .12, .10], [[.095, .04], [-.06, .02], .062, .060], ...finger(.13, .05, 47, .25, 24, .040), ...finger(.065, -.01, 19, .33, 16, .043), ...finger(-.015, -.02, -4, .32, -12, .043), ...finger(-.085, .02, -30, .27, -26, .040), ...finger(-.07, .15, -72, .24, 30, .046)];
	const FACE = [[[0, -.13], [.012, .15], .235, .165], [[.012, .15], [.018, .25], .15, .115]], EYES = [[[-.135, -.105], [-.070, -.085], .044, .062], [[.140, -.090], [.076, -.080], .050, .058]], MOUTH = [[[.012, .115], [.020, .245], .060, .082]], NOSE = [[[-.012, -.02], [-.030, .035], .010, .017], [[.012, .042], [.034, .038], .012, .010]];
	const PALM = [[[-.085, .115], [-.01, .075], .006, .009], [[-.01, .075], [.075, .085], .009, .004], [[-.06, .21], [.02, .15], .004, .008]], mirror = l => l.map(([a, b, r, q]) => [[-a[0], a[1]], [-b[0], b[1]], r, q]), CHEEKS = [[[-.165, .035], [-.105, .135], .005, .010], [[.180, .040], [.130, .140], .005, .010], [[-.17, -.20], [-.07, -.165], .006, .012], [[.175, -.185], [.085, -.160], .006, .012]];
	[[HAND, [], PALM], [FACE, [...EYES, ...MOUTH], [...NOSE, ...CHEEKS]], [CLAW, [], mirror(PALM)]].forEach(([parts, hollow, lines], f) => { for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
		const p = [(x + .5) / N - .5, (y + .5) / N - .5], least = l => l.reduce((d, c) => Math.min(d, cap(p, c)), 9); let d = 9; for (const c of parts) d = blend(d, cap(p, c), .030);
		const ang = Math.atan2(p[1], p[0]), r = Math.hypot(...p), edge = step(.5, .43, Math.max(Math.abs(p[0]), Math.abs(p[1]))), deep = least(hollow);
		const high = (step(.13, -.07, d) * .70 + step(.26, .0, d) * .30) * edge * (1 - .55 * step(.05, -.04, deep));
		const under = .5 + .5 * Math.cos(ang - 1.15);   // (its outline is thick on its dark side: below, to its right)
		let ink = Math.max(.0065 + .011 * under - Math.abs(d - .004), -deep, -least(lines));
		const rays = 7, k = ang / TAU * rays + .35 * Math.sin(ang * 2 + f), i = Math.round(k), off = Math.abs(k - i) / rays * TAU * r, long = .06 + .07 * h2(i + 9, f + 3); if (d > .02) ink = Math.max(ink, (.0085 * Math.max(1 - (d - .02) / long, 0)) - off);   // (the cloth pulled tight round it)
		const o = (y * N * many + f * N + x) * 3, b = v => clamp(Math.round(v * 255), 0, 255); buf[o] = b((clamp(ink / REACH, -1, 1) * .5 + .5) * edge); buf[o + 1] = b((clamp(-d / .07, -1, 1) * .5 + .5) * edge); buf[o + 2] = b(high);
	} });
	return [N * many, N, buf];
}

const DIR = process.argv[2], put = (name, w, h, rgb) => { const file = path.join(HERE, 'assets/textures/comic', name + '.png'); png(file, w, h, rgb); if (!fs.existsSync(file + '.import')) fs.writeFileSync(file + '.import', `[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://assets/textures/comic/${name}.png"\n\n[params]\n\ncompress/mode=2\ncompress/high_quality=true\nmipmaps/generate=true\ndetect_3d/compress_to=0\n`); };
const m = mesh(), sheet = Buffer.alloc(W * H * 2 * 3), num = l => l.flat().map(x => +x.toFixed(5));
['fat', 'thin'].forEach((how, k) => { const s = drawn(how), b = v => clamp(Math.round((clamp(v / REACH, -1, 1) * .5 + .5) * 255), 0, 255); for (let i = 0; i < W * H; i++) { const o = (k * W * H + i) * 3; sheet[o] = b(s.ink[i]); sheet[o + 1] = b(s.stain[i]); sheet[o + 2] = clamp(Math.round(s.tone[i] * 255), 0, 255); } });
put('potluck_sack', W, H * 2, sheet); put('potluck_press', ...presses());
// (for the rig: how wide and how high it is, each so far down the cloth, fat and thin; and where its middle is there)
const lie = Array.from({ length: 49 }, (_, i) => { const v = mix(KNOT, END, i / 48), q = toQ(v); return [v, ...['fat', 'thin'].flatMap(how => { const ps = Array.from({ length: 24 }, (_, k) => place(how, k * 15, q)), mid = k => ps.reduce((a, p) => a + p[k], 0) / 24; return [mid(0), mid(1), mid(2), ps.reduce((a, p) => a + Math.hypot(p[0] - mid(0), p[2] - mid(2)), 0) / 24]; })]; });
fs.writeFileSync(path.join(DIR, 'sack.json'), JSON.stringify({ uv: num(m.uv), c: m.c, i: m.i, metres: METRES, lie: lie.map(num), ...Object.fromEntries(['flat', 'thin', 'fat'].map(h => [h, { p: num(m[h].p), n: num(m[h].n) }])) }));
console.log(`sack: ${m.i.length / 3} triangles, ${m.uv.length / 2} points, the sheet is ${METRES.toFixed(3)} m long`);
