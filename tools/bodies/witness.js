// The Witness: rings of old gold turning inside each other, crowded with eyes, round one black eye.
// Each ring's own axis is Y, its middle the origin. Every eyeball is a true ball, so the eye shader finds its
// middle by itself (assets/shaders/eyes.gdshader); colour = which way its socket faces, alpha = its own number.
const { V, tube, spike, join, rnd } = require('./sculpt.js');
const { paint } = require('./solid.js');
const TAU = Math.PI * 2;
const metal = m => paint(m, c => [0.35, c[1], 0, 0]);

function eyeball(c, r, way, seed, sides = 12, rows = 8) {
	const m = { P: [], N: [], UV: [], C: [], idx: [] };
	for (let j = 0; j <= rows; j++) for (let i = 0; i <= sides; i++) { const a = i / sides * TAU, b = j / rows * Math.PI, d = [Math.sin(b) * Math.cos(a), Math.cos(b), Math.sin(b) * Math.sin(a)]; m.P.push(V.add(c, V.mul(d, r))); m.N.push(d); m.UV.push([r, seed]); m.C.push([way[0] * 0.5 + 0.5, way[1] * 0.5 + 0.5, way[2] * 0.5 + 0.5, seed]); }
	for (let j = 0; j < rows; j++) for (let i = 0; i < sides; i++) { const a = j * (sides + 1) + i, b = a + sides + 1; m.idx.push(a, b, a + 1, a + 1, b, b + 1); }
	return m;
}
// The band: `wide` along its axis, `thick` outward, carved all round.
function band(R, wide, thick, teeth) {
	const n = teeth * 6, b = 0.022, w = wide / 2, t = thick / 2;
	const prof = [[t, -w + b, 0], [t, -w * 0.55, 0], [t - 0.022, -w * 0.5, 0], [t - 0.022, w * 0.5, 0], [t, w * 0.55, 0], [t, w - b, 0], [t - b, w, 1], [0, w, 0], [-t + b, w, 1], [-t, w - b, 0], [-t, w * 0.55, 0], [-t + 0.022, w * 0.5, 0], [-t + 0.022, -w * 0.5, 0], [-t, -w * 0.55, 0], [-t, -w + b, 0], [-t + b, -w, 1], [0, -w, 0], [t - b, -w, 1]];
	const m = { P: [], N: [], UV: [], C: [], idx: [] }, at = (i, j) => {
		const a = i / n * TAU, s = prof[(j + prof.length) % prof.length], notch = Math.abs(s[1]) > w * 0.52 && i % 6 === 0 ? 0.020 : 0, beat = 0.010 * Math.sin(a * 3 + R * 9) + 0.006 * Math.sin(a * 11 + R * 5);
		const r = R + s[0] - Math.sign(s[0]) * notch + beat, y = s[1] - Math.sign(s[1]) * notch + 0.012 * Math.sin(a * 2 + R * 3);
		return [Math.cos(a) * r, y, Math.sin(a) * r];
	};
	const L = prof.length;
	for (let j = 0; j < L; j++) for (const e of [0, 1]) for (let i = 0; i <= n; i++) {   // (each strip its own points: crisp edges)
		const p = at(i % n, j + e), u = V.sub(at((i + 1) % n, j + e), at((i - 1 + n) % n, j + e)), v = V.sub(at(i % n, j + 1), at(i % n, j));
		const deep = Math.abs(Math.abs(prof[j][0]) - t) > 0.01 && prof[j][1] !== w && prof[j][1] !== -w && !prof[j][2] ? 0.55 : 1;
		m.P.push(p); m.N.push(V.norm(V.cross(v, u))); m.UV.push([i / n * TAU * R, prof[j][1]]); m.C.push([prof[(j + e) % L][2] || (Math.abs(prof[(j + e) % L][1]) > w - 0.03 ? 0.9 : 0), i % 6 === 0 ? 0.55 : deep, 0, 0]);
	}
	for (let j = 0; j < L; j++) for (let i = 0; i < n; i++) { const a = (j * 2) * (n + 1) + i, b = a + n + 1; m.idx.push(a, a + 1, b, a + 1, b + 1, b); }
	return m;
}
// One eye's ray: a strip with all its points on the eye (UV.y: 0 = there, 1 = where it looks; the shader pulls it out).
function ray(c, way, seed, r) {
	const col = [0.5 + r * 2, 0, 0, seed];
	return { P: [c, c, c, c], N: [way, way, way, way], UV: [[0, 0], [1, 0], [0, 1], [1, 1]], C: [col, col, col, col], idx: [0, 1, 2, 1, 3, 2] };
}
function ring(R, wide, thick, count, thorns) {
	const gold = [band(R, wide, thick, Math.round(R * 22))], eyes = [], rays = [];
	const put = (a, y, out, r) => {   // (an eye in its setting; out: 1 outside, -1 inside, 0 on the upper side, 2 the lower)
		const d = [Math.cos(a), 0, Math.sin(a)], way = out === 0 ? [0, 1, 0] : out === 2 ? [0, -1, 0] : V.mul(d, out);
		const on = out === 0 || out === 2 ? V.add(V.mul(d, R), [0, (out ? -1 : 1) * wide / 2, 0]) : V.add(V.mul(d, R + out * thick / 2), [0, y, 0]);
		const own = rnd();
		eyes.push(eyeball(V.add(on, V.mul(way, -r * 0.18)), r, way, own));
		rays.push(ray(V.add(on, V.mul(way, r * 0.75)), way, own, r));
		const x = V.norm(V.cross(way, Math.abs(way[1]) > 0.5 ? d : [0, 1, 0])), z = V.cross(x, way), pts = [];
		for (let i = 0; i <= 12; i++) { const q = i / 12 * TAU; pts.push(V.add(on, V.add(V.mul(way, 0.004 + 0.010 * Math.sin(q * 3 + a * 7)), V.add(V.mul(x, Math.cos(q) * r * 1.02), V.mul(z, Math.sin(q) * r * 1.02))))); }
		gold.push(paint(tube(pts, pts.map(() => 0.017 + r * 0.10), 6, 1, { up: way, ao: 0.9 }), c => [0.75, 0.9, 0, 0]));
	};
	for (let i = 0; i < count; i++) {
		const a = (i + rnd() * 0.35) / count * TAU, big = rnd();
		put(a, (i % 2 ? 1 : -1) * wide * 0.16, 1, 0.085 + big * big * 0.105);
		put(a + TAU / count * 0.5, (i % 2 ? -1 : 1) * wide * 0.16, -1, 0.075 + rnd() * 0.075);
		if (i % 2 === 0) put(a + 0.1, 0, i % 4 ? 0 : 2, Math.min(thick * 0.42, 0.06 + rnd() * 0.03));
	}
	for (let i = 0; i < thorns; i++) {   // (rays, like on an old saint's halo, bent and some broken)
		const a = (i + 0.5) / thorns * TAU, d = [Math.cos(a), 0, Math.sin(a)], long = [0.62, 0.34, 0.46, 0.28][i % 4] * (0.75 + rnd() * 0.4);
		for (const s of [1, -1]) gold.push(paint(spike(V.add(V.mul(d, R + thick * 0.3), [0, s * wide * 0.40, 0]), V.norm(V.add(d, [0, s * 0.35, 0])), long, 0.040, [(rnd() - 0.5) * 0.16, s * 0.05, (rnd() - 0.5) * 0.16], 5), (c, p, n) => [0.8, 0.95, 0, 0]));
	}
	return [join(gold), join(eyes), Object.assign(join(rays), { plain: true })];
}
function nerves() {   // (what it trails: black roots out of the back of the middle eye; it looks along -Z)
	const parts = [];
	for (let i = 0; i < 13; i++) {
		const a = i / 13 * TAU + rnd() * 0.3, s = 0.16 + rnd() * 0.18, pts = [], rad = [], long = 0.7 + rnd() * 0.9, q = rnd() * 6;
		for (let k = 0; k <= 10; k++) { const t = k / 10, w = 0.05 + 0.11 * t; pts.push([Math.cos(a) * (s * (1 - t * 0.4)) + Math.sin(t * 6 + q) * w, Math.sin(a) * (s * (1 - t * 0.4)) + Math.cos(t * 5 + q) * w - t * t * 0.35, 0.34 + t * long]); rad.push(0.045 * Math.pow(1 - t, 0.8) + 0.004); }
		parts.push(paint(tube(pts, rad, 6, 1, { up: [0, 1, 0.1] }), c => [0, 0.9, 0, 0]));
	}
	return join(parts);
}
exports.build = () => {
	const out = {};
	[[2.15, 0.46, 0.15, 34, 24], [1.72, 0.40, 0.13, 28, 0], [1.33, 0.34, 0.12, 22, 16], [0.98, 0.28, 0.10, 17, 0]].forEach((r, i) => { [out['ring' + (i + 1)], out['eyes' + (i + 1)], out['rays' + (i + 1)]] = ring(...r); });
	out.eye = eyeball([0, 0, 0], 0.46, [0, 0, -1], 0.5, 40, 28);
	out.nerves = nerves();
	return out;
};
