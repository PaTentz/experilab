// The first boss (the Blade): its moves, their animations and sounds, its cuts, its floor stab, what it is, and its body's scene.
// Its meshes are made by blade.js, next to this. Change numbers here to change many of them at once, then, from the project's folder:
//   node tools/bodies/blade_moves.js
// It writes resources/kit/blade/, resources/kit/anims/blade_body.tres, its shots, volleys and stabs, and scenes/kit/bodies/blade_body.tscn.
// A file that was changed by hand since (in Godot, say) isn't overwritten: it stops and names it. Put the change in here too, or run it
// with --force to lose it. (What was written last is remembered in blade_moves.made.json.)
const disk = require('fs'), path = require('path'), crypto = require('crypto');
process.chdir(path.join(__dirname, '..', '..'));
const made = {};
const fs = { writeFileSync: (f, s) => { made[f] = s; }, mkdirSync: (d, o) => disk.mkdirSync(d, o) };   // (written at the end, all or nothing)
const BOOK = 'tools/bodies/blade_moves.made.json';
const sum = s => crypto.createHash('sha1').update(String(s).replace(/\r\n/g, '\n')).digest('hex');
process.on('exit', code => {
	if (code) return;
	const book = disk.existsSync(BOOK) ? JSON.parse(disk.readFileSync(BOOK, 'utf8')) : {};
	const touched = Object.keys(made).filter(f => disk.existsSync(f) && book[f] && sum(disk.readFileSync(f, 'utf8')) !== book[f] && sum(disk.readFileSync(f, 'utf8')) !== sum(made[f]));
	if (touched.length && !process.argv.includes('--force')) {
		console.log('STOPPED, nothing written. Changed by hand since the last time:\n  ' + touched.join('\n  '));
		process.exitCode = 1;
		return;
	}
	let n = 0;
	for (const [f, s] of Object.entries(made)) {
		if (!disk.existsSync(f) || sum(disk.readFileSync(f, 'utf8')) !== sum(s)) { disk.writeFileSync(f, s); n++; }
		book[f] = sum(s);
	}
	disk.writeFileSync(BOOK, JSON.stringify(book, null, '\t') + '\n');
	console.log(Object.keys(made).length + ' files, ' + n + ' changed');
});

// ---------- moves' animations
const P = { armed: 0, yaw: 60, pitch: -15, elbow_out: 0.35, elbow_up: 1.95, elbow_fwd: 0, edge: 0, both: 0, coil: 0, crouch: 0, lean: 0, lunge: 0, heat: 0, stagger: 0, towed: 0 };
const f = x => { const s = String(+(+x).toFixed(4)); return s.includes('.') ? s : s + '.0'; };
const val = v => typeof v === 'string' ? (v[0] === '&' || v[0] === 'N' ? v : `&"${v}"`) : (Number.isInteger(v) && v.int ? String(v) : f(v));
function anim(len, calls, keys, loopless = true) {
	let t = 0, o = `length = ${f(len)}\n`;
	const head = (type, path, curve = false) => { const s = `tracks/${t}/type = "${type}"\ntracks/${t}/imported = false\ntracks/${t}/enabled = true\ntracks/${t}/path = NodePath("${path}")\ntracks/${t}/interp = ${curve ? 2 : 1}\ntracks/${t}/loop_wrap = true\ntracks/${t}/keys = {\n`; t++; return s; };
	if (calls.length) {
		o += head('method', '.');
		o += `"times": PackedFloat32Array(${calls.map(c => +c[0].toFixed(3)).join(', ')}),\n"transitions": PackedFloat32Array(${calls.map(() => 1).join(', ')}),\n"values": [${calls.map(c => `{\n"args": [${(c[2] || []).map(a => typeof a === 'object' ? a.raw : val(a)).join(', ')}],\n"method": &"${c[1]}"\n}`).join(', ')}]\n}\n`;
	}
	for (const k of Object.keys(P)) {
		const ks = keys[k] || [[0, P[k]]];
		o += head('value', 'Body/Rig:' + k, CURVES.includes(k));
		o += `"times": PackedFloat32Array(${ks.map(x => +x[0].toFixed(3)).join(', ')}),\n"transitions": PackedFloat32Array(${ks.map(x => x[2] ?? 1).join(', ')}),\n"update": 0,\n"values": [${ks.map(x => f(x[1])).join(', ')}]\n}\n`;
	}
	return o;
}
// (joined with curves: straight lines between poses start and stop like a machine. What goes 0..1 stays straight: a curve would go past it)
const CURVES = ['yaw', 'pitch', 'elbow_out', 'elbow_up', 'elbow_fwd', 'coil', 'crouch', 'lean'];
const A = {};
A.RESET = anim(0.001, [], {});
// -- you can parry these: one arm, the blade drawn back beside its body, short
A.side = anim(1.2, [[0, 'tell'], [0.40, 'step', [16]], [0.50, 'strike_on', ['Edge']], [0.59, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/Ahead")' }]], [0.65, 'stop'], [0.67, 'strike_off', ['Edge']], [0.685, 'recover'], [0.70, 'chain']], {
	armed: [[0, 0.6], [0.12, 1], [0.86, 1], [1.2, 0]],
	yaw: [[0, 80], [0.28, 108, 0.5], [0.46, 116], [0.50, 108], [0.665, -112], [0.76, -128], [1.2, -60]],
	pitch: [[0, -15], [0.28, 20], [0.46, 18], [0.50, 4], [0.665, -5], [0.8, -2], [1.2, -20]],
	elbow_out: [[0, 0.2], [0.3, 0.34], [0.46, 0.36], [0.56, 0.75], [0.665, 0.55], [1.2, 0.3]],
	elbow_up: [[0, 1.95], [0.3, 1.92], [0.5, 1.72], [0.665, 1.62], [1.2, 1.8]],
	coil: [[0, 0], [0.3, 0.12], [0.46, 0.15], [0.6, -0.3], [0.8, -0.35], [1.2, 0]],
	lean: [[0, 0], [0.3, 0.05], [0.52, 0.5], [0.8, 0.4], [1.2, 0]],
	lunge: [[0, 0], [0.3, 0.35], [0.5, 0.9], [0.8, 0.9], [1.2, 0]],
	heat: [[0, 0]],
});
A.tall = anim(1.2, [[0, 'tell'], [0.42, 'step', [16]], [0.52, 'strike_on', ['Edge']], [0.61, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/AheadTall")' }]], [0.65, 'stop'], [0.69, 'strike_off', ['Edge']], [0.705, 'recover'], [0.72, 'chain']], {
	armed: [[0, 0.6], [0.12, 1], [0.86, 1], [1.2, 0]],
	yaw: [[0, 70], [0.30, 72, 0.5], [0.46, 70], [0.60, 1], [0.70, -2], [1.2, 30]],
	pitch: [[0, 20], [0.30, 64, 0.5], [0.46, 72], [0.53, 70], [0.645, -33], [0.80, -35], [1.2, -25]],
	elbow_out: [[0, 0.3], [0.30, 0.12], [0.48, 0.05], [0.58, 0.62], [0.67, 0.66], [1.2, 0.35]],
	elbow_up: [[0, 2.0], [0.30, 2.6], [0.48, 2.7], [0.60, 2.2], [0.67, 1.65], [1.2, 1.8]],
	edge: [[0, 90]],
	coil: [[0, 0], [0.3, 0.18], [0.5, 0.2], [0.66, -0.25], [1.2, 0]],
	lean: [[0, 0], [0.3, -0.35], [0.5, -0.4], [0.64, 0.8], [0.85, 0.7], [1.2, 0]],
	crouch: [[0, 0], [0.3, -0.1], [0.5, -0.1], [0.66, 0.35], [0.85, 0.3], [1.2, 0]],
	lunge: [[0, 0], [0.45, 0.2], [0.6, 0.9], [0.85, 0.9], [1.2, 0]],
	heat: [[0, 0]],
});
// -- you can only dodge these: the whole body winds up, both hands on the blade, the blade burns, twice as long
A.side_big = anim(1.95, [[0, 'tell'], [0.94, 'step', [22]], [1.02, 'strike_on', ['Edge']], [1.12, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/Ahead")' }]], [1.20, 'stop'], [1.23, 'strike_off', ['Edge']], [1.25, 'recover'], [1.28, 'chain']], {
	armed: [[0, 0.8], [0.14, 1], [1.5, 1], [1.95, 0]],
	yaw: [[0, 100], [0.42, 104, 0.5], [0.90, 112], [1.02, 130], [1.22, -150], [1.36, -172], [1.95, -80]],
	pitch: [[0, -15], [0.42, 48], [0.90, 54], [1.02, 12], [1.1, -5], [1.22, -2], [1.4, 8], [1.95, -20]],
	elbow_out: [[0, 0.2], [0.42, 0.40], [0.96, 0.46], [1.08, 0.75], [1.22, 0.6], [1.95, 0.3]],
	elbow_up: [[0, 1.95], [0.42, 2.1], [0.92, 2.1], [1.10, 1.80], [1.22, 1.75], [1.95, 1.85]],
	both: [[0, 0], [0.26, 1], [1.18, 1], [1.34, 0]],
	coil: [[0, 0], [0.42, 0.95, 0.6], [0.96, 1.0], [1.18, -0.75], [1.4, -0.85], [1.95, 0]],
	crouch: [[0, 0], [0.42, 0.78], [0.96, 0.95], [1.15, 0.45], [1.5, 0.35], [1.95, 0]],
	lean: [[0, 0], [0.42, 0.35], [0.96, 0.45], [1.15, 0.55], [1.5, 0.3], [1.95, 0]],
	lunge: [[0, 0], [0.42, 0.75], [1.3, 1], [1.95, 0]],
	heat: [[0, 0], [0.18, 0.7], [0.96, 1], [1.25, 0.9], [1.6, 0]],
});
A.tall_big = anim(1.95, [[0, 'tell'], [0.94, 'step', [22]], [1.04, 'strike_on', ['Edge']], [1.12, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/AheadTall")' }]], [1.17, 'stop'], [1.19, 'strike_off', ['Edge']], [1.21, 'recover'], [1.28, 'chain']], {
	armed: [[0, 0.8], [0.14, 1], [1.5, 1], [1.95, 0]],
	yaw: [[0, 20], [0.42, 24], [0.94, 20], [1.1, 0], [1.95, 30]],
	pitch: [[0, 40], [0.42, 92, 0.5], [0.97, 100], [1.04, 92], [1.16, -27], [1.45, -28], [1.95, -25]],
	elbow_out: [[0, 0.3], [0.42, 0.0], [0.97, -0.06], [1.10, 0.62], [1.18, 0.72], [1.95, 0.35]],
	elbow_up: [[0, 2.0], [0.42, 3.15], [0.97, 3.25], [1.08, 2.4], [1.18, 1.45], [1.95, 1.8]],
	edge: [[0, 90]],
	both: [[0, 0], [0.26, 1], [1.30, 1], [1.5, 0]],
	coil: [[0, 0]],
	crouch: [[0, 0], [0.42, -0.35], [0.97, -0.45], [1.15, 0.9], [1.45, 0.9], [1.95, 0]],
	lean: [[0, 0], [0.42, -0.8], [0.97, -1.0], [1.16, 1.0], [1.45, 0.95], [1.95, 0]],
	lunge: [[0, 0], [0.42, 0.25], [0.97, 0.3], [1.12, 1], [1.5, 1], [1.95, 0]],
	heat: [[0, 0], [0.18, 0.7], [0.97, 1], [1.25, 0.9], [1.6, 0]],
});
// -- inside a string: each starts from where the blade ended up, half a second after the last one hit (any faster and nobody could guard them one by one)
const quick = w => [[0, 'tell'], [0.22, 'step', [16]], [0.30, 'strike_on', ['Edge']], [0.37, 'shoot', [{ raw: '0' }, w]], [0.44, 'stop'], [0.46, 'strike_off', ['Edge']], [0.48, 'recover'], [0.50, 'chain']];
const FLAT = { raw: 'NodePath("Body/Rig/Ahead")' }, TALL = { raw: 'NodePath("Body/Rig/AheadTall")' };
const rest = { armed: [[0, 1], [0.62, 1], [0.95, 0]], lunge: [[0, 0.6], [0.28, 0.4], [0.40, 0.95], [0.60, 0.9], [0.95, 0]], heat: [[0, 0]] };
A.back = anim(0.95, quick(FLAT), { ...rest,
	yaw: [[0, -128], [0.16, -112, 0.5], [0.27, -118], [0.30, -108], [0.45, 112], [0.56, 126], [0.95, 60]],
	pitch: [[0, 0], [0.16, 22], [0.27, 20], [0.31, 4], [0.45, -5], [0.95, -20]],
	elbow_out: [[0, 0.1], [0.2, 0.06], [0.36, 0.66], [0.45, 0.6], [0.95, 0.3]],
	elbow_up: [[0, 1.8], [0.2, 1.95], [0.32, 1.72], [0.45, 1.64], [0.95, 1.85]],
	coil: [[0, -0.35], [0.2, -0.5], [0.40, 0.3], [0.56, 0.35], [0.95, 0]],
	lean: [[0, 0.4], [0.2, 0.1], [0.34, 0.5], [0.56, 0.4], [0.95, 0]],
});
A.side_next = anim(0.95, quick(FLAT), { ...rest,
	yaw: [[0, 126], [0.16, 108, 0.5], [0.27, 114], [0.30, 106], [0.45, -112], [0.56, -126], [0.95, -60]],
	pitch: [[0, 0], [0.16, 22], [0.27, 20], [0.31, 4], [0.45, -5], [0.95, -20]],
	elbow_out: [[0, 0.5], [0.2, 0.36], [0.36, 0.75], [0.45, 0.55], [0.95, 0.3]],
	elbow_up: [[0, 1.8], [0.2, 1.95], [0.32, 1.72], [0.45, 1.64], [0.95, 1.85]],
	coil: [[0, 0.3], [0.2, 0.2], [0.40, -0.3], [0.56, -0.35], [0.95, 0]],
	lean: [[0, 0.4], [0.2, 0.1], [0.34, 0.5], [0.56, 0.4], [0.95, 0]],
});
A.tall_next = anim(0.95, quick(TALL), { ...rest,
	yaw: [[0, 70], [0.18, 66, 0.5], [0.27, 62], [0.37, 1], [0.48, -2], [0.95, 30]],
	pitch: [[0, 30], [0.18, 70, 0.5], [0.27, 78], [0.31, 72], [0.425, -33], [0.58, -35], [0.95, -25]],
	elbow_out: [[0, 0.3], [0.18, 0.12], [0.27, 0.05], [0.36, 0.62], [0.45, 0.66], [0.95, 0.35]],
	elbow_up: [[0, 2.0], [0.18, 2.65], [0.27, 2.75], [0.37, 2.2], [0.45, 1.65], [0.95, 1.8]],
	edge: [[0, 90]],
	lean: [[0, 0.2], [0.2, -0.35], [0.28, -0.4], [0.42, 0.8], [0.60, 0.7], [0.95, 0]],
	crouch: [[0, 0.1], [0.2, -0.1], [0.28, -0.1], [0.44, 0.35], [0.60, 0.3], [0.95, 0]],
});
// -- it missed you and went past, or you're behind it: round, backhanded, on the spot
A.behind = anim(1.0, [[0, 'tell'], [0.34, 'step', [16]], [0.40, 'strike_on', ['Edge']], [0.48, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/Ahead")' }]], [0.54, 'stop'], [0.56, 'strike_off', ['Edge']], [0.575, 'recover'], [0.60, 'chain']], {
	armed: [[0, 1], [0.70, 1], [1.0, 0]],
	yaw: [[0, -80], [0.24, -140, 0.5], [0.37, -145], [0.41, -125], [0.555, 112], [0.66, 125], [1.0, 70]],
	pitch: [[0, -10], [0.24, 8], [0.41, 2], [0.555, -4], [1.0, -20]],
	elbow_out: [[0, 0.1], [0.24, 0.1], [0.46, 0.66], [0.555, 0.72], [1.0, 0.35]],
	elbow_up: [[0, 1.9], [0.24, 1.9], [0.46, 1.75], [1.0, 1.9]],
	coil: [[0, 0], [0.24, -0.55], [0.37, -0.6], [0.54, 0.35], [1.0, 0]],
	lean: [[0, 0], [0.45, 0.45], [1.0, 0]],
	lunge: [[0, 0.5], [0.45, 0.9], [0.7, 0.8], [1.0, 0]],
	heat: [[0, 0]],
});
// -- the rush: the point at you, then it's there
A.rush = anim(1.3, [[0, 'tell'], [0.44, 'strike_on', ['Edge']], [0.45, 'leap_at_you', [0.34, 0.25]], [0.82, 'strike_off', ['Edge']], [0.835, 'recover'], [0.85, 'chain']], {
	armed: [[0, 0.8], [0.14, 1], [0.95, 1], [1.3, 0]],
	yaw: [[0, 60], [0.2, 14], [0.44, 8], [0.52, 2], [0.95, -6], [1.3, 30]],
	pitch: [[0, 0], [0.2, 6], [0.44, 4], [0.52, -4], [0.95, -8], [1.3, -25]],
	elbow_out: [[0, 0], [0.2, -0.42], [0.42, -0.52], [0.50, 0.80], [0.9, 0.80], [1.3, 0.35]],
	elbow_up: [[0, 2.0], [0.2, 2.05], [0.42, 2.05], [0.50, 1.85], [0.9, 1.75], [1.3, 1.85]],
	edge: [[0, 0]],
	coil: [[0, 0], [0.2, 0.6], [0.42, 0.75], [0.52, -0.35], [0.9, -0.3], [1.3, 0]],
	crouch: [[0, 0], [0.2, 0.5], [0.42, 0.65], [0.52, 0.35], [0.9, 0.5], [1.3, 0]],
	lean: [[0, 0], [0.2, 0.5], [0.42, 0.6], [0.52, 1], [0.8, 1], [0.95, 0.3], [1.3, 0]],
	lunge: [[0, 0], [0.3, 0.8], [0.5, 1], [0.95, 1], [1.3, 0]],
	heat: [[0, 0]],
});
// -- the flying cut: the same flat swing, from far off, and what it cut keeps going
A.cut = anim(1.25, [[0, 'tell'], [0.60, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/Muzzle")' }]], [0.66, 'recover'], [0.68, 'chain']], {
	armed: [[0, 0.6], [0.14, 1], [0.92, 1], [1.25, 0]],
	yaw: [[0, 90], [0.36, 150, 0.5], [0.52, 156], [0.56, 130], [0.69, -115], [0.80, -130], [1.25, -60]],
	pitch: [[0, -15], [0.36, 20], [0.52, 18], [0.58, 6], [0.69, 4], [1.25, -20]],
	elbow_out: [[0, 0.2], [0.36, 0.36], [0.52, 0.4], [0.61, 0.78], [0.69, 0.6], [1.25, 0.3]],
	elbow_up: [[0, 1.95], [0.36, 2.1], [0.52, 2.1], [0.61, 1.85], [1.25, 1.85]],
	coil: [[0, 0], [0.36, 0.55], [0.52, 0.6], [0.68, -0.5], [0.85, -0.5], [1.25, 0]],
	crouch: [[0, 0], [0.36, 0.3], [0.52, 0.35], [0.68, 0.15], [1.25, 0]],
	lean: [[0, 0], [0.36, -0.2], [0.52, -0.2], [0.66, 0.6], [1.25, 0]],
	lunge: [[0, 0], [0.36, 0.7], [0.9, 0.9], [1.25, 0]],
	heat: [[0, 0]],
});
// -- from far off it draws a shape in the air, all the while in front of it, and it flies at you when it's done (ShotDef.draws, its time from 'shoot' on; whole after 0.7 of it)
const shape = (len, at, off, m) => [[0, 'tell'], [at, 'shoot', [{ raw: '0' }, { raw: `NodePath("Body/Rig/${m}")` }]], [off + 0.03, 'recover'], [off + 0.2, 'chain']];
A.cross = anim(1.75, shape(1.75, 0.36, 1.26, 'AheadCross'), {   // (two cuts, each from over a shoulder down across itself; then it shoves the cross at you)
	armed: [[0, 0.8], [0.14, 1], [1.45, 1], [1.75, 0]],
	yaw: [[0, 40], [0.32, 52, 0.5], [0.40, 44], [0.62, -58], [0.72, -54], [0.82, 46], [1.0, 60], [1.16, 16], [1.28, 0], [1.75, 40]],
	pitch: [[0, 30], [0.32, 92], [0.40, 84], [0.58, -28], [0.69, 88], [0.82, -22], [1.0, -20], [1.16, 10], [1.28, 4], [1.75, -20]],
	elbow_out: [[0, 0.3], [0.32, 0.1], [0.58, 0.7], [0.69, 0.1], [0.85, 0.7], [1.12, -0.3], [1.26, 0.8], [1.75, 0.35]],
	elbow_up: [[0, 2.0], [0.32, 2.6], [0.58, 1.6], [0.69, 2.5], [0.85, 1.6], [1.12, 1.9], [1.26, 1.85], [1.75, 1.85]],
	edge: [[0, 45], [0.60, 45], [0.69, -45], [1.75, -45]],
	coil: [[0, 0], [0.32, 0.4], [0.60, -0.4], [0.86, 0.4], [1.12, 0.5], [1.28, -0.3], [1.75, 0]],
	crouch: [[0, 0], [0.32, -0.15], [0.60, 0.3], [0.69, 0], [0.86, 0.35], [1.12, 0.45], [1.28, 0.3], [1.75, 0]],
	lean: [[0, 0], [0.32, -0.4], [0.60, 0.4], [0.69, -0.2], [0.86, 0.4], [1.12, -0.2], [1.27, 1.0], [1.75, 0]],
	lunge: [[0, 0], [1.1, 0.3], [1.27, 1], [1.45, 1], [1.75, 0]],
});
A.wheel = anim(2.05, shape(2.05, 0.46, 1.56, 'AheadWheel'), {   // (the blade goes all the way round once: from the floor, out to its side, over its head, and down the other side)
	armed: [[0, 0.8], [0.14, 1], [1.75, 1], [2.05, 0]],
	yaw: [[0, 20], [0.42, 4, 0.5], [0.62, 84], [0.82, 4], [1.02, -84], [1.22, -4], [1.4, 24], [1.56, 0], [2.05, 40]],
	pitch: [[0, -20], [0.42, -42, 0.5], [0.62, 10], [0.82, 96], [1.02, 10], [1.22, -38], [1.4, 60], [1.56, 2], [2.05, -20]],
	elbow_out: [[0, 0.3], [0.42, 0.5], [0.62, 0.7], [0.82, 0.3], [1.02, 0.5], [1.22, 0.5], [1.4, -0.1], [1.56, 0.8], [2.05, 0.35]],
	elbow_up: [[0, 1.9], [0.42, 1.45], [0.62, 1.9], [0.82, 2.9], [1.02, 2.0], [1.22, 1.45], [1.4, 2.6], [1.56, 1.85], [2.05, 1.85]],
	both: [[0, 0], [0.26, 1], [1.62, 1], [1.8, 0]],
	coil: [[0, 0], [0.62, 0.5], [0.82, 0], [1.02, -0.5], [1.22, 0], [2.05, 0]],
	crouch: [[0, 0], [0.42, 0.8], [0.82, -0.4], [1.22, 0.7], [1.4, 0.1], [1.56, 0.5], [2.05, 0]],
	lean: [[0, 0], [0.42, 0.4], [0.82, -0.6], [1.22, 0.3], [1.4, -0.6], [1.56, 1], [2.05, 0]],
	lunge: [[0, 0], [0.42, 0.4], [1.4, 0.4], [1.56, 1], [1.75, 1], [2.05, 0]],
	heat: [[0, 0], [0.2, 0.7], [0.5, 1], [1.6, 0.9], [1.9, 0]],
});
A.wide = anim(2.0, shape(2.0, 0.56, 1.56, 'AheadWide'), {   // (low, the whole body behind it: one long cut from its one side to its other)
	armed: [[0, 0.8], [0.14, 1], [1.7, 1], [2.0, 0]],
	yaw: [[0, 90], [0.42, 118, 0.5], [0.54, 124], [0.74, 70], [0.94, 0], [1.20, -120], [1.42, -140], [1.56, -60], [2.0, 20]],
	pitch: [[0, -15], [0.42, -6], [0.54, -8], [0.94, -14], [1.20, -8], [1.42, -4], [1.56, 2], [2.0, -20]],
	elbow_out: [[0, 0.2], [0.42, 0.45], [0.74, 0.75], [0.94, 0.8], [1.20, 0.6], [2.0, 0.3]],
	elbow_up: [[0, 1.9], [0.42, 1.5], [0.94, 1.4], [1.20, 1.45], [2.0, 1.85]],
	both: [[0, 0], [0.26, 1], [1.5, 1], [1.7, 0]],
	coil: [[0, 0], [0.42, 1, 0.6], [0.54, 1], [1.20, -0.9], [1.42, -1], [1.58, -0.4], [2.0, 0]],
	crouch: [[0, 0], [0.42, 1], [1.42, 1], [1.6, 0.6], [2.0, 0]],
	lean: [[0, 0], [0.42, 0.5], [1.42, 0.4], [1.56, 0.9], [2.0, 0]],
	lunge: [[0, 0], [0.42, 0.9], [1.7, 1], [2.0, 0]],
	heat: [[0, 0], [0.2, 0.7], [0.5, 1], [1.6, 0.9], [1.85, 0]],
});
// -- its answers: you dashed, it's there as your dash ends; you jumped, it cuts where you land; you slid, the blade comes up out of the floor ahead of you
A.after_dash = anim(1.05, [[0, 'tell'], [0.28, 'strike_on', ['Edge']], [0.29, 'leap_at_you', [0.24, 0.12]], [0.58, 'strike_off', ['Edge']], [0.60, 'recover'], [0.62, 'chain']], {
	armed: [[0, 1], [0.72, 1], [1.05, 0]],
	yaw: [[0, 80], [0.16, 112, 0.5], [0.36, 122], [0.42, 100], [0.56, -112], [0.66, -126], [1.05, -60]],
	pitch: [[0, -10], [0.16, 16], [0.36, 12], [0.44, 2], [0.56, -5], [1.05, -20]],
	elbow_out: [[0, 0.2], [0.18, 0.34], [0.40, 0.4], [0.48, 0.75], [0.56, 0.55], [1.05, 0.3]],
	elbow_up: [[0, 1.9], [0.18, 1.8], [0.44, 1.68], [1.05, 1.85]],
	coil: [[0, 0], [0.16, 0.3], [0.38, 0.35], [0.54, -0.35], [1.05, 0]],
	crouch: [[0, 0], [0.16, 0.55], [0.30, 0.4], [0.6, 0.2], [1.05, 0]],
	lean: [[0, 0], [0.16, 0.5], [0.32, 1], [0.55, 0.7], [1.05, 0]],
	lunge: [[0, 0.3], [0.2, 0.8], [0.4, 1], [0.7, 0.9], [1.05, 0]],
});
A.landing = anim(1.1, [[0, 'tell'], [0.30, 'plant'], [0.42, 'step', [16]], [0.46, 'strike_on', ['Edge']], [0.58, 'stop'], [0.62, 'strike_off', ['Edge']], [0.635, 'recover'], [0.65, 'chain']], {
	armed: [[0, 1], [0.78, 1], [1.1, 0]],
	yaw: [[0, 40], [0.22, 34, 0.5], [0.42, 30], [0.52, 1], [0.64, -2], [1.1, 30]],
	pitch: [[0, 20], [0.22, 88, 0.5], [0.42, 96], [0.47, 88], [0.585, -33], [0.74, -35], [1.1, -25]],
	elbow_out: [[0, 0.3], [0.22, 0.08], [0.42, 0.02], [0.52, 0.62], [0.61, 0.66], [1.1, 0.35]],
	elbow_up: [[0, 2.0], [0.22, 2.75], [0.42, 2.95], [0.53, 2.2], [0.61, 1.6], [1.1, 1.8]],
	edge: [[0, 90]],
	lean: [[0, 0], [0.22, -0.4], [0.42, -0.5], [0.58, 0.85], [0.76, 0.7], [1.1, 0]],
	crouch: [[0, 0], [0.22, -0.15], [0.42, -0.25], [0.60, 0.5], [0.76, 0.4], [1.1, 0]],
	lunge: [[0, 0.3], [0.4, 0.3], [0.56, 0.95], [0.76, 0.9], [1.1, 0]],
});
A.floor = anim(1.2, [[0, 'tell'], [0.24, 'stab', [{ raw: '0' }]], [0.80, 'recover'], [0.84, 'chain']], {
	armed: [[0, 1], [0.9, 1], [1.2, 0]],
	yaw: [[0, 20], [0.24, 4], [1.2, 20]],
	pitch: [[0, 10], [0.13, 70, 0.5], [0.16, 60], [0.24, -80], [0.78, -80], [1.0, -30], [1.2, -20]],
	elbow_out: [[0, 0.3], [0.13, 0.15], [0.24, 0.42], [0.8, 0.42], [1.2, 0.35]],
	elbow_up: [[0, 2.0], [0.13, 3.05], [0.24, 1.75], [0.78, 1.7], [1.2, 1.9]],
	edge: [[0, 90]],
	both: [[0, 0], [0.12, 1], [0.8, 1], [1.0, 0]],
	crouch: [[0, 0], [0.13, -0.35], [0.24, 0.85], [0.78, 0.8], [1.2, 0]],
	lean: [[0, 0], [0.13, -0.5], [0.24, 0.7], [0.78, 0.6], [1.2, 0]],
	lunge: [[0, 0], [0.24, 0.8], [0.8, 0.8], [1.2, 0]],
	heat: [[0, 0], [0.1, 0.9], [0.5, 1], [0.8, 0.7], [1.0, 0]],
});
// -- you keep cutting it without having earned it: its blade comes up before it, held in both hands, and waits for yours; then the swing back
A.guard = anim(1.05, [[0, 'tell'], [0.16, 'guard_up'], [0.86, 'guard_down'], [0.87, 'recover'], [0.88, 'chain']], {
	armed: [[0, 1], [0.92, 1], [1.05, 0]],
	yaw: [[0, 0], [0.14, -88, 0.5], [0.86, -88], [1.05, -40]],
	pitch: [[0, 0], [0.14, 14, 0.5], [0.86, 14], [1.05, -15]],
	elbow_out: [[0, 0.1], [0.14, -0.62], [0.86, -0.62], [1.05, 0.2]],
	elbow_up: [[0, 1.9], [0.14, 1.78], [0.86, 1.78], [1.05, 1.9]],
	elbow_fwd: [[0, 0], [0.14, 0.42], [0.86, 0.42], [1.05, 0]],
	edge: [[0, 0], [0.14, 90], [0.86, 90], [1.05, 0]],
	coil: [[0, 0], [0.14, 0.75], [0.86, 0.75], [1.05, 0]],
	both: [[0, 0], [0.12, 1], [0.86, 1], [1.0, 0]],
	crouch: [[0, 0], [0.14, 0.45], [0.86, 0.45], [1.05, 0]],
	lean: [[0, 0], [0.14, 0.25], [0.86, 0.25], [1.05, 0]],
	lunge: [[0, 0.3], [0.14, 0.9], [0.86, 0.9], [1.05, 0.2]],
});
A.swing_back = anim(1.0, [[0, 'tell'], [0.36, 'step', [16]], [0.44, 'strike_on', ['Edge']], [0.58, 'stop'], [0.60, 'strike_off', ['Edge']], [0.62, 'recover'], [0.64, 'chain']], { ...rest,
	yaw: [[0, 80], [0.26, 112, 0.5], [0.40, 118], [0.44, 108], [0.59, -112], [0.70, -126], [1.0, -60]],
	pitch: [[0, 34], [0.26, 22], [0.40, 18], [0.45, 4], [0.59, -5], [1.0, -20]],
	elbow_out: [[0, -0.1], [0.26, 0.34], [0.40, 0.36], [0.50, 0.75], [0.59, 0.55], [1.0, 0.3]],
	elbow_up: [[0, 1.75], [0.26, 1.92], [0.44, 1.72], [0.59, 1.64], [1.0, 1.85]],
	coil: [[0, 0.1], [0.26, 0.3], [0.40, 0.32], [0.54, -0.3], [0.70, -0.35], [1.0, 0]],
	lean: [[0, 0.2], [0.26, 0], [0.48, 0.5], [0.70, 0.4], [1.0, 0]],
	lunge: [[0, 0.8], [0.3, 0.5], [0.52, 0.95], [0.74, 0.9], [1.0, 0]],
});
// -- it slips aside while you aim at it from far
A.slip = anim(0.34, [[0, 'tell'], [0.02, 'step_aside', [26]], [0.22, 'stop'], [0.24, 'recover']], { lean: [[0, 0], [0.08, 0.7], [0.34, 0]], crouch: [[0, 0], [0.08, 0.45], [0.34, 0]], lunge: [[0, 0], [0.08, 0.8], [0.34, 0]] });
// (open: thrown back, then the blade hangs off its arm, its point on the floor, its chest bare)
A.down = anim(0.5, [], { stagger: [[0, 0.4], [0.07, 1], [0.12, 0.9], [0.28, 0.1], [0.5, 0.06]], lean: [[0, 0], [0.12, 0], [0.3, 0.75], [0.5, 0.8]], crouch: [[0, 0.1], [0.12, 0.3], [0.3, 0.6], [0.5, 0.62]],
	armed: [[0, 0.4], [0.08, 0.5], [0.22, 1], [0.5, 1]],
	yaw: [[0, 100], [0.22, 118], [0.5, 120]],
	pitch: [[0, 40], [0.08, 46], [0.24, -24], [0.5, -26]],
	elbow_out: [[0, 0.3], [0.5, 0.42]],
	elbow_up: [[0, 1.9], [0.08, 2.0], [0.24, 1.42], [0.5, 1.38]],
});
// -- its health is gone (LastAct): the body goes limp, hung on a blade that stands in the floor; the blade drags it round the hall; down in the middle; falling, its point up at you
A.end_limp = anim(0.7, [], { stagger: [[0, 0.5], [0.08, 0.7], [0.3, 0]],
	armed: [[0, 0.6], [0.16, 1]],
	yaw: [[0, 60], [0.12, 30], [0.2, 8]],
	pitch: [[0, 30], [0.12, 70], [0.2, -84]],
	elbow_out: [[0, 0.3], [0.2, 0.55]],
	elbow_up: [[0, 1.9], [0.12, 2.7], [0.2, 2.35]],
	edge: [[0, 90]],
	crouch: [[0, 0], [0.2, 0.1], [0.32, 1.0]],
	lean: [[0, 0], [0.2, 0.2], [0.36, 1.0]],
});
A.end_round = anim(1.0, [], { towed: [[0, 1]], armed: [[0, 1]],
	yaw: [[0, 34]], pitch: [[0, -46]], elbow_out: [[0, 0.62]], elbow_up: [[0, 1.42]], elbow_fwd: [[0, 0.5]], edge: [[0, 90]], crouch: [[0, 0.7]], lean: [[0, 1]],
});
A.end_down = anim(0.65, [], { armed: [[0, 1]],
	yaw: [[0, 34], [0.15, 6], [0.65, 0]],
	pitch: [[0, -46], [0.2, 60], [0.42, 104], [0.65, -84]],
	elbow_out: [[0, 0.5], [0.42, 0], [0.65, 0.55]],
	elbow_up: [[0, 1.5], [0.2, 2.6], [0.42, 3.2], [0.65, 1.9]],
	edge: [[0, 90]], both: [[0, 0], [0.2, 1], [0.65, 1]],
	towed: [[0, 1], [0.15, 0.2], [0.3, 0]],
	crouch: [[0, 0.5], [0.4, -0.4], [0.65, 0.9]],
	lean: [[0, 1], [0.4, -1], [0.65, 1]],
	lunge: [[0, 0], [0.65, 0.8]],
});
A.end_fall = anim(0.9, [], { armed: [[0, 1]],
	yaw: [[0, 0], [0.9, 10]], pitch: [[0, -84], [0.5, 60], [0.9, 82]],
	elbow_out: [[0, 0.5], [0.9, 0.3]], elbow_up: [[0, 1.9], [0.9, 2.7]], edge: [[0, 90]],
	both: [[0, 1], [0.3, 0]],
	towed: [[0, 0], [0.9, 0.35]],
	crouch: [[0, 0.9], [0.9, 0.2]], lean: [[0, 1], [0.9, -0.9]], lunge: [[0, 0.8], [0.9, 0.3]],
});
// -- its way into the hall (WayIn): it stands in the hole it cut, the blade hanging out beside it; then over its head, and down
A.in_stand = anim(0.5, [], { armed: [[0, 1]],
	yaw: [[0, 60], [0.5, 48]], pitch: [[0, -52], [0.5, -40]], elbow_out: [[0, 0.5]], elbow_up: [[0, 1.7], [0.5, 1.85]], edge: [[0, 90]],
	crouch: [[0, 0.05], [0.3, 0.1], [0.5, 0.75]], lean: [[0, 0.15], [0.3, 0.25], [0.5, 0.7]],
	heat: [[0, 0]],
});
A.in_leap = anim(0.5, [], { armed: [[0, 1]],
	yaw: [[0, 48], [0.14, 10], [0.36, 0], [0.5, -18]],
	pitch: [[0, -40], [0.16, 70], [0.34, 100], [0.5, -34]],
	elbow_out: [[0, 0.4], [0.34, 0.05], [0.5, 0.62]],
	elbow_up: [[0, 1.85], [0.34, 3.0], [0.5, 1.5]],
	edge: [[0, 90]], both: [[0, 0], [0.16, 1], [0.5, 0.4]],
	towed: [[0, 0], [0.18, 0.5], [0.42, 0]],
	crouch: [[0, 0.75], [0.1, -0.4], [0.4, -0.2], [0.5, 1.0]],
	lean: [[0, 0.7], [0.3, -0.7], [0.5, 0.9]],
	lunge: [[0, 0.2], [0.4, 0.4], [0.5, 1]],
});
// -- (the fall) it leaps to another piece: down low, off with the blade swung up before it, and down
A.away = anim(1.35, [[0, 'tell'], [0.26, 'leap', [0.85, 7]], [1.12, 'recover']], { armed: [[0, 1], [1.1, 1], [1.35, 0]],
	yaw: [[0, 60], [0.2, 100], [0.34, 20], [0.8, 0], [1.1, -18], [1.35, 40]],
	pitch: [[0, -15], [0.2, -50], [0.4, 70], [0.8, 96], [1.11, -34], [1.35, -20]],
	elbow_out: [[0, 0.35], [0.2, 0.5], [0.4, 0.2], [0.8, 0.1], [1.11, 0.62], [1.35, 0.35]],
	elbow_up: [[0, 1.95], [0.2, 1.5], [0.4, 2.6], [0.8, 3.0], [1.11, 1.5], [1.35, 1.9]],
	both: [[0, 0], [0.4, 0.2], [0.6, 1], [1.1, 0.6], [1.35, 0]],
	towed: [[0, 0], [0.26, 0.1], [0.45, 0.6], [0.95, 0.4], [1.08, 0]],
	crouch: [[0, 0], [0.22, 0.9], [0.34, -0.4], [0.95, -0.2], [1.13, 1.0], [1.35, 0.1]],
	lean: [[0, 0], [0.22, 0.7], [0.5, -0.5], [1.12, 0.9], [1.35, 0]],
	lunge: [[0, 0], [0.5, 0.4], [1.12, 1], [1.35, 0.1]],
	heat: [[0, 0]],
});
// -- (the fall) up on its wall: cut after cut as it runs, a whole run of one kind. Each kind swings its own way: to and fro; down from one shoulder, then the other;
//    all the way round; low and wide
const inARow = (n, gap, o) => {
	const at = [...Array(n)].map((_, i) => +(0.62 + i * gap).toFixed(3)), over = at[n - 1], len = over + 0.8, x = { yaw: [], pitch: [], elbow_out: [], elbow_up: [], coil: [] };
	at.forEach((s, i) => { for (const ch in x) for (const [d, v] of o.swing[ch]) x[ch].push([+(s + d).toFixed(3), ch === 'yaw' || ch === 'coil' ? v * (i % 2 ? -1 : 1) : v]); });
	for (const ch in x) x[ch] = [[0, o.from[ch]], ...x[ch], [len, { yaw: -60, pitch: -20, elbow_out: 0.3, elbow_up: 1.85, coil: 0 }[ch]]];
	return anim(len, [[0, 'tell'], [0.62, 'shoot', [{ raw: '0' }, { raw: 'NodePath("Body/Rig/Muzzle")' }]], [over + 0.2, 'recover'], [over + 0.42, 'chain']], {
		armed: [[0, 0.6], [0.14, 1], [over + 0.25, 1], [len, 0]], ...x,
		...(o.both ? { both: [[0, 0], [0.26, 1], [over + 0.2, 1], [over + 0.4, 0]] } : {}),
		crouch: [[0, 0], [0.36, o.low], [over + 0.1, o.low], [len, 0]], lean: [[0, 0], [0.36, o.back ?? -0.2], [0.66, 0.45], [over + 0.1, 0.45], [len, 0]],
		lunge: [[0, 0], [0.36, 0.5], [over + 0.1, 0.6], [len, 0]], heat: [[0, 0]],
	});
};
A.flurry = inARow(5, 0.45, { low: 0.3, from: { yaw: 90, pitch: -15, elbow_out: 0.2, elbow_up: 1.95, coil: 0 }, swing: {
	yaw: [[-0.14, 140], [-0.08, 146], [0.08, -105], [0.2, -122]], pitch: [[-0.14, 20], [-0.08, 18], [0, 4], [0.08, 0], [0.2, 26]],
	elbow_out: [[-0.14, 0.32], [0, 0.78], [0.2, 0.32]], elbow_up: [[-0.14, 2.1], [0, 1.82], [0.2, 2.1]], coil: [[-0.14, 0.55], [0.08, -0.45], [0.2, -0.55]] } });
A.crosses = inARow(4, 0.6, { low: 0.1, back: -0.45, from: { yaw: 40, pitch: 30, elbow_out: 0.3, elbow_up: 2.0, coil: 0 }, swing: {
	yaw: [[-0.2, 52], [-0.14, 46], [-0.04, -56], [0.02, -54], [0.12, 48], [0.3, -48]], pitch: [[-0.2, 92], [-0.14, 84], [-0.04, -28], [0.02, 86], [0.12, -26], [0.3, 70]],
	elbow_out: [[-0.2, 0.1], [-0.04, 0.7], [0.02, 0.1], [0.12, 0.7], [0.3, 0.2]], elbow_up: [[-0.2, 2.6], [-0.04, 1.6], [0.02, 2.5], [0.12, 1.6], [0.3, 2.4]], coil: [[-0.2, 0.4], [-0.04, -0.4], [0.12, 0.4], [0.3, -0.3]] } });
A.wheels = inARow(3, 0.8, { low: 0.35, both: true, from: { yaw: 20, pitch: -20, elbow_out: 0.3, elbow_up: 1.9, coil: 0 }, swing: {
	yaw: [[-0.24, 4], [-0.16, 84], [-0.08, 4], [0, -84], [0.08, -4], [0.3, -12]], pitch: [[-0.24, -42], [-0.16, 10], [-0.08, 96], [0, 10], [0.08, -38], [0.3, -30]],
	elbow_out: [[-0.24, 0.5], [-0.16, 0.7], [-0.08, 0.3], [0.08, 0.5]], elbow_up: [[-0.24, 1.45], [-0.16, 1.9], [-0.08, 2.9], [0, 2.0], [0.08, 1.45]], coil: [[-0.24, 0], [-0.16, 0.5], [0, -0.5], [0.12, 0]] } });
A.wides = inARow(3, 0.8, { low: 1, back: 0.5, both: true, from: { yaw: 90, pitch: -15, elbow_out: 0.2, elbow_up: 1.9, coil: 0 }, swing: {
	yaw: [[-0.22, 118], [-0.12, 124], [0, 20], [0.1, -116], [0.28, -120]], pitch: [[-0.22, -6], [-0.12, -8], [0, -14], [0.1, -8], [0.28, -6]],
	elbow_out: [[-0.22, 0.45], [0, 0.8], [0.1, 0.6], [0.28, 0.45]], elbow_up: [[-0.22, 1.5], [0, 1.4], [0.1, 1.45], [0.28, 1.5]], coil: [[-0.22, 1], [-0.12, 1], [0.1, -0.9], [0.28, -1]] } });
// -- (the fall) off its wall at you: it draws in against the wall, flies, and cuts as it gets there; then it's off to another wall
A.pounce = anim(2.05, [[0, 'tell'], [0.80, 'leap_at_you', [0.72, 2.5]], [1.44, 'strike_on', ['Edge']], [1.68, 'strike_off', ['Edge']], [1.70, 'recover'], [1.80, 'chain']], {
	armed: [[0, 0.6], [0.16, 1], [1.75, 1], [2.05, 0]],
	yaw: [[0, 60], [0.40, 118, 0.5], [0.78, 126], [1.20, 132], [1.44, 112], [1.52, 40], [1.62, -80], [1.76, -112], [2.05, -60]],
	pitch: [[0, -15], [0.40, 22], [0.78, 26], [1.20, 34], [1.44, 12], [1.52, -2], [1.62, -10], [2.05, -20]],
	elbow_out: [[0, 0.3], [0.40, 0.34], [1.20, 0.42], [1.44, 0.78], [1.56, 0.62], [2.05, 0.35]],
	elbow_up: [[0, 1.95], [0.40, 2.1], [1.20, 2.25], [1.44, 1.75], [1.56, 1.55], [2.05, 1.85]],
	coil: [[0, 0], [0.40, 0.6], [1.30, 0.7], [1.54, -0.6], [1.75, -0.55], [2.05, 0]],
	crouch: [[0, 0], [0.34, 1.0, 0.5], [0.76, 1.15], [0.90, -0.3], [1.36, 0.1], [1.56, 0.7], [2.05, 0]],
	lean: [[0, 0], [0.40, 0.5], [0.90, 0.2], [1.36, 0.3], [1.54, 0.9], [2.05, 0]],
	lunge: [[0, 0], [0.40, 0.6], [1.10, 0.5], [1.54, 1], [2.05, 0]],
	towed: [[0, 0], [0.82, 0], [1.0, 0.45], [1.30, 0.2], [1.42, 0]],
	heat: [[0, 0]],
});
let o = '[gd_resource type="AnimationLibrary" format=3]\n\n';
for (const k in A) o += `[sub_resource type="Animation" id="a_${k}"]\n${A[k]}\n`;
o += `[resource]\n_data = {\n${Object.keys(A).map(k => `&"${k}": SubResource("a_${k}")`).join(',\n')}\n}\n`;
fs.writeFileSync('resources/kit/anims/blade_body.tres', o);

// ---------- sounds and moves
class Res {
	constructor(type) { this.type = type; this.ext = []; this.sub = []; this.n = 0; }
	e(kind, path) { let x = this.ext.find(z => z.path === path); if (!x) { x = { kind, path, id: 'x' + (this.ext.length + 1) }; this.ext.push(x); } return `ExtResource("${x.id}")`; }
	s(script, props) { const id = 'r' + (++this.n); this.sub.push(`[sub_resource type="Resource" id="${id}"]\nscript = ${this.e('Script', script)}\n${props.join('\n')}\n`); return `SubResource("${id}")`; }
	sound(layers, volume) {
		const ids = layers.map(l => this.s('res://scripts/kit/sound_layer.gd', [`wave = "${l.w}"`, `from_hz = ${l.a ?? 100}`, `to_hz = ${l.b ?? l.a ?? 100}`, `duration = ${l.d}`, `volume = ${l.v}`, ...['delay', 'attack', 'smooth', 'vibrato_hz', 'vibrato_depth'].filter(k => l[k] !== undefined).map(k => `${k} = ${l[k]}`)]));
		return this.s('res://scripts/kit/sound_def.gd', [`layers = Array[${this.e('Script', 'res://scripts/kit/sound_layer.gd')}]([${ids.join(', ')}])`, `volume = ${volume}`]);
	}
	write(file, script, props) {
		const main = `script = ${this.e('Script', script)}`;
		let o = `[gd_resource type="Resource" script_class="${this.type}" format=3]\n\n` + this.ext.map(x => `[ext_resource type="${x.kind}" path="${x.path}" id="${x.id}"]`).join('\n') + '\n\n' + this.sub.join('\n') + (this.sub.length ? '\n' : '') + `[resource]\n${main}\n${props.join('\n')}\n`;
		fs.writeFileSync(file, o);
	}
}
// (one you can parry: steel ringing up, bright and short. One you can't: low, growing, like something huge bowed.)
const RING = h => [{ w: 'sine', a: h, b: h * 1.5, d: 0.42, v: 0.20, attack: 0.05 }, { w: 'sine', a: h * 2.41, b: h * 3.5, d: 0.36, v: 0.11, attack: 0.07 }, { w: 'noise', d: 0.4, v: 0.14, attack: 0.16, smooth: 0.05 }];
const GROAN = h => [{ w: 'saw', a: h, b: h * 1.45, d: 1.0, v: 0.30, attack: 0.16, vibrato_hz: 11, vibrato_depth: 0.05 }, { w: 'saw', a: h * 1.51, b: h * 2.1, d: 1.0, v: 0.18, attack: 0.26, vibrato_hz: 9, vibrato_depth: 0.06 }, { w: 'sine', a: h * 0.5, b: h * 0.72, d: 1.0, v: 0.6, attack: 0.1 }, { w: 'noise', d: 0.95, v: 0.22, attack: 0.5, smooth: 0.7 }];
const WHOOSH = (big) => [{ w: 'noise', d: big ? 0.40 : 0.24, v: big ? 0.9 : 0.6, attack: big ? 0.07 : 0.04, smooth: big ? 0.6 : 0.35 }, { w: 'sine', a: big ? 620 : 1350, b: big ? 210 : 720, d: big ? 0.5 : 0.35, v: 0.13, attack: 0.03 }, ...(big ? [{ w: 'sine', a: 105, b: 38, d: 0.45, v: 0.7, attack: 0.02 }] : [])];
const HIT = 'res://scripts/kit/hit_def.gd', MOVE = 'res://scripts/kit/move_def.gd';
// What each is called in the Lab (some share a label).
const LAB = {
	side: 'Side cut',
	tall: 'Tall cut',
	back: 'Side cut back (next in a row)',
	side_next: 'Side cut (next in a row)',
	tall_next: 'Tall cut (next in a row)',
	side_big: 'Red side cut',
	tall_big: 'Red tall cut',
	behind: 'Cut behind it',
	rush: 'Rush',
	cut: 'Flying cut',
	cross: 'Cross drawn in the air',
	wheel: 'Wheel drawn in the air',
	wide: 'Cut as wide as the hall',
	after_dash: 'Cut at your dash',
	landing: 'Cut at your landing',
	floor: 'Blade out of the floor',
	guard: 'Guard',
	swing_back: 'Swing back after its guard',
	slip: 'Slip aside',
	away: 'Leap to another wall',
	pounce: 'Leap at you',
	flurry: 'Flying cuts, one after another',
	crosses: 'Crosses, one after another',
	wheels: 'Wheels, one after another',
	wides: 'Wide cuts, one after another',
};
function move(id, m) {
	const r = new Res('MoveDef'), p = [];
	p.push(`id = &"${id}"`, `label = "${m.label}"`, `lab_name = "${LAB[id]}"`, `codex_tell = "${m.tell}"`, `codex_answer = "${m.answer}"`);
	for (const [k, v] of Object.entries(m.set)) p.push(`${k} = ${v}`);
	if (m.follow) p.push(`followups = Array[StringName]([${m.follow.map(x => `&"${x}"`).join(', ')}])`);
	p.push(`tell = ${r.sound(m.sound[0], m.sound[1])}`);
	if (m.swing) p.push(`swing = ${r.sound(m.swing[0], m.swing[1])}`);
	if (m.hit) p.push(`hits = Array[${r.e('Script', HIT)}]([${r.s(HIT, ['shape = &"Edge"', `damage = ${m.hit.damage}`, `tags = PackedStringArray("melee"${m.hit.heavy ? ', "heavy"' : ''})`, ...(m.hit.flags ? [`flags = ${m.hit.flags}`] : []), `push = ${m.hit.push}`])}])`);
	if (m.volley) p.push(`volleys = Array[${r.e('Script', 'res://scripts/kit/volley_def.gd')}]([${r.e('Resource', m.volley)}])`);
	if (m.side) p.push(`at_your_dash = ${r.e('Resource', m.side)}`);
	if (m.stab) p.push(`stabs = Array[${r.e('Script', 'res://scripts/kit/stab_def.gd')}]([${r.e('Resource', m.stab)}])`);
	r.write(`resources/kit/${m.dir ?? 'blade'}/${id}.tres`, MOVE, p);
}
const near = { step_stops_at: 2.5, max_range: 14, max_angle: 120, hyper_armour: true, track_tell: 700, keeps_coming: 1, comes_to: 7 };
const V = n => `res://resources/kit/volleys/${n}.tres`;
const parry = { parry_down: 0.5 }, big = { habit: '"parries"' };
const none = 6;   // (can't block, can't parry: only dodge)
const miss = { after_miss: '&"rush"', after_miss_chance: 0.35, after_miss_times: 3 };
const first = { weight: 1.2, ...near, ...parry, cooldown: 0, followup_chance: 0.95, ...miss };
const next = { weight: 0, ...near, ...parry, max_range: 5.2, max_angle: 180, track_tell: 900, keeps_coming: 2.4, comes_to: 0, followup_chance: 0.82, ...miss };
const huge = { weight: 0.9, ...near, ...big, max_range: 16, track_tell: 420, cooldown: 2, followup_chance: 0.9, ...miss, after_miss_chance: 0.25 };
// (a swing that sends a cut has no hit of its own: the blade only sends it, the cut is what hurts. user, 2026-12-19)
const hit = { damage: 30, push: 6 }, light = [WHOOSH(false), 1.1];
move('side', { label: 'side cut', tell: 'one arm, the blade drawn back beside it, a short bright ring. The blade itself does nothing to you: the pale cut that flies off it does', answer: 'parry it, or slide under it', set: first, follow: ['back', 'tall_next', 'side_big', 'tall_big'], sound: [RING(720), 1.1], swing: light, volley: V('blade_flat') });
move('tall', { label: 'tall cut', tell: 'one arm, the blade up over its shoulder, a short bright ring. The pale cut that flies off it stands upright', answer: 'parry it, or step out of its line', set: first, follow: ['side_next', 'back', 'side_big', 'tall_big'], sound: [RING(980), 1.1], swing: light, volley: V('blade_tall') });
move('back', { label: 'side cut', tell: '', answer: '', set: next, follow: ['side_next', 'tall_next', 'side_big', 'tall_big'], sound: [RING(900), 1.0], swing: light, volley: V('blade_flat') });
move('side_next', { label: 'side cut', tell: '', answer: '', set: next, follow: ['back', 'tall_next', 'side_big', 'tall_big'], sound: [RING(800), 1.0], swing: light, volley: V('blade_flat') });
move('tall_next', { label: 'tall cut', tell: '', answer: '', set: next, follow: ['side_next', 'back', 'side_big', 'tall_big'], sound: [RING(1080), 1.0], swing: light, volley: V('blade_tall') });
move('side_big', { label: 'whole-body side cut', tell: 'its whole body winds up low, both hands on the blade, the blade burns red; the cut that flies off it is what hurts', answer: 'you can only dodge them: slide under, jump over, dash through. Always dash to the same side and a second one waits for you there: dash the other way', side: V('blade_side'), set: huge, follow: ['back', 'tall_next', 'tall_big'], sound: [GROAN(62), 1.25], swing: [WHOOSH(true), 1.3], volley: V('blade_flat_big') });
move('tall_big', { label: 'whole-body tall cut', tell: 'it stretches up over you, both hands on the blade, the blade burns red; the cut that flies off it is what hurts', answer: 'you can only dodge them: step or dash out of their line. Always dash to the same side and a second one waits for you there: dash the other way', side: V('blade_side'), set: huge, follow: ['side_next', 'back', 'side_big'], sound: [GROAN(78), 1.25], swing: [WHOOSH(true), 1.3], volley: V('blade_tall_big') });
move('behind', { label: 'cut behind it', tell: 'it spins on the spot, backhanded', answer: 'parry it, or slide under it', set: { weight: 0.35, max_range: 5, max_angle: 180, step_stops_at: 2.5, hyper_armour: true, track_tell: 1000, ...parry, cooldown: 1.5, followup_chance: 0.9 }, follow: ['side_next', 'tall_next', 'side_big', 'tall_big'], sound: [RING(860), 1.1], swing: light, volley: V('blade_flat') });
move('rush', { label: 'rush', tell: 'it drops low and points the blade at you', answer: 'parry it, or dash late', set: { weight: 0.9, min_range: 7, max_range: 45, max_angle: 180, needs_sight: true, hyper_armour: true, track_tell: 900, ...parry, cooldown: 1.2, leap_lead: 1, leap_lead_up: 1, leap_far: 30, leap_skid: 9, leap_bounce: 2, followup_chance: 0.9, after_miss: '&"behind"', after_miss_chance: 1, after_miss_times: 3 }, follow: ['back', 'tall_next', 'side_big', 'tall_big'], sound: [[...RING(560), { w: 'noise', d: 0.45, v: 0.3, attack: 0.3, smooth: 0.3 }], 1.2], swing: [WHOOSH(false), 1.5], hit: { damage: 30, push: 9 } });
move('cut', { label: 'flying cut', tell: 'it winds up from far off and cuts the air at you, then comes in behind it', answer: 'parry it back at it, slide under it or jump over it', set: { weight: 1.4, min_range: 8, max_range: 60, max_angle: 120, needs_sight: true, hyper_armour: true, track_tell: 900, cooldown: 1.8, followup_chance: 1, habit: '"dodges"' }, follow: ['rush'], sound: [[...RING(430), { w: 'saw', a: 130, b: 260, d: 0.5, v: 0.12, attack: 0.2 }], 1.2], volley: V('blade_cut') });
const drawn = { min_range: 14, max_range: 60, max_angle: 120, needs_sight: true, hyper_armour: true, track_tell: 900 };
move('cross', { label: 'cross', tell: 'from far off it draws a pale cross in the air before it', answer: 'parry it as it glints, or step in between its arms, to its side', set: { weight: 0.7, ...drawn, cooldown: 7, followup_chance: 0.7 }, follow: ['rush'], sound: [[...RING(520), { w: 'sine', a: 700, b: 1500, d: 0.8, v: 0.12, attack: 0.3 }], 1.3], volley: V('blade_cross') });
move('wheel', { label: 'wheel', tell: 'from far off it draws a huge red wheel in the air before it, all the way round', answer: 'you can only dodge it: jump through its middle', set: { weight: 0.7, ...drawn, cooldown: 9, followup_chance: 0 }, sound: [GROAN(58), 1.3], volley: V('blade_wheel') });
move('wide', { label: 'cut as wide as the hall', tell: 'from far off it goes down low and draws one red line from one side of the hall to the other', answer: 'you can only dodge it, and there is no way round it or under it: jump over it, be up on a wall, or dash through it', set: { weight: 0.5, ...drawn, cooldown: 12, followup_chance: 0 }, sound: [GROAN(48), 1.4], volley: V('blade_wide') });
const answer = { weight: 0, max_angle: 180, hyper_armour: true, cooldown: 0, track_tell: 1000 };
move('after_dash', { label: 'cut at your dash', tell: 'you dash: it drops low and is there as your dash ends', answer: 'parry it, or dash again another way', set: { ...answer, answers: '"dash"', ...parry, min_range: 3.5, max_range: 30, needs_sight: true, leap_lead: 1, leap_lead_up: 1, leap_far: 24, leap_skid: 4, leap_bounce: 2, followup_chance: 0.8, after_miss: '&"behind"', after_miss_chance: 0.5, after_miss_times: 2 }, follow: ['back', 'tall_next', 'side_big'], sound: [RING(640), 1.1], swing: [WHOOSH(false), 1.3], hit });
move('landing', { label: 'cut at your landing', tell: 'you jump: it runs under you with the blade up, and waits for you to come down', answer: 'parry it as you land, or dash in the air', set: { ...answer, answers: '"jump"', times_to_landing: true, ...parry, max_range: 26, keeps_coming: 2.4, step_stops_at: 2.2, followup_chance: 0.8, after_miss_chance: 0 }, follow: ['side_next', 'back', 'tall_big'], sound: [RING(1180), 1.1], swing: light, hit: { damage: 30, push: 5 } });
move('floor', { label: 'blade out of the floor', tell: 'you slide: it drives the blade into the floor, and the floor ahead of you burns red', answer: 'you can only dodge it: jump out of your slide', set: { ...answer, answers: '"slide"', max_range: 45, track_tell: 300, followup_chance: 0.8 }, follow: ['side_next', 'tall_next', 'side_big'], sound: [GROAN(96), 1.1], stab: 'res://resources/kit/stabs/blade_floor.tres' });
{
	fs.mkdirSync('resources/kit/stabs', { recursive: true });
	const r = new Res('StabDef');
	const warn = r.sound([{ w: 'saw', a: 70, b: 190, d: 0.5, v: 0.3, attack: 0.1, vibrato_hz: 14, vibrato_depth: 0.05 }, { w: 'noise', d: 0.5, v: 0.5, attack: 0.35, smooth: 0.6 }], 1.1);
	const up = r.sound([{ w: 'noise', d: 0.2, v: 0.8, smooth: 0.3 }, { w: 'sine', a: 1400, b: 900, d: 0.3, v: 0.16 }, { w: 'sine', a: 95, b: 45, d: 0.2, v: 0.6 }], 0.8);
	r.write('resources/kit/stabs/blade_floor.tres', 'res://scripts/kit/stab_def.gd', ['damage = 50.0', 'tags = PackedStringArray("melee", "heavy")', 'flags = 6', 'lift = 5.0', 'count = 5', 'spacing = 2.0', 'radius = 0.9', 'height = 1.3', 'warn = 0.5', 'every = 0.05', `mesh = ${r.e('ArrayMesh', 'res://assets/models/blade/steel.res')}`, `warn_sound = ${warn}`, `up_sound = ${up}`]);
}
const STEEL = h => [{ w: 'sine', a: h, b: h * 1.03, d: 0.7, v: 0.16, attack: 0.01 }, { w: 'sine', a: h * 2.76, b: h * 2.8, d: 0.5, v: 0.09, attack: 0.01 }, { w: 'noise', d: 0.22, v: 0.5, attack: 0.03, smooth: 0.1 }];
move('guard', { label: 'guard', tell: 'you keep cutting it: its blade comes up before it, in both hands, and waits', answer: 'don\'t cut into it. Or do, and parry what comes back', set: { ...answer, max_range: 60, keeps_coming: 0.5, comes_to: 3, followup_chance: 1 }, follow: ['tall_next', 'side_next', 'side_big'], sound: [STEEL(1250), 1.3] });
move('swing_back', { label: 'swing back', tell: 'your blade met its own: it swings back at once', answer: 'parry it: it\'s always one you can parry', set: { ...next, followup_chance: 0.6, after_miss_chance: 0 }, follow: ['back', 'tall_next'], sound: [RING(960), 1.15], swing: light, hit });
move('slip', { label: 'slip aside', tell: '', answer: '', set: { weight: 0.2, min_range: 9, cooldown: 3, max_range: 80, max_angle: 180, hyper_armour: true }, sound: [[{ w: 'noise', d: 0.2, v: 0.4, attack: 0.04, smooth: 0.5 }], 0.8] });

// ---------- the flying cut
{
	const FIRE = ([{ w: 'noise', d: 0.5, v: 0.8, attack: 0.02, smooth: 0.4 }, { w: 'sine', a: 1500, b: 520, d: 0.6, v: 0.22, attack: 0.01 }, { w: 'sine', a: 2270, b: 790, d: 0.5, v: 0.12, attack: 0.01 }]);
	const END = ([{ w: 'sine', a: 1900, b: 1700, d: 0.5, v: 0.16 }, { w: 'noise', d: 0.14, v: 0.5, smooth: 0.15 }]);
	// (its colour says what you can do about it: pale steel = send it back, burning red = only dodge)
	// (the burning line the red tall one cuts into the floor and the wall when it misses you: blades come up through it)
	{
		fs.mkdirSync('resources/kit/slits', { recursive: true });
		const r = new Res('SlitDef');
		const warn = r.sound([{ w: 'saw', a: 60, b: 230, d: 1.0, v: 0.3, attack: 0.3, vibrato_hz: 14, vibrato_depth: 0.05 }, { w: 'noise', d: 1.0, v: 0.5, attack: 0.7, smooth: 0.6 }], 1.1);
		const up = r.sound([{ w: 'noise', d: 0.3, v: 0.9, smooth: 0.3 }, { w: 'sine', a: 1400, b: 900, d: 0.4, v: 0.16 }, { w: 'sine', a: 2100, b: 1500, d: 0.35, v: 0.1 }, { w: 'sine', a: 85, b: 38, d: 0.35, v: 0.7 }], 1.1);
		r.write('resources/kit/slits/blade_line.tres', 'res://scripts/kit/slit_def.gd', ['damage = 50.0', 'tags = PackedStringArray("melee", "heavy")', 'flags = 6', 'lift = 5.0', `mesh = ${r.e('ArrayMesh', 'res://assets/models/blade/steel.res')}`, `warn_sound = ${warn}`, `up_sound = ${up}`]);
	}
	const shot = (id, label, damage, long, slant, bad, speed, up, slit, more = {}) => {
		const r = new Res('ShotDef'), snd = [r.sound(FIRE, bad ? 1.5 : 1.2), r.sound(END, 1.0)];
		r.write(`resources/kit/shots/${id}.tres`, 'res://scripts/kit/shot_def.gd', [`label = "${label}"`, `damage = ${f(damage)}`, 'tags = PackedStringArray("shot")', ...(bad ? ['flags = 6'] : []), 'push = 8.0', `color = ${bad ? 'Color(1, 0.05, 0.03, 1)' : 'Color(0.72, 0.8, 0.95, 1)'}`, `radius = ${more.radius ?? (bad ? 0.3 : 0.22)}`, `long = ${f(long)}`, `slant = ${f(slant)}`, `body = ${r.e('Resource', 'res://resources/kit/shot_bodies/cut.tres')}`, `speed = ${f(speed)}`, `life = ${more.draws ? '4.0' : '2.5'}`, ...(more.draws ? [`shape = ${more.shape}`, `draws = ${f(more.draws)}`] : []), 'back_straight = true', 'glow = true', ...(slit ? [`slit = ${r.e('Resource', slit)}`] : []), `fire_sound = ${snd[0]}`, `end_sound = ${snd[1]}`]);
		const v = new Res('VolleyDef');
		v.write(`resources/kit/volleys/${id}.tres`, 'res://scripts/kit/volley_def.gd', [`shot = ${v.e('Resource', `res://resources/kit/shots/${id}.tres`)}`, 'aim = 1', 'lead_up = 12.0', `aim_up = ${f(up)}`, ...(more.side ? [] : more.draws ? (more.level ? ['level = true'] : []) : ['past_you = true', 'most_coming = 1'])]);
	};
	{   // (your shots, sent back by its guard)
		const r = new Res('ShotDef'), snd = r.sound(END, 0.7);
		r.write('resources/kit/shots/blade_back.tres', 'res://scripts/kit/shot_def.gd', ['label = "your own shot"', 'damage = 8.0', 'tags = PackedStringArray("shot")', 'color = Color(0.72, 0.8, 0.95, 1)', 'radius = 0.14', 'speed = 45.0', 'life = 2.5', 'back_straight = true', 'glow = true', `end_sound = ${snd}`]);
		const v = new Res('VolleyDef');
		v.write('resources/kit/volleys/blade_back.tres', 'res://scripts/kit/volley_def.gd', [`shot = ${v.e('Resource', 'res://resources/kit/shots/blade_back.tres')}`, 'aim = 1', 'aim_up = 1.2']);
	}
	shot('blade_cut', 'flying cut', 25, 6, 0, false, 46, 1.2);
	shot('blade_flat', 'flying cut', 25, 5, 0, false, 38, 1.2);
	shot('blade_tall', 'flying cut', 25, 5, 90, false, 38, 1.6);
	shot('blade_flat_big', 'burning cut', 50, 9, 0, true, 38, 1.2);
	shot('blade_tall_big', 'burning cut', 50, 9, 90, true, 38, 1.9, 'res://resources/kit/slits/blade_line.tres');
	// (the second one, to where you always dash)
	shot('blade_side', 'burning cut where you always dash', 50, 9, 90, true, 38, 1.9, null, { side: true });
	// (drawn in the air from far off)
	shot('blade_cross', 'cross', 25, 10, 0, false, 36, 1.25, null, { shape: 1, draws: 0.9 });
	shot('blade_wheel', 'wheel', 50, 12, 0, true, 34, 1.2, null, { shape: 2, draws: 1.1, radius: 0.4, level: true });
	shot('blade_wide', 'wide cut', 50, 66, 0, true, 31, 1.0, null, { shape: 0, draws: 1.0, radius: 0.5, level: true });
	// (the fall's own: they come at you wherever you are, over or under it)
	shot('fall_cut', 'flying cut', 25, 6, 0, false, 48, 1.2);
	shot('fall_red', 'red flying cut', 25, 6, 0, true, 46, 1.2);
	// (what it cuts one after another, each hanging there only for a blink: a red one and a pale one of each kind; a wheel is always red: "the circles should never be parriable")
	for (const [bad, id, name] of [[false, 'fall_pale_', 'pale '], [true, 'fall_red_', 'red ']]) {
		shot(id + 'cross', name + 'cross', 25, 10, 0, bad, 53, 1.25, null, { shape: 1, draws: 0.2 });
		if (bad) shot(id + 'wheel', name + 'wheel', 25, 12, 0, bad, 53, 6.2, null, { shape: 2, draws: 0.2, radius: 0.4 });
		shot(id + 'wide', name + 'wide cut', 25, 76, 0, bad, 53, 1.0, null, { shape: 0, draws: 0.2, radius: 0.5 });
	}
	// (a run is all of one kind, red but for one, any of them: that one is pale)
	for (const [id, red, pale, n, gap, up, more] of [['flurry', 'fall_red', 'fall_cut', 5, 0.45, 1.2, ['past_you = true', 'leans = 65.0']], ['crosses', 'fall_red_cross', 'fall_pale_cross', 4, 0.6, 1.25, []],
			['wheels', 'fall_red_wheel', null, 3, 0.8, 6.2, []], ['wides', 'fall_red_wide', 'fall_pale_wide', 3, 0.8, 1.0, []]]) {
		const v = new Res('VolleyDef'), s = v.e('Resource', `res://resources/kit/shots/${red}.tres`), one = pale && v.e('Resource', `res://resources/kit/volleys/${pale}.tres`);
		v.write(`resources/kit/volleys/fall_${id}.tres`, 'res://scripts/kit/volley_def.gd', [`shot = ${s}`, 'aim = 1', 'lead_up = 12.0', `aim_up = ${f(up)}`, `repeats = ${n}`, `every = ${f(gap)}`, ...more, ...(pale ? [`one_is = [${one}]`] : [])]);
	}
	shot('fall_flat', 'flying cut', 25, 5, 0, false, 38, 1.2);
	shot('fall_tall', 'flying cut', 25, 5, 90, false, 38, 1.6);
	shot('fall_flat_big', 'burning cut', 50, 9, 0, true, 38, 1.2);
	shot('fall_tall_big', 'burning cut', 50, 9, 90, true, 38, 1.9);
}
// ---------- phase 2, the fall: its own cuts, moves and numbers (it lives on the shaft's wall, WallMover, and cuts the air at you from up there)
{
	fs.mkdirSync('resources/kit/blade_fall', { recursive: true });
	const dir = 'blade_fall', off = { step_stops_at: 10, max_range: 6.5, max_angle: 180, needs_sight: true, hyper_armour: true, track_tell: 800, ...parry };   // (it never takes a step at you)
	const start = { weight: 1.6, ...off, cooldown: 0, followup_chance: 1 }, then = { weight: 0, ...off, cooldown: 0, followup_chance: 1 };
	const far = { max_range: 110, max_angle: 180, needs_sight: true, hyper_armour: true, track_tell: 900, followup_chance: 0 };
	const G = 'you got to it, up on its wall: ';
	move('side', { dir, label: 'side cut', tell: G + 'one arm, the blade drawn back beside it, a short bright ring', answer: 'parry the pale cut, or slide under it', set: start, follow: ['tall_next', 'back', 'side_big', 'away'], sound: [RING(720), 1.1], swing: light, volley: V('fall_flat') });
	move('tall', { dir, label: 'tall cut', tell: G + 'one arm, the blade up over its shoulder, a short bright ring', answer: 'parry the pale cut, or step out of its line', set: start, follow: ['side_next', 'back', 'tall_big', 'away'], sound: [RING(980), 1.1], swing: light, volley: V('fall_tall') });
	move('back', { dir, label: 'side cut', tell: '', answer: '', set: then, follow: ['away'], sound: [RING(900), 1.0], swing: light, volley: V('fall_flat') });
	move('side_next', { dir, label: 'side cut', tell: '', answer: '', set: then, follow: ['away'], sound: [RING(800), 1.0], swing: light, volley: V('fall_flat') });
	move('tall_next', { dir, label: 'tall cut', tell: '', answer: '', set: then, follow: ['away'], sound: [RING(1080), 1.0], swing: light, volley: V('fall_tall') });
	move('side_big', { dir, label: 'whole-body side cut', tell: 'its whole body winds up low, both hands on the blade, the blade burns red', answer: 'you can only dodge it: slide under, jump over, dash through', set: { ...then, parry_down: 0, weight: 0.6, max_range: 6.5 }, follow: ['away'], sound: [GROAN(62), 1.25], swing: [WHOOSH(true), 1.3], volley: V('fall_flat_big') });
	move('tall_big', { dir, label: 'whole-body tall cut', tell: 'it stretches up over you, both hands on the blade, the blade burns red', answer: 'you can only dodge it: step or dash out of its line', set: { ...then, parry_down: 0, weight: 0.6, max_range: 6.5 }, follow: ['away'], sound: [GROAN(78), 1.25], swing: [WHOOSH(true), 1.3], volley: V('fall_tall_big') });
	const run = { weight: 0.7, min_range: 6.5, ...far, cooldown: 0 }, SEND = ' Send the pale one back: it drops off the wall, and it is open, get to it', ROW = ' as it runs round its wall. They burn red, but one of them is pale';
	const tells = (hz, more) => [[...RING(hz), more], 1.2];
	move('flurry', { dir, label: 'flying cuts', tell: 'it swings to and fro: five plain cuts, one after another,' + ROW, answer: 'step or dash out of their line, each lies another way.' + SEND, set: run, sound: tells(430, { w: 'saw', a: 130, b: 260, d: 0.5, v: 0.12, attack: 0.2 }), volley: V('fall_flurry') });
	move('crosses', { dir, label: 'crosses', tell: 'the blade goes up over its shoulder: four crosses, one after another,' + ROW, answer: 'step in between the arms of each, to its side, or dash.' + SEND, set: run, sound: tells(520, { w: 'sine', a: 700, b: 1500, d: 0.6, v: 0.12, attack: 0.3 }), volley: V('fall_crosses') });
	move('wheels', { dir, label: 'wheels', tell: 'the blade goes all the way round it: three burning wheels, one after another, as it runs round its wall', answer: 'you can only dodge them: jump through the middle of each', set: run, sound: [GROAN(58), 1.3], volley: V('fall_wheels') });
	move('wides', { dir, label: 'wide cuts', tell: 'it goes down low: three cuts as wide as the shaft, one after another,' + ROW, answer: 'jump over each, or dash through.' + SEND, set: run, sound: [GROAN(48), 1.4], volley: V('fall_wides') });
	move('away', { dir, label: 'leap to another wall', tell: 'it goes down low, and leaps right across to another wall', answer: 'go after it', set: { weight: 0.4, max_range: 200, max_angle: 180, hyper_armour: true, cooldown: 8, spot: 2, spot_pick: '"random"', spot_from_you: 16, spot_from_last: 40 }, sound: [[{ w: 'noise', d: 0.45, v: 0.6, attack: 0.2, smooth: 0.5 }, { w: 'sine', a: 120, b: 60, d: 0.4, v: 0.5, attack: 0.15 }], 1.1] });
	move('pounce', { dir, label: 'leap at you', tell: 'it draws in against the wall, the blade far back, and leaps straight at you', answer: 'parry the cut as it gets to you: it is open right there. Or dash away as it glints, and it is gone to another wall. Running and jumping do not save you', set: { weight: 1.1, min_range: 12, max_range: 110, max_angle: 180, needs_sight: true, hyper_armour: true, track_tell: 900, parry_down: 0.5, cooldown: 9, leap_far: 90, leap_follows: 30, leap_short: 1.5, leap_lead_up: 1, track_strike: 500, leap_skid: 0, leap_bounce: 0, followup_chance: 1 }, follow: ['away'], sound: [[...RING(620), { w: 'saw', a: 90, b: 210, d: 0.8, v: 0.2, attack: 0.3 }], 1.3], swing: [WHOOSH(true), 1.2], hit });
	move('guard', { dir, label: 'guard', tell: 'you keep cutting it: its blade comes up before it, in both hands, and waits', answer: 'don\'t cut into it. Or do, and parry what comes back', set: { weight: 0, max_angle: 180, hyper_armour: true, cooldown: 0, track_tell: 1000, max_range: 110, followup_chance: 1 }, follow: ['tall_next', 'side_next', 'away'], sound: [STEEL(1250), 1.3] });
	move('swing_back', { dir, label: 'swing back', tell: 'your blade met its own: it swings back at once', answer: 'parry it: it\'s always one you can parry', set: { ...then, max_range: 6.5 }, follow: ['away'], sound: [RING(960), 1.15], swing: light, hit });
	const r = new Res('FighterDef'), ids = ['side', 'tall', 'back', 'side_next', 'tall_next', 'side_big', 'tall_big', 'flurry', 'crosses', 'wheels', 'wides', 'away', 'pounce', 'guard', 'swing_back'];
	r.write('resources/kit/blade_fall/blade_fall.tres', 'res://scripts/kit/fighter_def.gd', ['title = "The Blade, Falling"', 'tier = 3', 'max_health = 60.0', 'head_height = 0.0', 'rip_most = 3.0',
		'subtitle = "It has the walls. You have the floor"', 'about = "The same blade, falling down a shaft with you. What is left of its floor is yours. It has the walls."',
		'hurt = "Send a flying cut back into it, catch it on its wall with your blade, or parry it when it leaps at you: it\'s open, and your next cut goes deep."', 'phase_text = "Its second phase, a first test."', 'death_title = "TRIED ON"',
		'sight_range = 300.0', 'give_up_range = 0.0', 'walk_speed = 14.5', 'turn_speed = 620.0', 'keep_distance = 2.9', 'weight = 40.0', 'blocks_you = true', 'keeps_up = 1.15', 'aims_ahead = 1.0',   // (it runs on its wall as it does in the hall)

		`moves = Array[${r.e('Script', MOVE)}]([${ids.map(i => r.e('Resource', `res://resources/kit/blade_fall/${i}.tres`)).join(', ')}])`,
		'unearned_damage = 0.33', 'opens_for = 1.9', 'deep_cut = 9.0', 'deep_cut_heals = 25.0', 'guards_after = 2', 'guard_move = &"guard"', 'guard_answer = &"swing_back"', 'parries_hook = true', `guard_sends = ${r.e('Resource', V('blade_back'))}`,
		'rest_min = 0.3', 'rest_max = 1.1', 'after_down = &"away"', 'attack_cost = 0', 'joins_pack = false', 'answers_habits = true', 'spread = 0.0']);
}
// ---------- the end of its first phase: it cuts the floor out
{
	const bits = (file, p) => new Res('SparkLook').write(file, 'res://scripts/fx/spark_look.gd', p);
	bits('resources/fx/blade_floor_rubble.tres', ['count = 46', 'size = 4.5', 'size_variation = 0.9', 'spin = 9.0', 'pattern = 3', 'spread = 35.0', 'speed = 5.0', 'speed_variation = 0.8', 'upward = 6.0', 'start_distance = 1.2', 'time = 1.8', 'max_distance = 14.0', 'shrink_from = 0.7', 'gravity = 24.0']);
	bits('resources/fx/blade_floor_sparks.tres', ['count = 22', 'size = 0.45', 'size_variation = 0.7', 'streak = 0.04', 'start_distance = 0.9', 'brightness = 1.6', 'own_colors = true', 'color_1 = Color(1, 0.82, 0.55, 1)', 'color_2 = Color(0.75, 0.6, 0.45, 1)', 'cools = 0.6', 'pattern = 3', 'spread = 40.0', 'speed = 15.0', 'speed_variation = 0.7', 'upward = 6.0', 'time = 0.6', 'max_distance = 10.0', 'gravity = 22.0']);
	bits('resources/fx/blade_floor_stones.tres', ['count = 18', 'size = 6.0', 'size_variation = 0.9', 'spin = 10.0', 'pattern = 3', 'spread = 16.0', 'speed = 11.0', 'speed_variation = 0.8', 'upward = 6.0', 'start_distance = 0.6', 'time = 1.4', 'max_distance = 14.0', 'shrink_from = 0.7', 'gravity = 24.0']);
	const r = new Res('LastActDef'), g = s => r.e('Resource', s);
	const limp = r.sound([{ w: 'sine', a: 1180, b: 1170, d: 1.1, v: 0.2, attack: 0.01 }, { w: 'sine', a: 3210, b: 3190, d: 0.8, v: 0.09, attack: 0.01 }, { w: 'noise', d: 0.2, v: 0.6, smooth: 0.3 }], 1.3);
	const cut = r.sound([{ w: 'noise', d: 2.5, v: 0.8, attack: 0.5, smooth: 0.35 }, { w: 'saw', a: 70, b: 260, d: 2.5, v: 0.22, attack: 0.6, vibrato_hz: 17, vibrato_depth: 0.05 }, { w: 'sine', a: 900, b: 2300, d: 2.5, v: 0.08, attack: 1.0 }], 1.3);
	const drop = r.sound([{ w: 'sine', a: 70, b: 32, d: 0.7, v: 0.95 }, { w: 'noise', d: 0.6, v: 0.8, smooth: 0.75 }], 1.5);
	const breaks = r.sound([{ w: 'sine', a: 85, b: 24, d: 1.3, v: 1.0 }, { w: 'noise', d: 1.6, v: 0.95, attack: 0.01, smooth: 0.7 }, { w: 'noise', d: 0.3, v: 0.7, smooth: 0.15 }], 1.7);
	r.write('resources/kit/blade/ending.tres', 'res://scripts/kit/last_act_def.gd', [`rubble = ${g('res://resources/fx/blade_floor_rubble.tres')}`, `sparks = ${g('res://resources/fx/blade_floor_sparks.tres')}`, `stones = ${g('res://resources/fx/blade_floor_stones.tres')}`,
		`limp_sound = ${limp}`, `cut_sound = ${cut}`, `drop_sound = ${drop}`, `break_sound = ${breaks}`]);
}
// ---------- its way in: it cuts a hole in the wall
{
	new Res('SparkLook').write('resources/fx/blade_wall_burst.tres', 'res://scripts/fx/spark_look.gd', ['count = 26', 'size = 9.0', 'size_variation = 0.95', 'spin = 9.0', 'pattern = 3', 'spread = 34.0', 'speed = 17.0', 'speed_variation = 0.85', 'upward = 4.0', 'start_distance = 0.7', 'time = 1.7', 'max_distance = 26.0', 'shrink_from = 0.75', 'gravity = 24.0']);
	const r = new Res('WayInDef'), g = s => r.e('Resource', s);
	const cut = r.sound([{ w: 'noise', d: 0.42, v: 0.8, attack: 0.03, smooth: 0.25 }, { w: 'saw', a: 210, b: 90, d: 0.4, v: 0.22, attack: 0.02, vibrato_hz: 21, vibrato_depth: 0.06 }, { w: 'sine', a: 2300, b: 1500, d: 0.6, v: 0.1, attack: 0.02 }], 1.3);
	const burst = r.sound([{ w: 'sine', a: 95, b: 26, d: 1.0, v: 1.0 }, { w: 'noise', d: 1.2, v: 0.9, attack: 0.005, smooth: 0.65 }, { w: 'noise', d: 0.22, v: 0.8, smooth: 0.15 }], 1.6);
	const land = r.sound([{ w: 'sine', a: 80, b: 34, d: 0.5, v: 0.9 }, { w: 'noise', d: 0.35, v: 0.6, smooth: 0.6 }, { w: 'sine', a: 1180, b: 1170, d: 0.9, v: 0.14, attack: 0.01 }], 1.3);
	r.write('resources/kit/blade/way_in.tres', 'res://scripts/kit/way_in_def.gd', [`sparks = ${g('res://resources/fx/blade_floor_sparks.tres')}`, `stones = ${g('res://resources/fx/blade_wall_burst.tres')}`, `cut_sound = ${cut}`, `burst_sound = ${burst}`, `land_sound = ${land}`]);
}
// ---------- what it is
{
	const r = new Res('FighterDef'), ids = ['side', 'tall', 'back', 'side_next', 'tall_next', 'side_big', 'tall_big', 'behind', 'rush', 'cut', 'cross', 'wheel', 'wide', 'after_dash', 'landing', 'floor', 'guard', 'swing_back', 'slip'];
	r.write('resources/kit/blade/blade.tres', 'res://scripts/kit/fighter_def.gd', ['title = "The Blade"', 'tier = 3', 'max_health = 60.0', 'head_height = 0.0', 'rip_most = 3.0',
		'subtitle = "It is wearing somebody"', 'about = "A living blade. The body is only what it wears: grey hide, sewn shut with black cord. It moves a little wrong, because the arm pulls the body."',
		'hurt = "Cuts into its hide only scratch it. Parry it, or send a flying cut back into it: it\'s open, and your next cut goes deep. Dodging only keeps you alive."', 'phase_text = "Only its first body, for now."', 'death_title = "TRIED ON"',
		'sight_range = 200.0', 'give_up_range = 0.0', 'walk_speed = 14.5', 'turn_speed = 620.0', 'keep_distance = 2.9', 'weight = 6.0', 'blocks_you = true', 'cuts_off = 0.15', 'keeps_up = 1.15', 'gets_ahead = 2.0', 'aims_ahead = 1.0',
		`moves = Array[${r.e('Script', MOVE)}]([${ids.map(i => r.e('Resource', `res://resources/kit/blade/${i}.tres`)).join(', ')}])`,
		'unearned_damage = 0.33', 'opens_for = 1.4', 'deep_cut = 9.0', 'deep_cut_heals = 25.0', 'guards_after = 2', 'guard_move = &"guard"', 'guard_answer = &"swing_back"', 'parries_hook = true', `guard_sends = ${r.e('Resource', V('blade_back'))}`,
		'rest_min = 0.05', 'rest_max = 0.2', 'attack_cost = 0', 'joins_pack = false', 'answers_habits = true', 'dash_habit_after = 3', `last_act = ${r.e('Resource', 'res://resources/kit/blade/ending.tres')}`, `way_in = ${r.e('Resource', 'res://resources/kit/blade/way_in.tres')}`, 'spread = 0.0']);
}
// ---------- its body's scene
{
	let o = '[gd_scene format=3]\n\n'; const ext = [], sub = [], nodes = [];
	const E = (k, p) => { let i = ext.findIndex(x => x[1] === p); if (i < 0) { ext.push([k, p]); i = ext.length - 1; } return `ExtResource("x${i + 1}")`; };
	const M = n => E('ArrayMesh', `res://assets/models/blade/${n}.res`);
	const shape = (type, props) => { sub.push(`[sub_resource type="${type}" id="r${sub.length + 1}"]\n${props}\n`); return `SubResource("r${sub.length}")`; };
	const at = (x, y, z) => `transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, ${x}, ${y}, ${z})`;
	const part = (path, sh, pos, extra = '') => { nodes.push(`[node name="Part" type="Area3D" parent="${path}"]\nscript = ${E('Script', 'res://scripts/kit/body_part.gd')}\n${extra}`); nodes.push(`[node name="CollisionShape3D" type="CollisionShape3D" parent="${path}/Part"]\n${at(...pos)}\nshape = ${sh}\n`); };
	const box = (x, y, z) => shape('BoxShape3D', `size = Vector3(${x}, ${y}, ${z})`);
	nodes.push('[node name="Body" type="Node3D"]\n');
	nodes.push(`[node name="Rig" type="Node3D" parent="."]\nscript = ${E('Script', 'res://scripts/kit/blade_rig.gd')}\nstride = 1.5\nstride_per_speed = 0.2\nstep_height = 0.3\nrun_at = 13\nstep_sound = ${E('Resource', 'res://resources/kit/blade/step.tres')}\nlook_turn = 80\nturns_to_run = false\n`);
	const mesh = (name, m, parent, t = '') => nodes.push(`[node name="${name}" type="MeshInstance3D" parent="${parent}"]\n${t}mesh = ${M(m)}\n`);
	mesh('Hips', 'hips', 'Rig'); part('Rig/Hips', box(0.42, 0.36, 0.34), [0, 0, 0]);
	mesh('Belly', 'belly', 'Rig/Hips'); part('Rig/Hips/Belly', box(0.36, 0.46, 0.34), [0, 0.2, 0]);
	mesh('Chest', 'chest', 'Rig/Hips/Belly'); part('Rig/Hips/Belly/Chest', box(0.72, 0.60, 0.46), [0, 0.28, 0]);
	mesh('Head', 'head', 'Rig/Hips/Belly/Chest'); part('Rig/Hips/Belly/Chest/Head', shape('SphereShape3D', 'radius = 0.26'), [0, 0.23, 0], 'crit = true\n');
	for (const [s, r] of [['R', 'r'], ['L', 'l']]) {
		mesh('Thigh' + s, 'thigh_' + r, 'Rig'); part('Rig/Thigh' + s, box(0.28, 0.72, 0.28), [0, -0.35, 0]);
		mesh('Shin' + s, 'shin_' + r, 'Rig'); part('Rig/Shin' + s, box(0.24, 0.70, 0.24), [0, -0.34, 0]);
		mesh('Foot' + s, 'foot_' + r, 'Rig');
		mesh('Arm' + s, 'arm_' + r, 'Rig'); part('Rig/Arm' + s, box(0.24, 0.72, 0.24), [0, -0.35, 0]);
	}
	mesh('ForearmL', 'forearm_l', 'Rig'); part('Rig/ForearmL', box(0.2, 0.72, 0.2), [0, -0.35, 0]);
	mesh('HandL', 'hand_l', 'Rig');
	nodes.push('[node name="Blade" type="Node3D" parent="Rig"]\n');
	mesh('Sleeve', 'sleeve', 'Rig/Blade'); mesh('Steel', 'steel', 'Rig/Blade');
	nodes.push(`[node name="Lamp" type="OmniLight3D" parent="Rig/Blade"]\n${at(0, 0.1, -1.7)}\nvisible = false\nlight_color = Color(1, 0.12, 0.06, 1)\nomni_range = 7.0\n`);
	for (const [n, z] of [['Root', -0.9], ['Tip', -2.95]]) nodes.push(`[node name="${n}" type="Marker3D" parent="Rig/Blade"]\n${at(0, n === 'Tip' ? 0.14 : 0, z)}\n`);
	nodes.push(`[node name="Trail" type="MeshInstance3D" parent="Rig/Blade"]\nscript = ${E('Script', 'res://scripts/fx/blade_trail.gd')}\nroot_end = NodePath("../Root")\ntip_end = NodePath("../Tip")\n`);
	nodes.push(`[node name="Edge" type="Area3D" parent="Rig/Blade"]\n${at(0, 0, -1.55)}\nscript = ${E('Script', 'res://scripts/kit/hit_shape.gd')}\n`);
	nodes.push(`[node name="CollisionShape3D" type="CollisionShape3D" parent="Rig/Blade/Edge"]\nshape = ${box(0.34, 1.1, 2.9)}\n`);
	nodes.push(`[node name="Muzzle" type="Marker3D" parent="Rig"]\n${at(0, 1.25, -1.4)}\n`);
	nodes.push(`[node name="Ahead" type="Marker3D" parent="Rig"]\n${at(0, 1.25, -0.9)}\n`, `[node name="AheadTall" type="Marker3D" parent="Rig"]\n${at(0, 1.7, -0.9)}\n`,
		`[node name="AheadCross" type="Marker3D" parent="Rig"]\n${at(0, 1.9, -2.6)}\n`, `[node name="AheadWheel" type="Marker3D" parent="Rig"]\n${at(0, 6.4, -2.6)}\n`, `[node name="AheadWide" type="Marker3D" parent="Rig"]\n${at(0, 0.95, -2.6)}\n`);   // (just ahead of its body: what its swings cut leaves from there and sweeps out, so it gets you right up against it too)
	o += ext.map((x, i) => `[ext_resource type="${x[0]}" path="${x[1]}" id="x${i + 1}"]`).join('\n') + '\n\n' + sub.join('\n') + '\n' + nodes.join('\n');
	fs.writeFileSync('scenes/kit/bodies/blade_body.tscn', o);
}
