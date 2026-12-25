// A young one with wild flowers on his head and in his plaited beard. And a round young body with a fur round its neck, a blue snail painted on its belly.
const { step } = require('./carve.js');
global.WHO = { old: false, hair: [[0.62, 0.36, 0.14], [0.36, 0.19, 0.08]], skin: [0.86, 0.61, 0.46], waist: [0.156, 0.146], beard: 'braid', wear: 'bloom', nose: [1.15, -0.004, 0], form: 'round', only: ['head', 'body'],
	belly: (p, n) => { const x = p[0], y = p[1] - 0.470, r = Math.hypot(x, y), a = Math.atan2(y, x) / 6.2832, t = r / 0.0265 - a; return p[2] < -0.05 && r < 0.090 && r > 0.016 ? step(0.30, 0.20, Math.abs(t - Math.round(t))) : 0; } };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
