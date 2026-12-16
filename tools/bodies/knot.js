// The Knot: nothing but legs. Four loops of them pulled through each other are its middle (each its own piece, so
// the knot can come open), wound round a ball of the thread it spits. A leg is lengths of 1 m along -Z, one after
// the other, from the thick one at the knot (leg1) to the needle it stands on (leg4); every joint has its spur.
const { V, MEAT, muscle, skin, tube, spike, join, rnd } = require('./sculpt.js');
const { paint } = require('./solid.js');
const OIL = c => [0, c[1], 0, 0];
// a loop: round the middle, in and out, thick at its knees and thin between them
function loop(turn, tilt, r, wave, thick, knees) {
	const n = 18, at = i => {
		const a = i / n * Math.PI * 2, w = Math.sin(a * 3 + turn * 2.1) * wave, R = r * (1 + 0.16 * Math.sin(a * 2 + turn));
		let p = [Math.cos(a) * R, w, Math.sin(a) * R * 0.92];
		const ct = Math.cos(tilt), st = Math.sin(tilt); p = [p[0], p[1] * ct - p[2] * st, p[1] * st + p[2] * ct];
		const cy = Math.cos(turn), sy = Math.sin(turn); return [p[0] * cy + p[2] * sy, p[1], -p[0] * sy + p[2] * cy];
	}, s = [];
	for (let i = 0; i < n; i++) {
		const a = at(i), b = at(i + 1), fat = k => thick * (0.82 + 0.34 * Math.pow(Math.abs(Math.cos(k / n * Math.PI * knees)), 3));
		s.push(muscle(a, null, b, fat(i), (fat(i) + fat(i + 1)) / 2, fat(i + 1), MEAT, { k: 0.03 }));
		const out = V.norm(a), way = V.norm(V.sub(b, a)), side = V.cross(out, way);   // (a cord along it, winding)
		const c = k => V.add(at(k), V.mul(V.add(V.mul(out, Math.cos(k * 0.9)), V.mul(side, Math.sin(k * 0.9))), thick * 0.80));
		s.push(muscle(c(i), null, c(i + 1), thick * 0.34, thick * 0.40, thick * 0.34, MEAT, { k: 0.035 }));
	}
	const spurs = [];
	for (let q = 0; q < knees; q++) { const i = Math.round(q * n / knees), p = at(i), out = V.norm(p); spurs.push(paint(spike(V.add(p, V.mul(out, thick * 0.7)), out, 0.30, 0.055, V.mul(V.norm(V.sub(at(i + 1), p)), 0.12), 7, { n: 5 }), OIL)); }
	return join([paint(skin(s, 0.036), OIL), ...spurs]);
}
function ball() {   // the thread it's tied round, wound and wound
	const p = [];
	for (let q = 0; q < 15; q++) {
		const u = rnd() * 2 - 1, a = rnd() * 6.283, k = Math.sqrt(1 - u * u), ax = [Math.cos(a) * k, u, Math.sin(a) * k];
		const x = V.norm(V.cross(ax, Math.abs(ax[1]) < 0.8 ? [0, 1, 0] : [1, 0, 0])), y = V.cross(ax, x), pts = [], rad = [], R = 0.33 + 0.004 * q, off = (rnd() - 0.5) * 0.16, r = 0.022 + rnd() * 0.020;
		for (let i = 0; i <= 26; i++) { const t = i / 26 * 6.283; pts.push(V.add(V.mul(ax, off), V.add(V.mul(x, Math.cos(t) * R), V.mul(y, Math.sin(t) * R)))); rad.push(r); }
		p.push(paint(tube(pts, rad, 6, 0, { up: ax }), () => [0, 1, 0, 0]));
	}
	const s = [muscle([0, 0, 0], null, [0, 0.001, 0], 0.325, 0.325, 0.325, MEAT, {})];
	p.push(paint(skin(s, 0.05), () => [1, 0.3, 0, 0]));   // (r: the dark between the threads)
	return join(p);
}
// a length of leg: r0 thick at its start, r1 at its end; its joint bulges at the start and carries a spur
function length(r0, r1, joint, spur, needle, cell = 0.030) {
	const end = needle ? [0, -0.03, -1.0] : [0, 0, -1.0], s = [
		muscle([0, 0, 0], [0, 0.045, -0.48], end, r0, (r0 + r1) * 0.56, needle ? r1 * 0.35 : r1, MEAT, { k: 0.03 }),
		muscle([0, 0, 0.012], null, [0, 0, -0.012], joint, joint, joint, MEAT, { k: 0.055 }),
		muscle([0.03, -r0 * 0.55, -0.05], [0.0, -r0 * 1.15, -0.34], [0, -r1 * 0.2, -0.86], r0 * 0.30, r0 * 0.48, r0 * 0.16, MEAT, { k: 0.04 }),
		muscle([-0.02, r0 * 0.4, -0.06], [0.02, r0 * 1.0 + 0.03, -0.30], [0, r1 * 0.3, -0.72], r0 * 0.28, r0 * 0.36, r0 * 0.14, MEAT, { k: 0.04 })];
	const bits = [paint(spike([0, joint * 0.6, 0.0], V.norm([0, 1, 0.35]), spur, joint * 0.42, [0, 0.02, -spur * 0.45], 6, { n: 4 }), OIL)];
	if (needle) bits.push(paint(tube([[0, -0.028, -0.90], [0, -0.03, -1.0], [0, -0.03, -1.12], [0, -0.028, -1.2]], [r1 * 0.5, r1 * 0.42, r1 * 0.2, 0.002], 6, 0, {}), OIL));
	else for (let i = 0; i < 3; i++) bits.push(paint(spike([0, -r0 * 0.9, -0.2 - i * 0.2], V.norm([(i % 2 - 0.5) * 0.5, -1, -0.4]), 0.10 + rnd() * 0.07, 0.016, [0, 0, -0.03], 5, { n: 3 }), OIL));   // (hairs like thorns under it)
	return join([paint(skin(s, cell), OIL), ...bits]);
}
exports.build = () => ({
	loop1: loop(0.2, 0.25, 0.60, 0.17, 0.165, 5), loop2: loop(1.7, 1.45, 0.56, 0.15, 0.150, 4), loop3: loop(2.9, 2.25, 0.63, 0.19, 0.140, 5), loop4: loop(4.4, 0.95, 0.50, 0.21, 0.155, 4),
	ball: ball(),
	leg1: length(0.135, 0.100, 0.155, 0.20), leg2: length(0.098, 0.074, 0.125, 0.26), leg3: length(0.072, 0.052, 0.098, 0.30, false, 0.026), leg4: length(0.052, 0.030, 0.078, 0.22, true, 0.024),
});
