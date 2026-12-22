// The chapel of the VOW: a hall 36 by 90 m whose vault is held up by ribs (real ones, of something enormous), its walls smooth to run on,
// and up on both sides steep rows of pews for the dead guests (guests.js). Only what you see: what's solid is in scenes/enemies/rooms/chapel.tscn.
//   node tools/bodies/sculpt.js chapel <folder>, then save_meshes.gd. Metres; the altar is toward -Z, everything where it stands.
const { V, tube, spike, bez, join, rnd } = require('./sculpt.js');
const HALF = 18, END = 45, RAIL = 9, SPRING = 17, BAY = 10.5, C = 6, R = HALF + C, SQUASH = 0.5;
const vault = x => SPRING + SQUASH * Math.sqrt(Math.max(R * R - (Math.abs(x) + C) ** 2, 0));
const lerp = (a, b, t) => a + (b - a) * t, clamp = (x, a, b) => Math.min(Math.max(x, a), b), smooth = t => { t = clamp(t, 0, 1); return t * t * (3 - 2 * t); };
const jit = a => (rnd() - 0.5) * 2 * a;
const STONE = [1, 0.15, 0.5, 1];   // (level_stone: open, worn, how much is around it)

// A surface: f(u, v) -> point, facing `out` (a direction, or a point's own); col(u, v, p) -> its colour.
function grid(f, nu, nv, out, col = () => STONE, uv = null) {
	const m = { P: [], N: [], UV: [], C: [], idx: [], plain: true }, e = 1e-3;
	for (let j = 0; j <= nv; j++) for (let i = 0; i <= nu; i++) {
		const u = i / nu, v = j / nv, p = f(u, v), o = typeof out === 'function' ? out(p) : out;
		let n = V.cross(V.sub(f(Math.min(u + e, 1), v), f(Math.max(u - e, 0), v)), V.sub(f(u, Math.min(v + e, 1)), f(u, Math.max(v - e, 0))));
		n = V.len(n) > 1e-12 ? V.norm(n) : o; if (V.dot(n, o) < 0) n = V.mul(n, -1);
		m.P.push(p); m.N.push(n); m.UV.push(uv ? uv(u, v, p) : [u, v]); m.C.push(col(u, v, p));
	}
	const w = nu + 1;
	for (let j = 0; j < nv; j++) for (let i = 0; i < nu; i++) {
		const a = j * w + i, q = [a, a + 1, a + w, a + 1, a + w + 1, a + w];
		for (let t = 0; t < 6; t += 3) {
			const [x, y, z] = [q[t], q[t + 1], q[t + 2]], g = V.cross(V.sub(m.P[y], m.P[x]), V.sub(m.P[z], m.P[x]));
			m.idx.push(...(V.dot(g, m.N[x]) > 0 ? [x, z, y] : [x, y, z]));
		}
	}
	return m;
}
// A box; `cut` leaves faces out ('x-', 'y+'...). worn = its edges.
function box(a, b, col = STONE, cut = '') {
	const out = [], q = (f, n, w, h) => out.push(grid(f, Math.max(1, Math.round(w / 3)), Math.max(1, Math.round(h / 3)), n, () => col));
	const [x0, y0, z0] = a, [x1, y1, z1] = b, X = u => lerp(x0, x1, u), Y = u => lerp(y0, y1, u), Z = u => lerp(z0, z1, u);
	if (!cut.includes('x-')) q((u, v) => [x0, Y(v), Z(u)], [-1, 0, 0], z1 - z0, y1 - y0);
	if (!cut.includes('x+')) q((u, v) => [x1, Y(v), Z(u)], [1, 0, 0], z1 - z0, y1 - y0);
	if (!cut.includes('y-')) q((u, v) => [X(u), y0, Z(v)], [0, -1, 0], x1 - x0, z1 - z0);
	if (!cut.includes('y+')) q((u, v) => [X(u), y1, Z(v)], [0, 1, 0], x1 - x0, z1 - z0);
	if (!cut.includes('z-')) q((u, v) => [X(u), Y(v), z0], [0, 0, -1], x1 - x0, y1 - y0);
	if (!cut.includes('z+')) q((u, v) => [X(u), Y(v), z1], [0, 0, 1], x1 - x0, y1 - y0);
	return join(out);
}
const flat = m => Object.assign(m, { plain: true });
const BAYS = [-3.5, -2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5].map(k => k * BAY), LINES = [-4, -3, -2, -1, 0, 1, 2, 3, 4].map(k => k * BAY);

// A blind arch in every bay of the wall, pressed in a hand deep: 0..1 how far in, at (y, along from its middle).
const ARCH_W = 4.1, ARCH_Y = 3.6, ARCH_TOP = 7.3;
const archY = z => ARCH_Y + (ARCH_TOP - ARCH_Y) * Math.sqrt(Math.max(0, 1 - (Math.abs(z) / ARCH_W) ** 1.7));
const inArch = (y, z) => Math.abs(z) < ARCH_W && y < archY(z) ? smooth(Math.min((ARCH_W - Math.abs(z)) / 0.12, (archY(z) - y) / 0.12)) : 0;

function walls() {
	const parts = [];
	for (const s of [1, -1]) {
		for (const c of BAYS) {   // (the wall you run on)
			parts.push(grid((u, v) => { const z = c + (u - 0.5) * BAY, y = v * (RAIL - 0.9); return [s * (HALF + 0.14 * inArch(y, z - c)), y, z]; }, 42, 30, [-s, 0, 0],
				(u, v) => { const z = (u - 0.5) * BAY, y = v * (RAIL - 0.9), i = inArch(y, z); return [lerp(1, 0.55, i * (1 - smooth((archY(z) - y) / 1.2))) * lerp(0.45, 1, smooth(y / 0.9)), i > 0.05 && i < 0.95 ? 1 : 0.12, 0.5, 1]; }));
		}
		for (const z of [-END + 1.5, END - 1.5]) parts.push(grid((u, v) => [s * HALF, v * (RAIL - 0.9), z + (u - 0.5) * 3], 2, 4, [-s, 0, 0]));
		// the rail in front of the guests: its foot comes out of the wall, its top is flat
		const prof = [[0, RAIL - 0.95], [0.10, RAIL - 0.80], [0.30, RAIL - 0.62], [0.34, RAIL - 0.50], [0.34, RAIL - 0.10], [0.42, RAIL - 0.02], [0.42, RAIL + 0.10], [0.30, RAIL + 0.16], [-0.55, RAIL + 0.16], [-0.55, RAIL - 0.6]];
		for (let i = 0; i + 1 < prof.length; i++) {
			const [a, b] = [prof[i], prof[i + 1]], n = V.norm([-s * (b[1] - a[1]), -(b[0] - a[0]) * -1 * -1, 0]);
			const o = i < 2 ? [-s, -0.6, 0] : i === 6 ? [-s, 0.8, 0] : i === 7 ? [0, 1, 0] : i === 8 ? [s, 0, 0] : [-s, 0, 0];
			parts.push(grid((u, v) => [s * (HALF - lerp(a[0], b[0], v)), lerp(a[1], b[1], v), lerp(-END, END, u)], 45, 1, V.norm(o), () => [0.95, i >= 4 && i <= 6 ? 0.8 : 0.25, 0.5, 1]));
		}
		// behind the guests
		parts.push(grid((u, v) => [s * 23, lerp(RAIL, SPRING, v), lerp(-END, END, u)], 45, 5, [-s, 0, 0], () => [0.35, 0, 0.8, 1]));
		parts.push(grid((u, v) => [s * lerp(HALF, 23, v), SPRING - 0.1, lerp(-END, END, u)], 45, 2, [0, -1, 0], () => [0.3, 0, 0.8, 1]));
		// the arches they look out through
		for (const c of BAYS) {
			const top = z => SPRING - 0.4 - 1.9 * Math.pow(Math.abs(z) / 4.75, 2.4);
			parts.push(grid((u, v) => { const z = (u - 0.5) * 9.5; return [s * HALF, lerp(top(z), SPRING + 0.2, v), c + z]; }, 24, 2, [-s, 0, 0], (u, v) => [1, v < 0.3 ? 0.9 : 0.15, 0.5, 1]));
			parts.push(grid((u, v) => { const z = (u - 0.5) * 9.5; return [s * lerp(HALF, HALF + 0.9, v), top(z), c + z]; }, 24, 1, [0, -1, 0], (u, v) => [0.7, 0.3, 0.6, 1]));
		}
		for (const z of LINES) for (const o of [[-1, 0, 0], [0, 0, 1], [0, 0, -1]])   // (the piers between them)
			parts.push(o[2] === 0 ? grid((u, v) => [s * HALF, lerp(RAIL, SPRING + 0.2, v), z + (u - 0.5) * 1.0], 1, 4, [-s, 0, 0]) : grid((u, v) => [s * (HALF + u * 0.9), lerp(RAIL, SPRING, v), z + o[2] * 0.5], 1, 4, o, () => [0.6, 0.2, 0.6, 1]));
	}
	// both ends: the way out behind the altar has a pointed top
	for (const s of [1, -1]) {
		const z = s * END, door = s < 0;
		if (door) {
			for (const q of [1, -1]) parts.push(grid((u, v) => [q * lerp(DOOR, HALF + 0.2, u), lerp(0, RAIL, v), z], 8, 5, [0, 0, 1], (u, v) => [lerp(0.5, 1, smooth(v * 6)), 0.12, 0.5, 1]));
			parts.push(grid((u, v) => { const x = (u - 0.5) * 2 * DOOR; return [x, lerp(doorY(x), RAIL, v), z]; }, 24, 3, [0, 0, 1], (u, v) => [1, v < 0.2 ? 0.8 : 0.1, 0.5, 1]));
		} else parts.push(grid((u, v) => [lerp(-HALF - 0.2, HALF + 0.2, u), lerp(0, RAIL, v), z], 12, 5, [0, 0, -1], (u, v) => [lerp(0.5, 1, smooth(v * 6)), 0.12, 0.5, 1]));
		parts.push(grid((u, v) => { const x = lerp(-HALF, HALF, u); return [x, lerp(RAIL, vault(x) + 0.8, v), z]; }, 30, 10, [0, 0, -s]));
		for (const q of [1, -1]) parts.push(grid((u, v) => [q * lerp(HALF - 0.1, 23.1, u), lerp(RAIL - 0.5, SPRING + 0.3, v), z], 4, 6, [0, 0, -s], () => [0.4, 0, 0.8, 1]));   // (and the ends of the rows)
	}
	// the vault, between its ribs a little higher
	parts.push(grid((u, v) => { const x = Math.sin((u - 0.5) * Math.PI) * HALF, z = lerp(-END, END, v), k = Math.abs(Math.sin(Math.PI * (z / BAY + 0.0) * 1)); return [x, vault(x) + 0.5 * Math.sqrt(k) * Math.cos((u - 0.5) * Math.PI) ** 0.5, z]; }, 28, 120, p => [-p[0], -20, 0],
		(u, v) => { const k = Math.abs(Math.sin(Math.PI * lerp(-END, END, v) / BAY)); return [lerp(0.35, 0.95, smooth(k * 2)), 0.05, 0.7, 1]; }));
	return flat(join(parts));
}
const DOOR = 2.3, doorY = x => 0.6 + 3.5 + 2.0 * Math.sqrt(Math.max(0, 1 - (Math.abs(x) / DOOR) ** 1.6));

// What holds it up: ribs, grown out of the rail, meeting in a spine along the top.
function ribs() {
	const parts = [], bone = (pts, r, sides, o = {}) => tube(pts, r, sides, 1, { ao: 1, dark: 1, tendon: 0.5, ...o });
	const one = (s, z, from, thick, wob) => {
		const pts = [], r = [], n = 26;
		for (let i = 0; i <= n; i++) {
			const t = i / n; let x, y;
			if (from < SPRING) { const k = 0.32; if (t < k) { x = HALF - 0.05 - 0.10 * Math.sin(t / k * Math.PI); y = lerp(from, SPRING, t / k); } else { const a = (t - k) / (1 - k); x = (HALF - 0.05) * Math.cos(a * Math.PI / 2); y = vault(x) - 0.25 - 0.2 * a; } }
			else { x = (HALF - 0.05) * Math.cos(t * Math.PI / 2); y = vault(x) - 0.12 - 0.3 * t; }
			pts.push([s * x, y, z + wob * Math.sin(t * 5 + z)]);
			r.push(thick * (0.72 + 0.42 * Math.sin(Math.PI * Math.min(t * 1.25 + 0.1, 1))) * (t < 0.04 ? 1.35 : 1) * lerp(1, 0.62, smooth((t - 0.6) / 0.4)));
		}
		return bone(pts, r, 10, { flat: 0.62, up: [0, 0, 1] });
	};
	for (const z of LINES) for (const s of [1, -1]) {
		parts.push(one(s, z, RAIL - 0.55, 0.52, 0.12));
		parts.push(bone([[s * (HALF + 0.1), RAIL - 1.3, z], [s * (HALF - 0.12), RAIL - 0.9, z], [s * (HALF - 0.24), RAIL - 0.45, z], [s * (HALF - 0.10), RAIL + 0.1, z]], [0.12, 0.36, 0.60, 0.42], 10, { up: [0, 0, 1] }));   // (its knuckle)
	}
	for (const z of BAYS) for (const s of [1, -1]) for (const o of [-1.7, 1.7]) parts.push(one(s, z + o, SPRING, 0.21, 0.10));
	for (let z = -END + 0.6; z < END; z += 1.5) {   // (the spine)
		const y = vault(0) - 0.55, k = 1 + 0.12 * Math.sin(z * 0.9);
		parts.push(bone([[0, y, z - 0.62], [0, y - 0.03, z - 0.52], [0, y + 0.05, z - 0.1], [0, y + 0.05, z + 0.2], [0, y - 0.03, z + 0.52], [0, y, z + 0.62]], [0.30, 0.72 * k, 0.50, 0.50, 0.74 * k, 0.30], 12));
		parts.push(bone(bez([0, y - 0.35, z + 0.1], [jit(0.05), y - 1.0, z + 0.05], [jit(0.12), y - 1.5 * k, z - 0.30], 5), [0.30, 0.24, 0.17, 0.12, 0.10, 0.02], 7, { flat: 0.5, up: [1, 0, 0] }));
		for (const s of [1, -1]) parts.push(bone(bez([s * 0.4, y, z], [s * 1.1, y + 0.05, z], [s * 1.75, y - 0.05, z - 0.25], 5), [0.26, 0.20, 0.15, 0.13, 0.12, 0.03], 7));
	}
	return flat(join(parts));
}
// Wax that ran over the rail for three hundred years, down the wall (thin: you run over it), and what hangs from the rail.
function runs() {
	const parts = [], wax = (pts, r, o = {}) => tube(pts, r, 6, 0, { ao: 0.95, ...o });
	for (const s of [1, -1]) for (const c of BAYS) for (let g = 0; g < 7; g++) {
		const middle = c + jit(5.0), many = 2 + Math.floor(rnd() * 6);
		for (let i = 0; i < many; i++) {
			const z = middle + jit(0.75), w = 0.05 + 0.10 * rnd() ** 1.5, l = 0.4 + 6.0 * rnd() ** 3.0 * (w / 0.15 + 0.5), pts = [], r = [], x0 = HALF - 0.44; let zz = z;
			pts.push([s * (HALF - 0.05), RAIL + 0.16, z], [s * (x0 + 0.05), RAIL + 0.17, z], [s * x0, RAIL + 0.04, z], [s * (x0 + 0.05), RAIL - 0.12, z]); r.push(w * 0.7, w * 1.25, w * 1.1, w);
			const free = l < 1.3 && rnd() < 0.6;
			if (free) { for (let k = 1; k <= 5; k++) { pts.push([s * (x0 + 0.06), RAIL - 0.12 - l * k / 5, zz]); r.push(w * lerp(0.95, 0.35, k / 5) * (k === 5 ? 0.2 : 1)); } }
			else {
				pts.push([s * (x0 + 0.08), RAIL - 0.5, z], [s * (HALF - 0.20), RAIL - 0.72, z], [s * (HALF - 0.02), RAIL - 1.0, z]); r.push(w, w, w * 1.05);
				const n = Math.max(3, Math.ceil(l / 0.45)); for (let k = 1; k <= n; k++) { zz += jit(0.035); const t = k / n; pts.push([s * (HALF - 0.005), RAIL - 1.0 - l * t, zz]); r.push(w * (t < 0.85 ? lerp(1, 0.72, t) : k === n ? 0.25 : 1.1)); }
			}
			parts.push(wax(pts, r, { flat: free ? 1 : 0.42, up: [s, 0, 0.001] }));
		}
	}
	for (const s of [1, -1]) parts.push(grid((u, v) => { const z = lerp(-END + 0.2, END - 0.2, u), e = 0.10 * Math.sin(z * 3.1) + 0.06 * Math.sin(z * 7.7 + s) + 0.04 * Math.sin(z * 17); return [s * (HALF - 0.44 + v * 0.95), RAIL + 0.165 + 0.05 * Math.sin(v * Math.PI) * (1 + e * 4), z]; }, 300, 3, [0, 1, 0], () => [0, 0.95, 0, 0]));
	return flat(join(parts));
}
// The pews, three rows on each side, each higher than the one before it.
const ROW = k => ({ x: 19.55 + 1.12 * k, y: 9.15 + 1.45 * k });   // (where they sit: guests are put there too, by the scene)
function pews() {
	const parts = [], W = [1, 0.4, 0.5, 1];
	for (const s of [1, -1]) for (const c of BAYS) for (let k = 0; k < 3; k++) {
		const { x, y } = ROW(k), z0 = c - 4.7, z1 = c + 4.7, B = (a, b) => { const p = [Math.min(s * a[0], s * b[0]), a[1], a[2]], q = [Math.max(s * a[0], s * b[0]), b[1], b[2]]; parts.push(box(p, q, W)); };
		B([x - 0.32, y - 0.07, z0], [x + 0.26, y, z1]); B([x + 0.26, y - 0.6, z0], [x + 0.34, y + 0.92, z1]); B([x + 0.20, y + 0.86, z0], [x + 0.42, y + 0.97, z1]);
		B([x - 0.32, y - 0.55, z0], [x - 0.27, y - 0.07, z1]); B([x - 0.9, y - 0.60, z0], [x + 0.3, y - 0.55, z1]);
		for (const z of [z0, z1 - 0.12]) B([x - 0.36, y - 0.55, z], [x + 0.40, y + 1.08, z + 0.12]);
	}
	return flat(join(parts));
}
function floor() {
	const parts = [], S0 = -31, UP = 0.6;
	parts.push(grid((u, v) => [lerp(-HALF, HALF, u), 0, lerp(S0 + 1.8, END, v)], 12, 25, [0, 1, 0], (u, v) => [lerp(0.4, 1, smooth(Math.min(u, 1 - u) * 14)), 0.2, 0.5, 1]));
	for (let i = 0; i < 3; i++) {   // (three steps up to the altar)
		const z = S0 + 1.8 - i * 0.6, y = i * 0.2;
		parts.push(grid((u, v) => [lerp(-HALF, HALF, u), y + v * 0.2, z], 24, 1, [0, 0, 1], (u, v) => [lerp(0.5, 1, v), v, 0.5, 1]), grid((u, v) => [lerp(-HALF, HALF, u), y + 0.2, lerp(z, z - 0.6, v)], 24, 1, [0, 1, 0], (u, v) => [lerp(1, 0.6, v), 1 - v, 0.5, 1]));
	}
	parts.push(grid((u, v) => [lerp(-HALF, HALF, u), UP, lerp(S0, -END, v)], 12, 8, [0, 1, 0], () => [1, 0.15, 0.5, 1]));
	return flat(join(parts));
}
// The stairs down behind the altar, and the dark they go into.
function crypt() {
	const parts = [], N = 16, dz = 0.8, dy = 0.42, z0 = -END, y0 = 0.6;
	for (let i = 0; i < N; i++) { const z = z0 - i * dz, y = y0 - i * dy; parts.push(grid((u, v) => [lerp(-DOOR, DOOR, u), y, lerp(z, z - dz, v)], 4, 1, [0, 1, 0], (u, v) => [lerp(0.5, 1, v), v > 0.5 ? 0.9 : 0.1, 0.5, 1]), grid((u, v) => [lerp(-DOOR, DOOR, u), y - v * dy, z - dz], 4, 1, [0, 0, -1], () => [0.4, 0.1, 0.7, 1])); }
	const L = N * dz, D = N * dy;
	for (const s of [1, -1]) parts.push(grid((u, v) => [s * DOOR, lerp(y0 - u * D - 0.5, y0 + 3.5 - u * D, v), z0 - u * L], 12, 4, [-s, 0, 0], u => [lerp(0.9, 0.2, u), 0.1, 0.7, 1]));
	parts.push(grid((u, v) => { const x = (v - 0.5) * 2 * DOOR; return [x, doorY(x) - u * D, z0 - u * L]; }, 12, 16, [0, -1, 0], u => [lerp(0.9, 0.2, u), 0.1, 0.7, 1]));
	parts.push(grid((u, v) => [lerp(-DOOR, DOOR, u), lerp(y0 - D - 1, y0 - D + 6, v), z0 - L], 2, 2, [0, 0, 1], () => [0, 0, 1, 1]));
	return flat(join(parts));
}
// Round the way down: old mouldings, one in another.
function mouldings() {
	const parts = [], arch = (w, h, z, r, s = 1) => { const pts = [], n = 28; for (let i = 0; i <= n; i++) { const a = -1 + 2 * i / n, x = Math.sign(a) * Math.pow(Math.abs(a), 0.7) * DOOR; pts.push([x * w, (doorY(x) - 0.6) * h + 0.6, z]); } return tube([[-DOOR * w, 0.6, z], ...pts, [DOOR * w, 0.6, z]], pts.concat(0, 0).map(() => r), 8, 1, { up: [0, 0, 1], ao: 0.95, dark: 1, tendon: 0.5 }); };
	parts.push(arch(1.04, 1.02, -END + 0.02, 0.13), arch(1.15, 1.07, -END + 0.10, 0.10), arch(1.27, 1.13, -END + 0.05, 0.16));
	const ring = (r, z, t, n = 48) => { const pts = []; for (let i = 0; i <= n; i++) { const a = i / n * 2 * Math.PI; pts.push([Math.cos(a) * r, ROSE_Y + Math.sin(a) * r, z]); } return tube(pts, pts.map(() => t), 8, 1, { up: [0, 0, 1], ao: 0.95, dark: 1, tendon: 0.5 }); };
	parts.push(ring(ROSE + 0.05, -END + 0.10, 0.26), ring(ROSE + 0.5, -END + 0.04, 0.18), ring(ROSE * 0.25, -END + 0.14, 0.12, 24), ring(ROSE * 0.62, -END + 0.10, 0.10, 40));
	for (let i = 0; i < 12; i++) { const a = i / 12 * 2 * Math.PI, d = [Math.cos(a), Math.sin(a), 0]; parts.push(tube([0.25, 0.45, 0.62, 0.8, 1].map(t => [d[0] * ROSE * t, ROSE_Y + d[1] * ROSE * t, -END + 0.12]), [0.10, 0.085, 0.13, 0.085, 0.12], 7, 1, { up: [0, 0, 1], ao: 0.95, dark: 1, tendon: 0.5 })); }
	for (const s of [1, -1]) for (const c of BAYS) {   // (and round the blind arches)
		const pts = []; for (let i = 0; i <= 30; i++) { const a = -1 + 2 * i / 30, z = Math.sign(a) * Math.pow(Math.abs(a), 0.7) * ARCH_W; pts.push([s * (HALF + 0.06), archY(z), c + z]); }
		const all = [[s * (HALF + 0.06), 0, c - ARCH_W], ...pts, [s * (HALF + 0.06), 0, c + ARCH_W]]; parts.push(tube(all, all.map(() => 0.10), 6, 1, { up: [1, 0, 0], ao: 0.95, dark: 1, tendon: 0.5 }));
	}
	return flat(join(parts));
}
const ROSE = 4.9, ROSE_Y = 18.4;
const rose = () => flat(grid((u, v) => { const a = u * 2 * Math.PI, r = v * ROSE; return [Math.cos(a) * r, ROSE_Y + Math.sin(a) * r, -END + 0.06]; }, 48, 6, [0, 0, 1], () => [1, 1, 1, 1], (u, v) => { const a = u * 2 * Math.PI; return [Math.cos(a) * v, Math.sin(a) * v]; }));
// The altar: a block somebody was cut on. A notch went right through its edge.
const ALTAR = { z: -36.2, y: 0.6 };
function altar() {
	const { z, y } = ALTAR, S1 = [1, 0.5, 0.5, 1], parts = [];
	parts.push(box([-2.3, y, z - 0.95], [2.3, y + 0.18, z + 0.95], S1, 'y-'), box([-1.95, y + 0.18, z - 0.72], [1.95, y + 1.05, z + 0.72], [0.75, 0.2, 0.6, 1], 'y-y+'));
	const top = y + 1.05, h = 0.24, a = 0.42, b = 0.60;   // (the notch, between a and b)
	parts.push(box([-2.25, top, z - 0.95], [a, top + h, z + 0.95], S1), box([b, top, z - 0.95], [2.25, top + h, z + 0.95], S1), box([a, top, z - 0.95], [b, top + 0.07, z + 0.95], [0.1, 0, 1, 1]));
	for (const x of [-1.75, -0.6, 0.6, 1.75]) parts.push(tube([[x, y + 0.18, z + 0.74], [x, y + 0.26, z + 0.74], [x, y + 0.34, z + 0.74], [x, y + 0.9, z + 0.74], [x, y + 0.97, z + 0.74], [x, y + 1.05, z + 0.74]], [0.13, 0.13, 0.085, 0.075, 0.13, 0.13], 9, 1, { ao: 0.95, dark: 1, tendon: 0.5 }));
	return flat(join(parts));
}
// Lace over it, half pulled off, and the rag of a carpet up the aisle (the cloth shader: r = near its torn end, g = light, b = how it hangs, a = worked).
function lace() {
	const { z, y } = ALTAR, top = y + 1.31, n = 60, m = 34;
	return flat(grid((u, v) => { const x = lerp(-2.1, 0.2, u), l = (v - 0.32) * 2.6, e = 0.98; let p; if (l < -0.95 + 0) p = [x, top, z + l]; else p = [x, top, z + l]; if (l > e) p = [x + 0.03 * Math.sin(u * 40), top - (l - e), z + e + 0.03 + 0.035 * Math.sin(u * 31) * (l - e)]; return p; }, n, m, p => p[2] > z + 0.96 ? [0, 0, 1] : [0, 1, 0],
		(u, v) => { const l = (v - 0.32) * 2.6; return [Math.max(smooth((l - 1.2) / 0.65), smooth((0.08 - u) / 0.08), smooth((u - 0.86) / 0.14)) * 0.8, 1, l > 0.98 ? Math.min((l - 0.98) * 0.5, 0.4) : 0, 0.4]; }, (u, v) => [u * 2.3, v * 2.6]));
}
function carpet() {
	return flat(grid((u, v) => { const z = lerp(-29.0, 43, v), x = (u - 0.5) * 4.2 + 0.05 * Math.sin(z * 0.8); return [x, 0.012 + 0.018 * Math.abs(Math.sin(z * 1.3 + u * 2)) * Math.abs(Math.sin(z * 0.37)), z]; }, 14, 150, [0, 1, 0],
		(u, v) => { const z = lerp(-29, 43, v), e = Math.min(u, 1 - u); return [Math.max(smooth((0.10 - e) / 0.10) * 0.75, smooth((0.5 - v * 72) / 0.5), smooth((v * 72 - 71.5) / 0.5)) * 0.9, 1, 0, 0.9]; }, (u, v) => [u * 4.2, v * 72]));
}
// Their wedding bell over the altar: cracked, and nothing in it to ring it (he has that). Mouth at the origin, hanging from (0, 3.9, 0).
function bell() {
	const parts = [], P = [[1.92, 0], [1.98, 0.10], [1.86, 0.34], [1.60, 0.80], [1.40, 1.35], [1.27, 1.95], [1.18, 2.40], [1.00, 2.75], [0.62, 2.98], [0.0, 3.05]], In = [[1.90, 0.0], [1.66, 0.25], [1.42, 0.8], [1.24, 1.4], [1.10, 2.0], [0.9, 2.6], [0, 2.85]];
	const lathe = (p, dir) => grid((u, v) => { const t = v * (p.length - 1), i = Math.min(Math.floor(t), p.length - 2), f = t - i, a = 0.10 + u * (2 * Math.PI - 0.13), w = smooth((0.05 - Math.min(u, 1 - u)) / 0.05) * Math.max(0, 1 - v * 1.7), r = lerp(p[i][0], p[i + 1][0], f), y = lerp(p[i][1], p[i + 1][1], f); return [Math.cos(a + w * 0.05 * Math.sin(v * 40)) * r, y, Math.sin(a + w * 0.05 * Math.sin(v * 40)) * r]; }, 64, (p.length - 1) * 3, q => [q[0] * dir, dir > 0 ? 0.25 : -0.3, q[2] * dir], (u, v) => [1, 0.9, 0, 0], (u, v) => [u * 9, v * 4]);
	parts.push(lathe(P, 1), lathe(In, -1));
	const ring = (r, y, t) => { const q = []; for (let i = 0; i <= 48; i++) { const a = 0.12 + i / 48 * (2 * Math.PI - 0.17); q.push([Math.cos(a) * r, y, Math.sin(a) * r]); } return tube(q, q.map(() => t), 6, 1, { up: [0, 1, 0.01], ao: 0.95 }); };
	parts.push(ring(1.70, 0.62, 0.045), ring(1.64, 0.74, 0.03), ring(1.22, 2.22, 0.05), ring(1.20, 2.34, 0.03));
	for (let i = 0; i < 3; i++) { const a = i / 3 * Math.PI, q = []; for (let k = 0; k <= 10; k++) { const t = k / 10 * Math.PI; q.push([Math.cos(a) * Math.cos(t) * 0.42, 2.95 + Math.sin(t) * 0.75, Math.sin(a) * Math.cos(t) * 0.42]); } parts.push(tube(q, q.map(() => 0.10), 7, 1, { up: [Math.sin(a), 0, -Math.cos(a)], ao: 0.9 })); }
	return join(parts);
}
// Bars across the way down (it goes up when they leave). Its foot at the origin, as wide as the door.
function gate() {
	const parts = [], bar = (pts, r, o = {}) => tube(pts, pts.map(() => r), 6, 1, { ao: 0.9, ...o }), H = x => doorY(x) - 0.6 - 0.03;
	for (let i = 0; i < 9; i++) { const x = (i - 4) * 0.53; parts.push(bar([[x, 0.12, 0], [x + jit(0.015), H(x) * 0.5, jit(0.015)], [x, H(x), 0]], i % 2 ? 0.038 : 0.055), spike([x, 0.16, 0], [0, -1, 0], 0.16, 0.05, [0, 0, 0], 5)); }
	for (const y of [0.5, 1.9, 3.3]) parts.push(bar([[-DOOR, y, 0], [0, y, 0.01], [DOOR, y, 0]], 0.06, { flat: 0.5, up: [0, 0, 1] }));
	const arc = []; for (let i = 0; i <= 24; i++) { const a = -1 + i / 12, x = Math.sign(a) * Math.pow(Math.abs(a), 0.7) * (DOOR - 0.05); arc.push([x, H(x), 0]); } parts.push(bar(arc, 0.06, { up: [0, 0, 1] }));
	return flat(join(parts));
}
// The doors you came through: shut.
function doors() {
	const parts = [], W = 3.0, H = x => 5.2 + 2.6 * Math.sqrt(Math.max(0, 1 - (Math.abs(x) / W) ** 1.7)), z = END - 0.12;
	for (const s of [1, -1]) for (let i = 0; i < 6; i++) { const a = s * (0.03 + i * 0.49), b = s * (0.03 + i * 0.49 + 0.475), dz = jit(0.02), x0 = Math.min(a, b), x1 = Math.max(a, b); parts.push(grid((u, v) => { const x = lerp(x0, x1, u); return [x, v * H(x), z + dz]; }, 4, 8, [0, 0, -1], (u, v) => [1, u < 0.05 || u > 0.95 ? 1 : 0.2, 0.5, 1])); }
	return flat(join(parts));
}
function iron() {
	const parts = [], z = END - 0.17, bar = (pts, r, o = {}) => tube(pts, Array.isArray(r) ? r : pts.map(() => r), 6, 1, { ao: 0.9, ...o });
	for (const s of [1, -1]) for (const y of [1.0, 3.0, 5.0]) { parts.push(bar([[s * 2.95, y, z], [s * 1.6, y + 0.05, z], [s * 0.35, y, z], [s * 0.15, y + 0.12, z]], [0.13, 0.10, 0.07, 0.02], { flat: 0.35, up: [0, 0, 1] })); for (let i = 0; i < 5; i++) parts.push(spike([s * (0.6 + i * 0.52), y + 0.02, z - 0.02], [0, 0, -1], 0.08, 0.05, [0, 0, 0], 5)); }
	for (const s of [1, -1]) { const q = []; for (let i = 0; i <= 18; i++) { const a = i / 18 * 2 * Math.PI; q.push([s * 0.55 + Math.cos(a) * 0.24, 2.1 + Math.sin(a) * 0.24, z - 0.07]); } parts.push(bar(q, 0.035, { up: [0, 0, 1] })); }
	parts.push(bar([[-2.6, 3.9, z - 0.10], [2.6, 3.7, z - 0.10]], 0.13, { flat: 0.6, up: [0, 0, 1] }));   // (barred from this side)
	return flat(join(parts));
}
// The light through the window (light_shaft.gdshader fades it along v): from the window down the hall.
function shaft() {
	const from = [0, ROSE_Y, -END + 0.4], to = [0, -1.5, 4]; const d = V.norm(V.sub(to, from)), L = V.len(V.sub(to, from)), up = V.norm(V.cross([1, 0, 0], d));
	return flat(grid((u, v) => { const a = u * 2 * Math.PI, r = lerp(ROSE * 0.95, 8.5, v), c = V.add(from, V.mul(d, v * L)); return V.add(c, V.add([Math.cos(a) * r, 0, 0], V.mul(up, Math.sin(a) * r))); }, 48, 8, p => { const t = V.dot(V.sub(p, from), d); return V.sub(p, V.add(from, V.mul(d, t))); }, () => [1, 1, 1, 1], (u, v) => [u, v]));
}
// The chain the bell hangs from, up into the vault: one metre of it, going up from the origin.
exports.build = () => ({ walls: walls(), ribs: ribs(), runs: runs(), pews: pews(), floor: floor(), crypt: crypt(), mouldings: mouldings(), rose: rose(), altar: altar(), lace: lace(), carpet: carpet(), bell: bell(), gate: gate(), doors: doors(), iron: iron(), shaft: shaft() });
