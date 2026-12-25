// An old one with a crown of bones and tusks, and a beard like a bush. And a thin old body with a cape of moss.
global.WHO = { old: true, hair: [[0.60, 0.30, 0.12], [0.34, 0.16, 0.07]], skin: [0.84, 0.60, 0.47], waist: [0.112, 0.100], beard: 'big', wear: 'king', nose: [1.10, 0.010, 0.004], pipe: false, form: 'thin', only: ['head', 'body'] };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
