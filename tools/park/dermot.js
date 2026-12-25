// Dermot: a grown man in his twenties, straight and strong, a wild head of red-brown hair, a short scruffy beard, a cape of leaves.
global.WHO = { old: false, hair: [[0.50, 0.24, 0.09], [0.24, 0.11, 0.05]], skin: [0.83, 0.57, 0.42], waist: [0.116, 0.100] };
module.exports = require('./wild.js');
delete module.exports.pieces.stick; delete module.exports.pieces.grip;
