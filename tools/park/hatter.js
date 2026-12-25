// An old one with somebody's crushed top hat, his beard in two plaits.
global.WHO = { old: true, hair: [[0.74, 0.70, 0.62], [0.50, 0.36, 0.20]], skin: [0.86, 0.62, 0.50], waist: [0.142, 0.126], beard: 'braid', wear: 'hat', nose: [0.86, 0.014, 0.010], top: 0.05, only: ['head'] };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
