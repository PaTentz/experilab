// A young one, his head shaved but for a strip, a long moustache, blue paint over his eyes and on his skull.
const { step } = require('./carve.js');
global.WHO = { old: false, hair: [[0.56, 0.27, 0.10], [0.28, 0.12, 0.05]], skin: [0.84, 0.59, 0.45], waist: [0.116, 0.100], mane: 'strip', beard: 'tache', wear: 'none', nose: [1.0, 0.004, 0], only: ['head'],
	woad: p => { const x = Math.abs(p[0]), y = p[1]; const mask = p[2] < 0.02 ? step(0.034, 0.028, y + 0.010 * Math.sin(p[0] * 60)) * step(-0.026 - 0.12 * x, -0.018 - 0.12 * x, y) : 0; const sx = x - 0.052, sy = y - 0.075, sz = p[2] - 0.030, u = Math.hypot(sy, sz), a = Math.atan2(sy, sz) / 6.2832, t = u / 0.0170 - a; const snail = u < 0.046 && x > 0.03 && y > 0.034 ? step(0.32, 0.22, Math.abs(t - Math.round(t))) : 0; const bars = p[2] < 0 && y < -0.030 && y > -0.075 && x > 0.036 ? step(0.30, 0.20, Math.abs((x - 0.036) / 0.0125 - Math.round((x - 0.036) / 0.0125))) * step(0.066, 0.060, x) : 0; return Math.max(mask, snail, bars); } };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
