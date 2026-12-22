// First drafts for a NEW enemy or boss, out of numbers: the animations of its moves, its resources (moves, sounds, shots, what it is) and its body's scene.
//
//   node tools/bodies/first_draft.js <recipe.js>
//
// THE FILES IN GODOT ARE THE ONLY TRUTH. This only makes what isn't there yet:
//   - a file that is there already is left alone, whoever made it, and it says so. There is no way to overwrite one from here.
//   - the one thing it adds to a file that is there: a new animation in an AnimationLibrary. The ones in it stay as they are, to the letter.
// So a recipe is for the first draft: run it once, then change things in Godot. Run again, it changes nothing. Don't keep the recipe in the project:
// it would look like a second truth and be wrong after the first change in Godot. (That is what happened to the recipes of the first bosses,
// blade_moves.js and vow_moves.js. They're gone from here; git has them, good as examples of numbers for whole
// bosses: git show ce0c0ef0:tools/bodies/blade_moves.js)
//
// A recipe:
//   module.exports = d => {
//     // the pose numbers of its rig (what each is at rest); `curves`: those joined with curves, not straight lines (what goes 0..1 stays straight:
//     // a curve would go past it). A move: its length, [when, what to call on the fighter, with what], and the keys: [when, how much, (easing)].
//     d.animations('resources/enemies/anims/x_body.tres', { armed: 0, yaw: 60 }, ['yaw'], {
//       swing: [1.2, [[0, 'tell'], [0.5, 'strike_on', ['Edge']], [0.67, 'strike_off', ['Edge']], [0.69, 'recover'], [0.7, 'chain']], { yaw: [[0, 80], [0.5, 108, 0.5], [0.67, -112]] }],
//     });
//     d.resource('resources/enemies/x/swing.tres', 'MoveDef', 'res://scripts/enemies/moves/move_def.gd', r => [
//       'id = &"swing"', `tell = ${r.sound([{ w: 'sine', a: 720, b: 1080, d: 0.42, v: 0.2 }], 1.1)}`, `at_your_dash = ${r.ext('Resource', 'res://...')}` ]);
//     d.scene('scenes/enemies/bodies/x_body.tscn', s => { s.node('Body', 'Node3D'); s.node('Hips', 'MeshInstance3D', '.', [`mesh = ${s.ext('ArrayMesh', 'res://...')}`]); });
//   };
const fs = require('fs'), path = require('path');
const ROOT = path.join(__dirname, '..', '..');

const num = x => { const s = String(+(+x).toFixed(4)); return s.includes('.') ? s : s + '.0'; };
const arg = v => typeof v === 'object' ? v.raw : typeof v === 'string' ? `&"${v}"` : num(v);   // ({ raw: 'NodePath("Body/Rig/Muzzle")' }: as it is)

// One animation, as Godot writes it: a track that calls the fighter, and one for every pose number of its rig.
function animation(poses, curves, length, calls, keys, rig = 'Body/Rig') {
	for (const k of Object.keys(keys)) if (!(k in poses)) throw new Error('no such pose number: ' + k);
	let tracks = 0, out = `length = ${num(length)}\n`;
	const track = (type, at, curve, body) => {
		const t = `tracks/${tracks++}/`;
		out += `${t}type = "${type}"\n${t}imported = false\n${t}enabled = true\n${t}path = NodePath("${at}")\n${t}interp = ${curve ? 2 : 1}\n${t}loop_wrap = true\n${t}keys = {\n${body}\n}\n`;
	};
	const list = (name, xs) => `"${name}": PackedFloat32Array(${xs.join(', ')}),\n`;
	if (calls.length)
		track('method', '.', false, list('times', calls.map(c => +c[0].toFixed(3))) + list('transitions', calls.map(() => 1))
			+ `"values": [${calls.map(c => `{\n"args": [${(c[2] || []).map(arg).join(', ')}],\n"method": &"${c[1]}"\n}`).join(', ')}]`);
	for (const k of Object.keys(poses)) {
		const ks = keys[k] || [[0, poses[k]]];
		track('value', `${rig}:${k}`, curves.includes(k), list('times', ks.map(x => +x[0].toFixed(3))) + list('transitions', ks.map(x => x[2] ?? 1))
			+ `"update": 0,\n"values": [${ks.map(x => num(x[1])).join(', ')}]`);
	}
	return out;
}

// What a .tres or a .tscn is made of: the files it uses (ext), the resources inside it (sub).
class Parts {
	constructor() { this.exts = []; this.subs = []; }
	ext(type, file) {
		let i = this.exts.findIndex(x => x.file === file);
		if (i < 0) i = this.exts.push({ type, file }) - 1;
		return `ExtResource("x${i + 1}")`;
	}
	sub(type, props) {
		const id = 'r' + (this.subs.length + 1);
		this.subs.push(`[sub_resource type="${type}" id="${id}"]\n${props.join('\n')}\n`);
		return `SubResource("${id}")`;
	}
	// a resource with a script of ours
	own(script, props) { return this.sub('Resource', [`script = ${this.ext('Script', script)}`, ...props]); }
	// a sound: its layers ({ w: wave, a: from_hz, b: to_hz, d: duration, v: volume, delay, attack, smooth, vibrato_hz, vibrato_depth }) and how loud it is
	sound(layers, volume) {
		const LAYER = 'res://scripts/audio/sound_layer.gd';
		const ids = layers.map(l => this.own(LAYER, [`wave = "${l.w}"`, `from_hz = ${l.a ?? 100}`, `to_hz = ${l.b ?? l.a ?? 100}`, `duration = ${l.d}`, `volume = ${l.v}`,
			...['delay', 'attack', 'smooth', 'vibrato_hz', 'vibrato_depth'].filter(k => l[k] !== undefined).map(k => `${k} = ${l[k]}`)]));
		return this.own('res://scripts/audio/sound_def.gd', [`layers = Array[${this.ext('Script', LAYER)}]([${ids.join(', ')}])`, `volume = ${volume}`]);
	}
	head() { return this.exts.map((x, i) => `[ext_resource type="${x.type}" path="${x.file}" id="x${i + 1}"]`).join('\n') + '\n\n' + this.subs.join('\n'); }
}

function resource(type, script, fill) {
	const r = new Parts(), props = fill(r), own = `script = ${r.ext('Script', script)}`;
	return `[gd_resource type="Resource" script_class="${type}" format=3]\n\n${r.head()}${r.subs.length ? '\n' : ''}[resource]\n${own}\n${props.join('\n')}\n`;
}

function scene(fill) {
	const s = new Parts(), nodes = [];
	s.node = (name, type, parent, props = [], more = '') => { nodes.push(`[node name="${name}" type="${type}"${parent ? ` parent="${parent}"` : ''}${more}]\n${props.map(p => p + '\n').join('')}`); };
	s.at = (x, y, z) => `transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, ${x}, ${y}, ${z})`;
	fill(s);
	return `[gd_scene format=3]\n\n${s.head()}\n${nodes.join('\n')}`;
}

// ---------- what goes to disk: only what isn't there

const said = [];
function make(file, text) {
	const at = path.join(ROOT, file);
	if (fs.existsSync(at)) return said.push(`there already, not touched   ${file}`);
	fs.mkdirSync(path.dirname(at), { recursive: true });
	fs.writeFileSync(at, text);
	said.push(`made                         ${file}`);
}

function animations(file, poses, curves, moves, rig) {
	const made = Object.entries(moves).map(([name, [length, calls, keys]]) => [name, animation(poses, curves, length, calls, keys, rig)]);
	const at = path.join(ROOT, file), block = ([name, a]) => `[sub_resource type="Animation" id="a_${name}"]\n${a}\n`, entry = ([name]) => `&"${name}": SubResource("a_${name}")`;
	if (!fs.existsSync(at))
		return make(file, `[gd_resource type="AnimationLibrary" format=3]\n\n${made.map(block).join('')}[resource]\n_data = {\n${made.map(entry).join(',\n')}\n}\n`);
	const was = fs.readFileSync(at, 'utf8').replace(/\r\n/g, '\n'), cut = was.lastIndexOf('\n[resource]\n') + 1;
	const data = /\n_data = \{\n([\s\S]*?)\n\}/.exec(was.slice(cut - 1));
	if (!cut || !data || !was.startsWith('[gd_resource type="AnimationLibrary"')) throw new Error(`${file} isn't an AnimationLibrary I can read: nothing done`);
	const fresh = made.filter(([name]) => !data[1].includes(`"${name}": `));
	for (const [name] of fresh) if (was.includes(`id="a_${name}"`)) throw new Error(`${file} has another animation under the id a_${name}: nothing done`);
	if (!fresh.length) return said.push(`there already, not touched   ${file}`);
	fs.writeFileSync(at, was.slice(0, cut) + fresh.map(block).join('') + was.slice(cut).replace(data[1], () => data[1] + ',\n' + fresh.map(entry).join(',\n')));
	said.push(`added ${fresh.map(x => x[0]).join(', ')} to   ${file}`);
}

if (!process.argv[2]) {
	console.log('node tools/bodies/first_draft.js <recipe.js>   (what a recipe is: the top of this file)');
	process.exit(1);
}
require(path.resolve(process.argv[2]))({ animations, resource: (file, type, script, fill) => make(file, resource(type, script, fill)), scene: (file, fill) => make(file, scene(fill)) });
console.log(said.join('\n'));
