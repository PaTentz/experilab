// An old one with moss for hair and mushrooms in it.
global.WHO = { old: true, hair: [[0.62, 0.62, 0.48], [0.36, 0.42, 0.18]], skin: [0.80, 0.60, 0.46], waist: [0.142, 0.126], mane: 'none', beard: 'long', wear: 'moss', nose: [1.22, 0.004, 0.002], pipe: false, only: ['head'] };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
