// What blade.js, strips.js, hands.js and hall.js share: writing a picture into assets/textures/painted/, and where shapes.gd leaves the shapes.
const fs = require('fs'), zlib = require('zlib'), path = require('path');
const PICTURES = path.join(__dirname, '../../assets/textures/painted'), SHAPES = path.join(__dirname, '../../.godot/painted');

// type: 0 = one grey byte a pixel, 2 = red, green, blue, 6 = and how solid it is
function png(file, w, h, data, type) {
	const n = { 0: 1, 2: 3, 6: 4 }[type], raw = Buffer.alloc((w * n + 1) * h);
	for (let y = 0; y < h; y++) data.copy(raw, y * (w * n + 1) + 1, y * w * n, (y + 1) * w * n);
	const chunk = (t, d) => {
		const b = Buffer.alloc(12 + d.length);
		b.writeUInt32BE(d.length, 0);
		b.write(t, 4, 'latin1');
		d.copy(b, 8);
		b.writeUInt32BE(zlib.crc32(b.subarray(4, 8 + d.length)), 8 + d.length);
		return b;
	};
	const head = Buffer.alloc(13);
	head.writeUInt32BE(w, 0);
	head.writeUInt32BE(h, 4);
	head[8] = 8;
	head[9] = type;
	fs.writeFileSync(path.join(PICTURES, file), Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

module.exports = { png, SHAPES };
