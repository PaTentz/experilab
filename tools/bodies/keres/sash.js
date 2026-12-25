//   node tools/bodies/keres/sash.js <folder>   writes <folder>/sash.json (hair.sh saves it: assets/models/keres/sash.res)
// The torn cloth at Keres's hips: one big piece that hangs out from under her right hip plate, beside her leg, and blows out behind her; it moves as her hair does (FlowingStrands). Seen from the middle of her hips (metres, -Z ahead, +X her right).
const { sin, cos, PI, max } = Math, V = require('../sculpt.js').V;
const PER = 9, points = [], holds = [], out = [], m = { p: [], uv: [], a: [], b: [], c: [], i: [] };
let count = 0;
// A strip: sewn on along the line from `a` to `b` ([to her right, behind her]) at the height `y`, `long` metres; five strands wide. It looks away from her along that line's outer side, and goes
// round her hip with `round` (metres its middle stands out from that line) and up toward her back with `up` (metres `a` is higher than `b`): so it's curved from every side,
// hanging and streaming out behind her. A flat one is a wire when you see it from its edge.
function strip(a, b, y, long, narrow, o = {}) {
	const N = 5, first = count, wide = Math.hypot(b[0] - a[0], b[1] - a[1]), away = V.norm([a[1] - b[1], 0, b[0] - a[0]]);
	for (let n = 0; n < N; n++) {
		const u = n / (N - 1), bow = (o.round ?? 0) * (1 - Math.pow(2 * u - 1, 2)), top = y + (o.up ?? 0) * (1 - u * u), root = [a[0] + (b[0] - a[0]) * u + away[0] * bow, top, a[1] + (b[1] - a[1]) * u + away[2] * bow], l = long * (1 - .10 * Math.abs(u - (o.longest ?? .5)));
		for (let i = 0; i < PER; i++) {
			const t = i / (PER - 1), w = 1 - (1 - narrow) * t, c = [(a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2], k = o.k ?? 0;
			points.push([c[0] + (root[0] - c[0]) * w + away[0] * (o.off ?? .10) * Math.min(t * 2.2, 1) + .02 * sin(t * 5 + k), top - l * t, c[2] + (root[2] - c[2]) * w + away[2] * (o.off ?? .10) * Math.min(t * 2.2, 1) + (o.back ?? .05) * t + .02 * sin(t * 4 + k + 1)]);
			holds.push(i === 0 ? 1 : .22 * Math.pow(1 - t, 2));
		}
		const lean = Math.atan2(4 * (o.round ?? 0) * (2 * u - 1), wide), along = V.norm([b[0] - a[0], 0, b[1] - a[1]]);
		out.push([0, 1, 2].map(d => away[d] * cos(lean) + along[d] * sin(lean))); count++;
	}
	// one sheet over its strands (the shader draws a lock between two of them: here each is a quarter of the sheet, edge to edge)
	for (let s = 0; s < (N - 1) * 2; s++) {
		const base = m.p.length / 3, n = 18, at = Math.floor(s / 2), w0 = (s % 2) / 2, w1 = w0 + .5;
		for (let i = 0; i <= n; i++) for (const w of [w0, w1]) { m.p.push(0, 0, 0); m.uv.push(.5, i / n); m.a.push(first + at, first + at + 1, w, o.k ?? 0); m.b.push(0, 0, 0, 1); m.c.push((at + w) / (N - 1), long, wide / .0023, 1); }
		for (let i = 0; i < n; i++) { const q = base + i * 2; m.i.push(q, q + 2, q + 1, q + 1, q + 2, q + 3); }
	}
}
strip([.010, .155], [.250, -.050], -.050, .76, .95, { k: .6, longest: .25, off: .020, back: .10, round: .080, up: .13 });
const f = (a, n) => a.map(x => +x.toFixed(n));
console.log('strands', count, 'points', points.length, 'triangles', m.i.length / 3);
require('fs').writeFileSync((process.argv[2] || '.') + '/sash.json', JSON.stringify({ per: PER, points: f(points.flat(), 5), holds: f(holds, 3), out: f(out.flat(), 4), mesh: { p: m.p, uv: f(m.uv, 4), a: f(m.a, 4), b: f(m.b, 4), c: f(m.c, 3), i: m.i } }));
