// A young one in a cap of fur with a deer's antlers tied on.
global.WHO = { old: false, hair: [[0.30, 0.17, 0.09], [0.14, 0.08, 0.05]], skin: [0.80, 0.55, 0.41], waist: [0.116, 0.100], wear: 'cap', top: 0.052, nose: [1.05, 0.008, 0.002], only: ['head'] };
module.exports = require('./wild.js');
for (const k in module.exports.pieces) if (!global.WHO.only.includes(k)) delete module.exports.pieces[k];
