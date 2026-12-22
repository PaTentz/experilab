// THE VOW: the moves of the two of them, their animations and sounds, what each is, and the scenes of their bodies.
// Their meshes are made by groom.js and bride.js, next to this. Change numbers here to change many of them at once, then, from the project's folder:
//   node tools/bodies/vow_moves.js
// It writes resources/enemies/groom/ and resources/enemies/bride/ (what the two of them do together, resources/enemies/vow/vow.tres, is written by hand), resources/enemies/anims/groom_body.tres and bride_body.tres, and scenes/enemies/bodies/groom_body.tscn and bride_body.tscn.
// A file that was changed by hand since (in Godot, say) isn't overwritten: it stops and names it. Put the change in here too, or run it
// with --force to lose it. (What was written last is remembered in vow_moves.made.json.)
const disk = require('fs'), path = require('path'), crypto = require('crypto');
process.chdir(path.join(__dirname, '..', '..'));
const made = {};
const BOOK = 'tools/bodies/vow_moves.made.json';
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
		if (!disk.existsSync(f) || sum(disk.readFileSync(f, 'utf8')) !== sum(s)) { disk.mkdirSync(path.dirname(f), { recursive: true }); disk.writeFileSync(f, s); n++; }
		book[f] = sum(s);
	}
	disk.writeFileSync(BOOK, JSON.stringify(book, null, '\t') + '\n');
	console.log(Object.keys(made).length + ' files, ' + n + ' changed');
});

// ---------- moves' animations. The numbers are VowRig's, under Pose: 0 = straight ahead, plus = toward the side its weapon is on.
const P = { armed: 0, yaw: 40, pitch: -15, hand_out: 0.5, hand_up: 1.6, hand_fwd: 0, hand_side: 0, aim: 0, chain: 0, thrown: 0, coil: 0, crouch: 0, lean: 0, lunge: 0, arm_out: 0, heat: 0, stagger: 0 };
const CURVES = ['yaw', 'pitch', 'hand_out', 'hand_up', 'hand_fwd', 'hand_side', 'coil', 'crouch', 'lean'];
const f = x => { const s = String(+(+x).toFixed(4)); return s.includes('.') ? s : s + '.0'; };
const val = v => typeof v === 'string' ? `&"${v}"` : f(v);
function anim(len, calls, keys) {
	let t = 0, o = `length = ${f(len)}\n`;
	for (const k of Object.keys(keys)) if (!(k in P)) throw new Error('no such pose number: ' + k);
	const head = (type, path, curve = false) => { const s = `tracks/${t}/type = "${type}"\ntracks/${t}/imported = false\ntracks/${t}/enabled = true\ntracks/${t}/path = NodePath("${path}")\ntracks/${t}/interp = ${curve ? 2 : 1}\ntracks/${t}/loop_wrap = true\ntracks/${t}/keys = {\n`; t++; return s; };
	if (calls.length) {
		o += head('method', '.');
		o += `"times": PackedFloat32Array(${calls.map(c => +c[0].toFixed(3)).join(', ')}),\n"transitions": PackedFloat32Array(${calls.map(() => 1).join(', ')}),\n"values": [${calls.map(c => `{\n"args": [${(c[2] || []).map(val).join(', ')}],\n"method": &"${c[1]}"\n}`).join(', ')}]\n}\n`;
	}
	for (const k of Object.keys(P)) {
		const ks = keys[k] || [[0, P[k]]];
		o += head('value', 'Body/Rig:' + k, CURVES.includes(k));
		o += `"times": PackedFloat32Array(${ks.map(x => +x[0].toFixed(3)).join(', ')}),\n"transitions": PackedFloat32Array(${ks.map(x => x[2] ?? 1).join(', ')}),\n"update": 0,\n"values": [${ks.map(x => f(x[1])).join(', ')}]\n}\n`;
	}
	return o;
}
const calls = (shape, t) => [[0, 'tell'], ...(t.step ? [[t.step[0], 'step', [t.step[1]]]] : []), [t.on, 'strike_on', [shape]], ...(t.step ? [[t.step[2], 'stop']] : []), [t.off, 'strike_off', [shape]], [t.off + 0.015, 'recover'], [t.off + 0.06, 'chain']];

// ---- his
const G = {};
G.RESET = anim(0.001, [], {});
// (white) out of its drag, round from his side, the whole clapper behind it: slow, easy to see
G.swing = anim(1.55, calls('Edge', { step: [0.55, 15, 0.80], on: 0.64, off: 0.84 }), {
	armed: [[0, 0.3], [0.16, 1], [1.05, 1], [1.5, 0]],
	yaw: [[0, 60], [0.34, 132, 0.5], [0.56, 142], [0.64, 112], [0.83, -112], [0.98, -140], [1.55, -40]],
	pitch: [[0, -35], [0.34, 12], [0.56, 14], [0.66, 0], [0.76, -9], [0.86, -4], [1.0, 6], [1.55, -40]],
	hand_out: [[0, 0.5], [0.34, 0.62], [0.56, 0.66], [0.72, 1.05], [0.84, 0.85], [1.55, 0.5]],
	hand_up: [[0, 1.35], [0.34, 1.75], [0.56, 1.8], [0.72, 1.55], [0.86, 1.6], [1.55, 1.35]],
	coil: [[0, 0], [0.34, 0.5], [0.56, 0.6], [0.78, -0.45], [0.98, -0.55], [1.55, 0]],
	crouch: [[0, 0], [0.4, 0.3], [0.7, 0.2], [1.0, 0.25], [1.55, 0]],
	lean: [[0, 0], [0.34, -0.1], [0.56, -0.05], [0.72, 0.5], [1.0, 0.45], [1.55, 0]],
	lunge: [[0, 0], [0.4, 0.4], [0.68, 1], [1.05, 0.9], [1.5, 0]],
	arm_out: [[0, 0], [0.4, 0.3], [0.7, 1], [1.05, 0.8], [1.4, 0]],
});
// (white) up over his head, it stays there a moment longer than you think, and comes down
G.tall = anim(1.85, calls('Edge', { step: [0.90, 15, 1.10], on: 0.99, off: 1.14 }), {
	armed: [[0, 0.3], [0.16, 1], [1.4, 1], [1.8, 0]],
	yaw: [[0, 40], [0.36, 16, 0.5], [0.88, 10], [1.04, 0], [1.85, 20]],
	pitch: [[0, -30], [0.36, 100, 0.5], [0.86, 118], [0.97, 104], [1.10, -30], [1.40, -31], [1.85, -40]],
	hand_out: [[0, 0.5], [0.36, 0.1], [0.88, 0.0], [1.03, 0.85], [1.12, 1.0], [1.4, 0.95], [1.85, 0.5]],
	hand_up: [[0, 1.4], [0.36, 3.1], [0.88, 3.3], [1.02, 2.7], [1.12, 1.35], [1.4, 1.3], [1.85, 1.35]],
	hand_side: [[0, 0.3], [0.36, 0.25], [0.9, 0.2], [1.1, 0.1], [1.85, 0.3]],
	coil: [[0, 0], [0.4, 0.2], [0.9, 0.25], [1.1, -0.25], [1.85, 0]],
	crouch: [[0, 0], [0.4, -0.2], [0.9, -0.3], [1.12, 0.7], [1.4, 0.65], [1.85, 0]],
	lean: [[0, 0], [0.4, -0.5], [0.9, -0.7], [1.10, 0.95], [1.4, 0.85], [1.85, 0]],
	lunge: [[0, 0], [0.5, 0.2], [0.9, 0.25], [1.06, 1], [1.45, 0.9], [1.8, 0]],
	arm_out: [[0, 0], [0.4, 0.6], [1.0, 0.7], [1.2, 0.2], [1.6, 0]],
});
// (red) he lets out the chain, once round over his head, and once round the floor with it: jump
G.round = anim(2.35, calls('Sweep', { on: 1.12, off: 1.66 }), {
	armed: [[0, 0.3], [0.2, 1], [1.8, 1], [2.3, 0]],
	yaw: [[0, 60], [0.30, 100, 0.6], [1.02, -240], [1.12, -262], [1.66, -610], [1.95, -680], [2.35, -700]],
	pitch: [[0, -30], [0.30, 22], [0.86, 26], [1.02, 10], [1.14, -8.5], [1.66, -8.5], [1.95, -20], [2.35, -40]],
	hand_out: [[0, 0.5], [0.4, 0.45], [1.0, 0.5], [1.2, 1.0], [1.66, 0.95], [2.35, 0.5]],
	hand_up: [[0, 1.4], [0.30, 3.0], [0.90, 3.05], [1.12, 1.35], [1.66, 1.2], [2.35, 1.35]],
	chain: [[0, 0], [0.25, 0.2], [0.80, 2.2], [1.12, 3.7], [1.66, 3.7], [2.0, 0.4], [2.2, 0]],
	coil: [[0, 0], [0.4, 0.4], [1.0, 0.6], [1.4, -0.3], [1.66, -0.5], [2.35, 0]],
	crouch: [[0, 0], [0.3, -0.1], [0.9, 0.1], [1.14, 0.95], [1.66, 0.9], [2.35, 0]],
	lean: [[0, 0], [0.3, -0.2], [0.9, 0], [1.2, 0.45], [1.66, 0.4], [2.35, 0]],
	lunge: [[0, 0], [0.4, 0.5], [1.2, 1], [1.8, 0.9], [2.3, 0]],
	arm_out: [[0, 0], [0.3, 0.7], [1.0, 0.8], [1.2, 1], [1.7, 1], [2.2, 0]],
	heat: [[0, 0], [0.20, 0.7], [1.05, 1], [1.66, 0.9], [1.95, 0]],
});
// (white) you're far off or up on a wall: it comes at you on its chain
G.throw = anim(1.95, calls('Edge', { on: 0.86, off: 1.06 }), {
	armed: [[0, 0.3], [0.16, 1], [1.6, 1], [1.95, 0]],
	yaw: [[0, 60], [0.36, 150, 0.5], [0.68, 165], [0.80, 40], [0.86, 0], [1.95, 20]],
	pitch: [[0, -30], [0.36, 30], [0.68, 36], [0.80, 20], [0.86, 0], [1.2, -10], [1.95, -40]],
	hand_out: [[0, 0.5], [0.36, 0.55], [0.68, 0.6], [0.84, 1.2], [1.06, 1.3], [1.5, 0.7], [1.95, 0.5]],
	hand_up: [[0, 1.4], [0.36, 2.4], [0.68, 2.55], [0.82, 2.35], [1.06, 2.1], [1.5, 1.6], [1.95, 1.35]],
	aim: [[0, 0], [0.70, 0], [0.80, 1], [1.45, 1], [1.7, 0]],
	thrown: [[0, 0], [0.80, 0], [0.98, 1], [1.10, 1.03], [1.55, 0.06], [1.62, 0]],
	coil: [[0, 0], [0.36, 0.7], [0.68, 0.85], [0.86, -0.4], [1.1, -0.5], [1.95, 0]],
	crouch: [[0, 0], [0.4, 0.35], [0.7, 0.4], [0.9, 0.3], [1.95, 0]],
	lean: [[0, 0], [0.36, -0.3], [0.68, -0.4], [0.86, 0.8], [1.1, 0.7], [1.5, 0.1], [1.95, 0]],
	lunge: [[0, 0], [0.4, 0.6], [0.86, 1], [1.3, 0.9], [1.9, 0]],
	arm_out: [[0, 0], [0.4, 0.4], [0.86, 1], [1.2, 0.8], [1.7, 0]],
});
// (red) the two of them at you from both sides, at the same time
G.rush = anim(1.9, calls('Front', { step: [0.84, 27, 1.38], on: 0.86, off: 1.36 }), {
	armed: [[0, 0.3], [0.2, 1], [1.5, 1], [1.9, 0]],
	yaw: [[0, 60], [0.3, 100, 0.5], [0.80, 104], [0.95, 62], [1.36, 50], [1.9, 40]],
	pitch: [[0, -30], [0.3, 34], [0.80, 38], [0.95, 10], [1.36, 4], [1.9, -40]],
	hand_out: [[0, 0.5], [0.3, 0.6], [0.8, 0.6], [0.95, 0.85], [1.36, 0.85], [1.9, 0.5]],
	hand_up: [[0, 1.4], [0.3, 2.1], [0.8, 2.15], [0.95, 1.8], [1.36, 1.7], [1.9, 1.35]],
	coil: [[0, 0], [0.3, 0.5], [0.8, 0.6], [0.95, 0.2], [1.9, 0]],
	crouch: [[0, 0], [0.3, 0.7], [0.8, 0.85], [0.95, 0.5], [1.36, 0.5], [1.9, 0]],
	lean: [[0, 0], [0.3, 0.4], [0.8, 0.5], [0.95, 1], [1.3, 1], [1.5, 0], [1.9, 0]],
	lunge: [[0, 0], [0.3, 0.8], [0.8, 0.9], [0.9, 0.5], [1.3, 0.5], [1.42, 1], [1.9, 0]],
	arm_out: [[0, 0], [0.4, 0.5], [0.9, 1], [1.4, 1], [1.8, 0]],
	heat: [[0, 0], [0.18, 0.7], [0.8, 1], [1.36, 0.9], [1.6, 0]],
});
// (your parry, them not in line: it only throws him back)
const back = { stagger: [[0, 0.3], [0.08, 1], [0.24, 0.8], [0.62, 0]], lean: [[0, 0], [0.4, 0.1], [0.62, 0]], crouch: [[0, 0.1], [0.1, 0.3], [0.62, 0]], arm_out: [[0, 0.3], [0.1, 1], [0.62, 0]], armed: [[0, 0.5], [0.62, 0]] };
const KNOCKED = [[0, 'tell'], [0.5, 'recover'], [0.6, 'chain']];
G.knocked = anim(0.62, KNOCKED, back);
// (open: down on a knee, the clapper on the floor)
G.down = anim(0.5, [], { stagger: [[0, 0.4], [0.07, 1], [0.14, 0.85], [0.34, 0.05], [0.5, 0]],
	armed: [[0, 0.4], [0.1, 0.6], [0.3, 1], [0.5, 1]],
	yaw: [[0, 70], [0.5, 62]], pitch: [[0, 30], [0.12, 20], [0.32, -26], [0.5, -27]],
	hand_out: [[0, 0.5], [0.5, 0.62]], hand_up: [[0, 1.9], [0.14, 1.8], [0.34, 0.95], [0.5, 0.92]],
	lean: [[0, 0], [0.14, 0], [0.36, 0.8], [0.5, 0.85]], crouch: [[0, 0.1], [0.14, 0.35], [0.36, 0.95], [0.5, 1]], lunge: [[0, 0], [0.36, 0.7], [0.5, 0.75]],
});

// ---- hers
const B = {};
B.RESET = anim(0.001, [], {});
// (white) her arm drawn back, the spike pointing at you all the while, and it's there: quick
B.stab = anim(1.2, calls('Edge', { step: [0.36, 20, 0.56], on: 0.43, off: 0.60 }), {
	armed: [[0, 0.4], [0.10, 1], [0.80, 1], [1.15, 0]],
	yaw: [[0, 0]], pitch: [[0, 0]], aim: [[0, 1]],
	hand_out: [[0, 0.3], [0.24, -0.62, 0.5], [0.40, -0.72], [0.50, 1.45], [0.62, 1.5], [1.2, 0.5]],
	hand_up: [[0, 1.9], [0.24, 2.45], [0.40, 2.5], [0.50, 2.25], [0.62, 2.1], [1.2, 1.8]],
	hand_side: [[0, 0.4], [0.24, 0.5], [0.40, 0.5], [0.50, 0.1], [1.2, 0.4]],
	coil: [[0, 0], [0.24, 0.65], [0.40, 0.75], [0.50, -0.6], [0.65, -0.65], [1.2, 0]],
	crouch: [[0, 0], [0.24, 0.35], [0.40, 0.45], [0.52, 0.35], [1.2, 0]],
	lean: [[0, 0], [0.24, 0], [0.40, 0.05], [0.50, 0.85], [0.70, 0.75], [1.2, 0]],
	lunge: [[0, 0], [0.28, 0.5], [0.48, 1], [0.8, 0.9], [1.15, 0]],
	arm_out: [[0, 0], [0.3, 0.3], [0.5, 1], [0.8, 0.7], [1.1, 0]],
});
// (white) the same, off the floor: it reaches you on a wall
B.leap = anim(1.45, [[0, 'tell'], [0.50, 'strike_on', ['Edge']], [0.51, 'leap_at_you', [0.36, 0.5]], [0.92, 'strike_off', ['Edge']], [0.935, 'recover'], [0.98, 'chain']], {
	armed: [[0, 0.4], [0.12, 1], [1.08, 1], [1.4, 0]],
	yaw: [[0, 0]], pitch: [[0, 0]], aim: [[0, 1]],
	hand_out: [[0, 0.3], [0.3, -0.62, 0.5], [0.64, -0.72], [0.80, 1.4], [0.95, 1.5], [1.45, 0.5]],
	hand_up: [[0, 1.9], [0.3, 2.3], [0.64, 2.5], [0.80, 2.25], [1.45, 1.8]],
	hand_side: [[0, 0.4], [0.3, 0.5], [0.64, 0.5], [0.80, 0.1], [1.45, 0.4]],
	coil: [[0, 0], [0.3, 0.6], [0.64, 0.75], [0.80, -0.6], [1.0, -0.6], [1.45, 0]],
	crouch: [[0, 0], [0.3, 0.9], [0.48, 1], [0.56, -0.3], [0.8, 0], [0.95, 0.6], [1.45, 0]],
	lean: [[0, 0], [0.3, 0.5], [0.48, 0.6], [0.80, 1], [1.0, 0.7], [1.45, 0]],
	lunge: [[0, 0], [0.3, 0.6], [0.6, 1], [1.05, 0.9], [1.4, 0]],
	arm_out: [[0, 0], [0.4, 0.6], [0.8, 1], [1.05, 0.7], [1.35, 0]],
});
// (white) two quick cuts, across and back
B.cut = anim(1.1, calls('Edge', { step: [0.36, 18, 0.55], on: 0.43, off: 0.57 }), {
	armed: [[0, 0.4], [0.12, 1], [0.76, 1], [1.05, 0]],
	yaw: [[0, 50], [0.24, 118, 0.5], [0.40, 126], [0.44, 104], [0.56, -92], [0.68, -112], [1.1, -30]],
	pitch: [[0, 0], [0.24, 26], [0.40, 24], [0.46, 4], [0.56, -8], [1.1, -20]],
	hand_out: [[0, 0.5], [0.24, 0.7], [0.40, 0.75], [0.49, 1.2], [0.58, 0.95], [1.1, 0.5]],
	hand_up: [[0, 1.9], [0.24, 2.35], [0.40, 2.4], [0.49, 1.95], [0.58, 1.75], [1.1, 1.8]],
	coil: [[0, 0], [0.24, 0.35], [0.40, 0.4], [0.54, -0.4], [0.7, -0.5], [1.1, 0]],
	crouch: [[0, 0], [0.3, 0.2], [0.5, 0.3], [1.1, 0]],
	lean: [[0, 0], [0.24, 0], [0.48, 0.55], [0.7, 0.45], [1.1, 0]],
	lunge: [[0, 0], [0.3, 0.4], [0.48, 1], [0.76, 0.9], [1.05, 0]],
	arm_out: [[0, 0], [0.3, 0.5], [0.5, 1], [0.8, 0.6], [1.05, 0]],
});
B.cut_back = anim(1.0, calls('Edge', { step: [0.22, 16, 0.43], on: 0.31, off: 0.46 }), {
	armed: [[0, 1], [0.66, 1], [0.95, 0]],
	yaw: [[0, -112], [0.16, -122, 0.5], [0.28, -120], [0.32, -100], [0.45, 96], [0.56, 112], [1.0, 50]],
	pitch: [[0, 0], [0.16, 22], [0.28, 20], [0.33, 4], [0.45, -6], [1.0, -20]],
	hand_out: [[0, 0.8], [0.18, 0.6], [0.28, 0.62], [0.38, 1.15], [0.46, 1.0], [1.0, 0.5]],
	hand_up: [[0, 1.8], [0.18, 2.3], [0.28, 2.3], [0.38, 1.95], [0.46, 1.8], [1.0, 1.8]],
	coil: [[0, -0.5], [0.2, -0.65], [0.42, 0.35], [0.56, 0.4], [1.0, 0]],
	crouch: [[0, 0.25], [0.4, 0.3], [1.0, 0]],
	lean: [[0, 0.4], [0.18, 0.1], [0.36, 0.55], [0.56, 0.45], [1.0, 0]],
	lunge: [[0, 0.7], [0.2, 0.4], [0.38, 1], [0.62, 0.9], [0.95, 0]],
	arm_out: [[0, 0.5], [0.4, 1], [0.95, 0]],
});
// (red) the same stab with all of her behind it: right through where you were
B.stab_big = anim(2.05, calls('Edge', { step: [0.98, 34, 1.26], on: 1.02, off: 1.28 }), {
	armed: [[0, 0.4], [0.16, 1], [1.60, 1], [2.0, 0]],
	yaw: [[0, 0]], pitch: [[0, 0]], aim: [[0, 1]],
	hand_out: [[0, 0.3], [0.45, -0.75, 0.5], [0.98, -0.85], [1.10, 1.5], [1.30, 1.55], [2.05, 0.5]],
	hand_up: [[0, 1.9], [0.45, 2.5], [0.98, 2.4], [1.10, 1.9], [1.35, 1.75], [2.05, 1.8]],
	hand_side: [[0, 0.4], [0.45, 0.45], [0.98, 0.4], [1.10, 0], [2.05, 0.4]],
	coil: [[0, 0], [0.45, 0.9, 0.6], [0.98, 1], [1.12, -0.7], [1.4, -0.75], [2.05, 0]],
	crouch: [[0, 0], [0.45, 0.85], [0.98, 1], [1.12, 0.6], [1.5, 0.55], [2.05, 0]],
	lean: [[0, 0], [0.45, 0.3], [0.98, 0.4], [1.12, 1], [1.5, 0.8], [2.05, 0]],
	lunge: [[0, 0], [0.45, 0.8], [1.08, 1], [1.6, 0.9], [2.0, 0]],
	arm_out: [[0, 0], [0.45, 0.7], [1.0, 0.8], [1.12, 1], [1.7, 0.5], [2.0, 0]],
	heat: [[0, 0], [0.18, 0.7], [0.98, 1], [1.28, 0.9], [1.6, 0]],
});
B.rush = anim(1.9, calls('Front', { step: [0.84, 27, 1.38], on: 0.86, off: 1.36 }), {
	armed: [[0, 0.4], [0.2, 1], [1.5, 1], [1.9, 0]],
	yaw: [[0, 20], [0.3, 62, 0.5], [0.8, 66], [0.95, 26], [1.36, 20], [1.9, 40]],
	pitch: [[0, 0], [0.3, 18], [0.8, 20], [0.95, 0], [1.36, -4], [1.9, -15]],
	hand_out: [[0, 0.4], [0.3, 0.2], [0.8, 0.1], [0.95, 1.2], [1.36, 1.25], [1.9, 0.5]],
	hand_up: [[0, 1.9], [0.3, 2.3], [0.8, 2.35], [0.95, 2.05], [1.36, 1.95], [1.9, 1.8]],
	coil: [[0, 0], [0.3, 0.5], [0.8, 0.6], [0.95, -0.2], [1.9, 0]],
	crouch: [[0, 0], [0.3, 0.7], [0.8, 0.85], [0.95, 0.4], [1.36, 0.4], [1.9, 0]],
	lean: [[0, 0], [0.3, 0.4], [0.8, 0.5], [0.95, 1], [1.3, 1], [1.5, 0], [1.9, 0]],
	lunge: [[0, 0], [0.3, 0.8], [0.8, 0.9], [0.9, 0.5], [1.3, 0.5], [1.42, 1], [1.9, 0]],
	arm_out: [[0, 0], [0.4, 0.5], [0.9, 1], [1.4, 1], [1.8, 0]],
	heat: [[0, 0], [0.18, 0.7], [0.8, 1], [1.36, 0.9], [1.6, 0]],
});
B.knocked = anim(0.62, KNOCKED, back);
// (open: bent over her own spike, its point in the floor)
B.down = anim(0.5, [], { stagger: [[0, 0.4], [0.07, 1], [0.14, 0.85], [0.34, 0.05], [0.5, 0]],
	armed: [[0, 0.4], [0.1, 0.6], [0.3, 1], [0.5, 1]],
	yaw: [[0, 40], [0.5, 24]], pitch: [[0, 40], [0.12, 30], [0.32, -50], [0.5, -52]],
	hand_out: [[0, 0.5], [0.5, 0.7]], hand_up: [[0, 2.2], [0.14, 2.1], [0.34, 1.35], [0.5, 1.32]],
	lean: [[0, 0], [0.14, 0], [0.36, 0.95], [0.5, 1]], crouch: [[0, 0.1], [0.14, 0.3], [0.36, 0.7], [0.5, 0.75]], lunge: [[0, 0], [0.36, 0.5], [0.5, 0.55]],
});
const library = (who, A) => {
	let o = '[gd_resource type="AnimationLibrary" format=3]\n\n';
	for (const k in A) o += `[sub_resource type="Animation" id="a_${k}"]\n${A[k]}\n`;
	made[`resources/enemies/anims/${who}_body.tres`] = o + `[resource]\n_data = {\n${Object.keys(A).map(k => `&"${k}": SubResource("a_${k}")`).join(',\n')}\n}\n`;
};
library('groom', G);
library('bride', B);

// ---------- sounds and moves
class Res {
	constructor(type) { this.type = type; this.ext = []; this.sub = []; this.n = 0; }
	e(kind, path) { let x = this.ext.find(z => z.path === path); if (!x) { x = { kind, path, id: 'x' + (this.ext.length + 1) }; this.ext.push(x); } return `ExtResource("${x.id}")`; }
	s(script, props) { const id = 'r' + (++this.n); this.sub.push(`[sub_resource type="Resource" id="${id}"]\nscript = ${this.e('Script', script)}\n${props.join('\n')}\n`); return `SubResource("${id}")`; }
	sound(layers, volume) {
		const ids = layers.map(l => this.s('res://scripts/audio/sound_layer.gd', [`wave = "${l.w}"`, `from_hz = ${l.a ?? 100}`, `to_hz = ${l.b ?? l.a ?? 100}`, `duration = ${l.d}`, `volume = ${l.v}`, ...['delay', 'attack', 'smooth', 'vibrato_hz', 'vibrato_depth'].filter(k => l[k] !== undefined).map(k => `${k} = ${l[k]}`)]));
		return this.s('res://scripts/audio/sound_def.gd', [`layers = Array[${this.e('Script', 'res://scripts/audio/sound_layer.gd')}]([${ids.join(', ')}])`, `volume = ${volume}`]);
	}
	write(file, script, props) {
		const main = `script = ${this.e('Script', script)}`;
		made[file] = `[gd_resource type="Resource" script_class="${this.type}" format=3]\n\n` + this.ext.map(x => `[ext_resource type="${x.kind}" path="${x.path}" id="${x.id}"]`).join('\n') + '\n\n' + this.sub.join('\n') + (this.sub.length ? '\n' : '') + `[resource]\n${main}\n${props.join('\n')}\n`;
	}
}
// (his: iron, low, a bell with no bell round it. Hers: thin and high, a finger round a glass. What you can't parry groans, as with everybody.)
const IRON = h => [{ w: 'sine', a: h, b: h * 1.32, d: 0.6, v: 0.24, attack: 0.05 }, { w: 'sine', a: h * 2.72, b: h * 3.5, d: 0.5, v: 0.12, attack: 0.08 }, { w: 'noise', d: 0.5, v: 0.14, attack: 0.2, smooth: 0.3 }];
const GLASS = h => [{ w: 'sine', a: h, b: h * 1.5, d: 0.42, v: 0.18, attack: 0.05 }, { w: 'sine', a: h * 2.41, b: h * 3.5, d: 0.36, v: 0.10, attack: 0.07 }, { w: 'noise', d: 0.4, v: 0.12, attack: 0.16, smooth: 0.05 }];
const GROAN = h => [{ w: 'saw', a: h, b: h * 1.45, d: 1.0, v: 0.30, attack: 0.16, vibrato_hz: 11, vibrato_depth: 0.05 }, { w: 'saw', a: h * 1.51, b: h * 2.1, d: 1.0, v: 0.18, attack: 0.26, vibrato_hz: 9, vibrato_depth: 0.06 }, { w: 'sine', a: h * 0.5, b: h * 0.72, d: 1.0, v: 0.6, attack: 0.1 }, { w: 'noise', d: 0.95, v: 0.22, attack: 0.5, smooth: 0.7 }];
const HEAVY = [{ w: 'noise', d: 0.42, v: 0.9, attack: 0.07, smooth: 0.6 }, { w: 'sine', a: 480, b: 170, d: 0.5, v: 0.13, attack: 0.03 }, { w: 'sine', a: 105, b: 38, d: 0.45, v: 0.7, attack: 0.02 }];
const CHAIN = [{ w: 'noise', d: 0.5, v: 0.5, attack: 0.02, smooth: 0.1 }, { w: 'sine', a: 1900, b: 1500, d: 0.4, v: 0.08, attack: 0.01, vibrato_hz: 34, vibrato_depth: 0.2 }, ...HEAVY.slice(1)];
const THIN = [{ w: 'noise', d: 0.24, v: 0.6, attack: 0.04, smooth: 0.35 }, { w: 'sine', a: 1500, b: 800, d: 0.35, v: 0.13, attack: 0.03 }];
const HIT = 'res://scripts/enemies/moves/hit_def.gd', MOVE = 'res://scripts/enemies/moves/move_def.gd';
function move(who, id, m) {
	const r = new Res('MoveDef'), p = [];
	p.push(`id = &"${id}"`, `label = "${m.label}"`, `lab_name = "${m.lab}"`, `codex_tell = "${m.tell ?? ''}"`, `codex_answer = "${m.answer ?? ''}"`);
	for (const [k, v] of Object.entries(m.set)) p.push(`${k} = ${v}`);
	if (m.follow) p.push(`followups = Array[StringName]([${m.follow.map(x => `&"${x}"`).join(', ')}])`);
	if (m.sound) p.push(`tell = ${r.sound(m.sound[0], m.sound[1])}`);
	if (m.swing) p.push(`swing = ${r.sound(m.swing[0], m.swing[1])}`);
	if (m.hit) p.push(`hits = Array[${r.e('Script', HIT)}]([${r.s(HIT, [`shape = &"${m.hit.shape ?? 'Edge'}"`, `damage = ${m.hit.damage}`, `tags = PackedStringArray("melee"${m.hit.red ? ', "heavy"' : ''})`, ...(m.hit.red ? ['flags = 6'] : []), `push = ${m.hit.push}`])}])`);
	r.write(`resources/enemies/${who}/${id}.tres`, MOVE, p);
}
const near = { max_range: 14, max_angle: 180, hyper_armour: true, track_tell: 900, keeps_coming: 1.4, comes_to: 5.0, cooldown: 0 };
const parry = { parry_down: 0.5 };
const white = { damage: 28, push: 6 };
move('groom', 'swing', { lab: 'Side swing', label: 'side swing', tell: 'he drags the clapper out behind him and brings it round, slowly', answer: 'parry it', set: { weight: 1, ...near, ...parry, comes_to: 3.4, step_stops_at: 2.6 }, sound: [IRON(300), 1.2], swing: [HEAVY, 1.1], hit: white });
move('groom', 'tall', { lab: 'Late overhead', label: 'overhead', tell: 'the clapper goes up over his head and stays there longer than you think', answer: 'parry it, late', set: { weight: 1, ...near, ...parry, comes_to: 3.4, step_stops_at: 2.6 }, sound: [IRON(380), 1.2], swing: [HEAVY, 1.2], hit: white });
move('groom', 'round', { lab: 'Red swing round on its chain', label: 'swing on the chain', tell: 'he lets out the chain, once round over his head; the clapper burns red', answer: 'you can only dodge it: it goes round just over the floor. Jump', set: { weight: 0.6, ...near, comes_to: 4.6, step_stops_at: 0, track_tell: 420, cooldown: 3 }, sound: [GROAN(56), 1.25], swing: [CHAIN, 1.4], hit: { shape: 'Sweep', damage: 50, push: 8, red: true } });
move('groom', 'throw', { lab: 'Clapper thrown on its chain', label: 'thrown clapper', tell: 'far off, or you up on a wall: he winds up behind him and throws it at you on its chain', answer: 'parry it: it goes back the way it came', set: { weight: 1, min_range: 8, max_range: 40, max_angle: 180, hyper_armour: true, track_tell: 900, cooldown: 0, ...parry }, sound: [[...IRON(240), { w: 'noise', d: 0.7, v: 0.12, attack: 0.3, smooth: 0.1 }], 1.25], swing: [CHAIN, 1.3], hit: { ...white, push: 9 } });
move('groom', 'rush', { lab: 'Red rush from both sides', label: 'rush', tell: 'both of them go down low, burning red, one on each side of you', answer: 'you can only dodge it: to the side, late', set: { weight: 0, max_range: 30, max_angle: 180, hyper_armour: true, track_tell: 700, cooldown: 0 }, sound: [GROAN(66), 1.2], swing: [HEAVY, 1.3], hit: { shape: 'Front', damage: 50, push: 9, red: true } });
move('groom', 'knocked', { lab: 'Thrown back by your parry', label: '', set: { weight: 0, max_range: 0, track_tell: 300 }, sound: [IRON(220), 0.8] });
move('bride', 'stab', { lab: 'Long stab', label: 'stab', tell: 'her arm goes back, the spike pointing at you all the while', answer: 'parry it: it\'s quick', set: { weight: 1, ...near, ...parry, step_stops_at: 2.9 }, sound: [GLASS(760), 1.1], swing: [THIN, 1.1], hit: { ...white, damage: 25 } });
move('bride', 'leap', { lab: 'Leaping stab', label: 'leaping stab', tell: 'far off, or you up on a wall: she goes down low and comes at you through the air', answer: 'parry it, or dash late', set: { weight: 1, min_range: 7, max_range: 45, max_angle: 180, hyper_armour: true, track_tell: 900, cooldown: 0, ...parry, leap_lead: 1, leap_lead_up: 1, leap_far: 30, leap_skid: 5, leap_bounce: 2 }, sound: [GLASS(560), 1.2], swing: [THIN, 1.3], hit: { ...white, damage: 25, push: 8 } });
move('bride', 'cut', { lab: 'Two quick cuts, the first', label: 'quick cut', tell: 'the spike out to her side: one cut across, one back', answer: 'parry each of them', set: { weight: 1, ...near, ...parry, comes_to: 4.4, step_stops_at: 2.6, followup_chance: 1 }, follow: ['cut_back'], sound: [GLASS(900), 1.1], swing: [THIN, 1.0], hit: { ...white, damage: 22 } });
move('bride', 'cut_back', { lab: 'Two quick cuts, the second', label: 'quick cut', set: { weight: 0, ...near, ...parry, step_stops_at: 2.6, keeps_coming: 2.0, comes_to: 0 }, sound: [GLASS(1040), 1.0], swing: [THIN, 1.0], hit: { ...white, damage: 22 } });
move('bride', 'stab_big', { lab: 'Red stab, her whole body', label: 'whole-body stab', tell: 'she winds up all the way down to the floor, the spike burns red', answer: 'you can only dodge it: to the side, late. She goes right through where you were', set: { weight: 0.6, ...near, max_range: 20, comes_to: 8, step_stops_at: 0, track_tell: 520, cooldown: 3 }, sound: [GROAN(92), 1.25], swing: [[...THIN, ...HEAVY.slice(2)], 1.4], hit: { damage: 50, push: 8, red: true } });
move('bride', 'rush', { lab: 'Red rush from both sides', label: 'rush', tell: 'both of them go down low, burning red, one on each side of you', answer: 'you can only dodge it: to the side, late', set: { weight: 0, max_range: 30, max_angle: 180, hyper_armour: true, track_tell: 700, cooldown: 0 }, sound: [GROAN(88), 1.1], swing: [THIN, 1.3], hit: { shape: 'Front', damage: 50, push: 9, red: true } });
move('bride', 'knocked', { lab: 'Thrown back by your parry', label: '', set: { weight: 0, max_range: 0, track_tell: 300 }, sound: [GLASS(620), 0.8] });
{
	const step = (who, layers, v) => { const r = new Res('SoundDef'); const ids = layers.map(l => r.s('res://scripts/audio/sound_layer.gd', [`wave = "${l.w}"`, `from_hz = ${l.a ?? 100}`, `to_hz = ${l.b ?? 100}`, `duration = ${l.d}`, `volume = ${l.v}`, ...(l.smooth ? [`smooth = ${l.smooth}`] : [])])); r.write(`resources/enemies/${who}/step.tres`, 'res://scripts/audio/sound_def.gd', [`layers = Array[${r.e('Script', 'res://scripts/audio/sound_layer.gd')}]([${ids.join(', ')}])`, `volume = ${v}`]); };
	step('groom', [{ w: 'sine', a: 88, b: 40, d: 0.14, v: 0.5 }, { w: 'noise', d: 0.10, v: 0.25, smooth: 0.6 }], 0.8);
	step('bride', [{ w: 'noise', d: 0.05, v: 0.2, smooth: 0.2 }, { w: 'sine', a: 900, b: 700, d: 0.04, v: 0.06 }], 0.5);
}
// ---------- what each is
const def = (who, d) => {
	const r = new Res('FighterDef');
	r.write(`resources/enemies/${who}/${who}.tres`, 'res://scripts/enemies/fighter/fighter_def.gd', [`title = "${d.title}"`, 'tier = 3', 'max_health = 90.0', 'head_height = 0.0', 'hits_on_parts = true', 'rip_most = 3.0', `subtitle = "${d.subtitle}"`, `about = "${d.about}"`, `hurt = "${d.hurt}"`, ...(d.dies ? [`death_title = "${d.dies}"`] : []),
		'sight_range = 200.0', 'give_up_range = 0.0', `walk_speed = ${d.walks}`, 'turn_speed = 620.0', 'keep_distance = 4.8', `weight = ${d.weight}`, 'blocks_you = true', 'dash_through = true', 'keeps_up = 1.1', 'aims_ahead = 1.0',
		`moves = Array[${r.e('Script', MOVE)}]([${d.moves.map(i => r.e('Resource', `res://resources/enemies/${who}/${i}.tres`)).join(', ')}])`,
		'unearned_damage = 0.33', 'opens_for = 1.4', 'deep_cut = 9.0', 'deep_cut_heals = 25.0', 'rest_min = 0.3', 'rest_max = 0.6', 'attack_cost = 0', 'joins_pack = false', 'spread = 0.0']);
};
const HURT = 'Alone a cut only scratches them. Get past one so they stand in line, and parry the near one: your parry goes through into the other, and both are open for one deep cut each. Out of line, a parry only throws that one back.';
def('groom', { title: 'The Groom', dies: 'KISSED THE BRIDE', subtitle: 'He still has her hand', about: 'Dead for centuries, his coat grown into his skin like wax. They were cut apart at the altar holding hands: his arm ends there. What he swings is the clapper of their wedding bell.', hurt: HURT, walks: 13, weight: 8, moves: ['swing', 'tall', 'round', 'throw', 'rush', 'knocked'] });
def('bride', { title: 'The Bride', subtitle: 'The ring is still on it', about: 'Dead for centuries, her veil grown into her face. His hand still holds her wrist. The finger with the ring on it went on growing.', hurt: HURT, walks: 17, weight: 5, moves: ['stab', 'leap', 'cut', 'cut_back', 'stab_big', 'rush', 'knocked'] });

// ---------- the scenes of their bodies, and theirs
const v3 = a => `Vector3(${a.join(', ')})`;
function body(who, b) {
	let o = '[gd_scene format=3]\n\n'; const ext = [], sub = [], nodes = [];
	const E = (k, p) => { let i = ext.findIndex(x => x[1] === p); if (i < 0) { ext.push([k, p]); i = ext.length - 1; } return `ExtResource("x${i + 1}")`; };
	const M = n => E('ArrayMesh', `res://assets/models/${who}/${n}.res`);
	const shape = (type, props) => { sub.push(`[sub_resource type="${type}" id="r${sub.length + 1}"]\n${props}\n`); return `SubResource("r${sub.length}")`; };
	const at = (x, y, z) => `transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, ${x}, ${y}, ${z})`;
	const box = (x, y, z) => shape('BoxShape3D', `size = Vector3(${x}, ${y}, ${z})`);
	const part = (path, sh, pos, extra = '') => { nodes.push(`[node name="Part" type="Area3D" parent="${path}"]\nscript = ${E('Script', 'res://scripts/enemies/fighter/body_part.gd')}\n${extra}`); nodes.push(`[node name="CollisionShape3D" type="CollisionShape3D" parent="${path}/Part"]\n${at(...pos)}\nshape = ${sh}\n`); };
	const mesh = (name, m, parent, group = '') => nodes.push(`[node name="${name}" type="MeshInstance3D" parent="${parent}"${group ? ` groups=["${group}"]` : ''}]\nmesh = ${M(m)}\n`);
	nodes.push('[node name="Body" type="Node3D"]\n');
	nodes.push(`[node name="Rig" type="Node3D" parent="."]\nscript = ${E('Script', 'res://scripts/enemies/bodies/vow_rig.gd')}\n${Object.entries(b.rig).map(([k, v]) => `${k} = ${Array.isArray(v) ? v3(v) : v}`).join('\n')}\nstep_sound = ${E('Resource', `res://resources/enemies/${who}/step.tres`)}\nlook_turn = 110\nturns_to_run = false\n`);
	const s = b.size;
	mesh('Hips', 'hips', 'Rig'); part('Rig/Hips', box(...s.hips), [0, 0, 0]);
	mesh('Belly', 'belly', 'Rig/Hips'); part('Rig/Hips/Belly', box(...s.belly), [0, 0.2, 0]);
	mesh('Chest', 'chest', 'Rig/Hips/Belly'); part('Rig/Hips/Belly/Chest', box(...s.chest), [0, 0.3, 0]);
	mesh('Head', 'head', 'Rig/Hips/Belly/Chest'); part('Rig/Hips/Belly/Chest/Head', shape('SphereShape3D', `radius = ${s.head}`), [0, 0.24, 0], 'crit = true\n');
	for (const [n, m, on] of b.cloth) mesh(n, m, on, 'vow_cloth');
	for (const [n, m, on] of b.worn) mesh(n, m, on);
	for (const [S, r] of [['R', 'r'], ['L', 'l']]) {
		mesh('Thigh' + S, 'thigh_' + r, 'Rig'); part('Rig/Thigh' + S, box(...s.thigh), [0, -s.thigh[1] / 2, 0]);
		mesh('Shin' + S, 'shin_' + r, 'Rig'); part('Rig/Shin' + S, box(...s.shin), [0, -s.shin[1] / 2, 0]);
		mesh('Foot' + S, 'foot_' + r, 'Rig');
	}
	for (const [n, list, sz] of b.arms) {   // (W = the arm with its weapon, O = the other one)
		mesh(n, list[0], 'Rig');
		if (sz) part('Rig/' + n, box(...sz), [0, -sz[1] / 2, 0]);
		list.slice(1).forEach((m, i) => mesh(['Sleeve', 'More'][i], m, 'Rig/' + n));
	}
	nodes.push('[node name="Weapon" type="Node3D" parent="Rig"]\n');
	for (const [n, m, z] of b.weapon) nodes.push(`[node name="${n}" type="MeshInstance3D" parent="Rig/Weapon" groups=["vow_hot"]]\n${at(0, 0, z)}\nmesh = ${M(m)}\n`);
	nodes.push(`[node name="Lamp" type="OmniLight3D" parent="Rig/Weapon"]\n${at(0, 0.1, -b.long * 0.75)}\nvisible = false\nlight_color = Color(1, 0.12, 0.06, 1)\nomni_range = 7.0\n`);
	nodes.push(`[node name="Root" type="Marker3D" parent="Rig/Weapon"]\n${at(0, 0, -b.long * 0.3)}\n`, `[node name="Tip" type="Marker3D" parent="Rig/Weapon"]\n${at(0, 0, -b.long)}\n`);
	nodes.push(`[node name="Trail" type="MeshInstance3D" parent="Rig/Weapon"]\nscript = ${E('Script', 'res://scripts/enemies/bodies/blade_trail.gd')}\nroot_end = NodePath("../Root")\ntip_end = NodePath("../Tip")\n`);
	const hits = E('Script', 'res://scripts/enemies/moves/hit_shape.gd');
	nodes.push(`[node name="Edge" type="Area3D" parent="Rig/Weapon"]\n${at(0, 0, b.edge[1])}\nscript = ${hits}\n`, `[node name="CollisionShape3D" type="CollisionShape3D" parent="Rig/Weapon/Edge"]\nshape = ${box(...b.edge[0])}\n`);
	nodes.push(`[node name="Front" type="Area3D" parent="Rig"]\n${at(0, 1.35, -0.7)}\nscript = ${hits}\n`, `[node name="CollisionShape3D" type="CollisionShape3D" parent="Rig/Front"]\nshape = ${box(1.7, 2.6, 2.2)}\n`);
	nodes.push(`[node name="Low" type="Node3D" parent="Rig"]\n`);
	if (b.sweep) nodes.push(`[node name="Sweep" type="Area3D" parent="Rig/Low"]\n${at(0, 0.45, -b.sweep / 2)}\nscript = ${hits}\n`, `[node name="CollisionShape3D" type="CollisionShape3D" parent="Rig/Low/Sweep"]\nshape = ${box(0.9, 0.8, b.sweep)}\n`);
	if (b.chain) {
		sub.push(`[sub_resource type="MultiMesh" id="links"]\ntransform_format = 1\nmesh = ${M(b.chain)}\n`);
		nodes.push('[node name="Chain" type="MultiMeshInstance3D" parent="Rig"]\nmultimesh = SubResource("links")\n');
	}
	o += ext.map((x, i) => `[ext_resource type="${x[0]}" path="${x[1]}" id="x${i + 1}"]`).join('\n') + '\n\n' + sub.join('\n') + '\n' + nodes.join('\n');
	made[`scenes/enemies/bodies/${who}_body.tscn`] = o;
}
body('groom', {
	rig: { weapon_side: 1, chained: true, hips_at: [0, 1.5, 0], belly_at: [0, 1.62, 0.01], chest_at: [0, 2.02, 0.02], head_at: [0, 2.62, -0.06], shoulder_at: [0.56, 2.48, 0.02], hip_at: [0.2, 1.46, 0], arm: 0.76, forearm: 0.74, other_forearm: 0.42, thigh: 0.72, shin: 0.68,
		carries_at: [0.80, 1.26, 0.06], carries_way: [0.20, -0.52, 0.80], stands: 0.28, stride: 1.7, stride_per_speed: 0.2, step_height: 0.26, run_at: 12 },
	size: { hips: [0.72, 0.42, 0.52], belly: [0.72, 0.5, 0.54], chest: [1.15, 0.72, 0.62], head: 0.3, thigh: [0.4, 0.74, 0.42], shin: [0.32, 0.7, 0.34] },
	cloth: [['Tails', 'tails', 'Rig/Hips']], worn: [],
	arms: [['ArmW', ['arm_r'], [0.36, 0.78, 0.36]], ['ForearmW', ['forearm_r'], [0.32, 0.76, 0.32]], ['HandW', ['fist_r']], ['ArmO', ['arm_l'], [0.36, 0.78, 0.36]], ['ForearmO', ['stump', 'sleeve'], [0.3, 0.5, 0.3]]],
	weapon: [['Clapper', 'clapper', 0]], long: 1.78, edge: [[0.55, 0.95, 2.2], -1.0], sweep: 6.9, chain: 'link',
});
body('bride', {
	rig: { weapon_side: -1, chained: false, hips_at: [0, 1.9, 0], belly_at: [0, 2.02, 0.01], chest_at: [0, 2.42, 0.02], head_at: [0, 3.1, -0.01], shoulder_at: [0.275, 2.875, 0.02], hip_at: [0.115, 1.9, 0], arm: 0.84, forearm: 0.88, other_forearm: 0.88, thigh: 0.93, shin: 0.9,
		carries_at: [0.52, 1.62, -0.42], carries_way: [0.05, -0.52, -0.84], stands: 0.15, stride: 1.9, stride_per_speed: 0.18, step_height: 0.2, run_at: 15 },
	size: { hips: [0.5, 0.42, 0.44], belly: [0.42, 0.5, 0.4], chest: [0.62, 0.66, 0.44], head: 0.28, thigh: [0.34, 0.95, 0.34], shin: [0.28, 0.92, 0.3] },
	cloth: [['Skirt', 'skirt', 'Rig/Hips'], ['Veil', 'veil', 'Rig/Hips/Belly/Chest/Head']], worn: [['Waist', 'waist', 'Rig/Hips/Belly'], ['Bodice', 'bodice', 'Rig/Hips/Belly/Chest']],
	arms: [['ArmW', ['arm_l', 'sleeve_l'], [0.24, 0.86, 0.24]], ['ForearmW', ['forearm_l', 'cuff_l'], [0.22, 0.9, 0.22]], ['HandW', ['fist_l']], ['ArmO', ['arm_r', 'sleeve_r'], [0.24, 0.86, 0.24]], ['ForearmO', ['forearm_r', 'cuff_r'], [0.22, 0.9, 0.22]], ['HandO', ['fist_r', 'his_hand', 'his_sleeve']]],
	weapon: [['Spike', 'spike', 0], ['Ring', 'ring', -0.18]], long: 1.68, edge: [[0.42, 0.7, 2.3], -0.65],
});
function fighter(who, name, d) {
	const E = [], S = [], e = (k, p) => { let i = E.findIndex(x => x[1] === p); if (i < 0) { E.push([k, p]); i = E.length - 1; } return `ExtResource("x${i + 1}")`; };
	const layer = l => { S.push(`[sub_resource type="Resource" id="r${S.length + 1}"]\nscript = ${e('Script', 'res://scripts/audio/sound_layer.gd')}\nwave = "${l.w}"\nfrom_hz = ${l.a ?? 100}\nto_hz = ${l.b ?? 100}\nduration = ${l.d}\nvolume = ${l.v}\n${l.attack ? `attack = ${l.attack}\n` : ''}${l.smooth ? `smooth = ${l.smooth}\n` : ''}`); return `SubResource("r${S.length}")`; };
	S.push(`[sub_resource type="CapsuleShape3D" id="r1"]\nradius = ${d.wide}\nheight = ${d.tall}\n`);
	const ls = d.dies.map(layer);
	S.push(`[sub_resource type="Resource" id="r${S.length + 1}"]\nscript = ${e('Script', 'res://scripts/audio/sound_def.gd')}\nlayers = Array[${e('Script', 'res://scripts/audio/sound_layer.gd')}]([${ls.join(', ')}])\nvolume = 1.3\n`);
	const dies = `SubResource("r${S.length}")`;
	const n = `[node name="${name}" type="CharacterBody3D"]\nscript = ${e('Script', 'res://scripts/enemies/fighter/fighter.gd')}\ndef = ${e('Resource', `res://resources/enemies/${who}/${who}.tres`)}\n\n[node name="Shape" type="CollisionShape3D" parent="."]\ntransform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, ${d.tall / 2}, 0)\nshape = SubResource("r1")\n\n[node name="Body" parent="." instance=${e('PackedScene', `res://scenes/enemies/bodies/${who}_body.tscn`)}]\n\n[node name="Mover" type="Node" parent="."]\nscript = ${e('Script', 'res://scripts/enemies/movers/walk_mover.gd')}\naccel = ${d.accel}\n\n[node name="Moves" type="AnimationPlayer" parent="."]\ncallback_mode_process = 0\ncallback_mode_method = 1\nlibraries/ = ${e('AnimationLibrary', `res://resources/enemies/anims/${who}_body.tres`)}\n\n[node name="Feel" type="Node" parent="."]\nscript = ${e('Script', 'res://scripts/enemies/fighter/fighter_feel.gd')}\nkill = ${e('Resource', `res://resources/fx/kills/${who}.tres`)}\npoise = 0\ntwitch = 0.0\nkill_moment = false\ndeath_animation = &"down"\ndeath_color = Color(0.42, 0.36, 0.28, 1)\ndeath_bits = Array[Color]([Color(0.55, 0.48, 0.36, 1), Color(0.12, 0.09, 0.07, 1), Color(0.25, 0.02, 0.02, 1)])\ndeath_pieces = 5\ndeath_shake = 0.4\ndeath_sound = ${dies}\n`;
	made[`scenes/enemies/${who}.tscn`] = '[gd_scene format=3]\n\n' + E.map((x, i) => `[ext_resource type="${x[0]}" path="${x[1]}" id="x${i + 1}"]`).join('\n') + '\n\n' + S.join('\n') + '\n' + n;
}
fighter('groom', 'Groom', { wide: 0.58, tall: 3.1, accel: 90, dies: [{ w: 'sine', a: 210, b: 150, d: 1.6, v: 0.4, attack: 0.02 }, { w: 'noise', d: 0.7, v: 0.6, smooth: 0.7 }, { w: 'sine', a: 60, b: 24, d: 0.8, v: 0.8 }] });
fighter('bride', 'Bride', { wide: 0.44, tall: 3.4, accel: 130, dies: [{ w: 'sine', a: 1300, b: 420, d: 1.6, v: 0.2, attack: 0.05 }, { w: 'noise', d: 0.6, v: 0.5, smooth: 0.5 }, { w: 'sine', a: 70, b: 28, d: 0.6, v: 0.6 }] });
