// What the recipes of the enemies drawn as a comic share: a recipe is a file for tools/bodies/first_draft.js that writes an enemy's scenes and files once (docs/comic_enemies.md).
const fs = require('fs');
const fix = file => { const t = fs.readFileSync(file, 'utf8'); fs.writeFileSync(file, t.replace(/\[node name="Body" type="x" parent="\."\]\nit = (ExtResource\("x\d+"\))\n/, '[node name="Body" parent="." instance=$1]\n')); };
const f = v => +(+v).toFixed(4);
// a node's place: [x,y,z], turned by [rx,ry,rz] degrees (Godot's order: y, x, z)
exports.at = (p, r = [0, 0, 0]) => { const [a, b, c] = r.map(d => d * Math.PI / 180), ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b), cc = Math.cos(c), sc = Math.sin(c);
	const m = [cb * cc + sb * sa * sc, -cb * sc + sb * sa * cc, sb * ca, ca * sc, ca * cc, -sa, -sb * cc + cb * sa * sc, sb * sc + cb * sa * cc, cb * ca]; return `transform = Transform3D(${[...m, ...p].map(f).join(', ')})`; };
const shapeOf = (s, o) => o.box ? s.sub('BoxShape3D', [`size = Vector3(${o.box.join(', ')})`]) : o.ball ? s.sub('SphereShape3D', [`radius = ${o.ball}`]) : s.sub('CapsuleShape3D', [`radius = ${o.capsule[0]}`, `height = ${o.capsule[1]}`]);
// a mesh of the body with a place your hits land on (part: {box|ball|capsule, at, turn, props: ['crit = true', 'knock_at = 5']}, or null: only a look)
exports.piece = (s, name, parent, mesh, part, more = []) => {
	s.node(name, 'MeshInstance3D', parent, [`mesh = ${s.ext('ArrayMesh', mesh)}`, ...more]);
	const own = (parent === '.' ? '' : parent + '/') + name;
	if (part) { s.node('Part', 'Area3D', own, [`script = ${s.ext('Script', 'res://scripts/enemies/fighter/body_part.gd')}`, ...(part.props || [])]); s.node('CollisionShape3D', 'CollisionShape3D', own + '/Part', [exports.at(part.at || [0, 0, 0], part.turn), `shape = ${shapeOf(s, part)}`]); }
};
// something of its body that hits you (its name is what a HitDef's shape says)
exports.hits = (s, name, parent, o) => { s.node(name, 'Area3D', parent, [`script = ${s.ext('Script', 'res://scripts/enemies/moves/hit_shape.gd')}`, ...(o.node ? [exports.at(o.node)] : [])]); s.node('CollisionShape3D', 'CollisionShape3D', parent + '/' + name, [exports.at(o.at || [0, 0, 0], o.turn), `shape = ${shapeOf(s, o)}`]); };
// the enemy's own scene. o: {title, about, def, body, shape: [radius, height, y], mover: {script, props, about}, moves: anims file, feel: [...], death: sound layers, light: {glow, lamp, calm, warn, open}, extra: s => ...}
exports.enemy = (d, file, o) => d.scene(file, s => {
	s.node(o.name, 'CharacterBody3D', null, [`editor_description = "${o.about}"`, `script = ${s.ext('Script', o.script || 'res://scripts/enemies/fighter/fighter.gd')}`, `def = ${s.ext('Resource', o.def)}`]);
	s.node('Shape', 'CollisionShape3D', '.', ['editor_description = "The capsule it stands and moves with. Its feet are at 0."', exports.at([0, o.shape[2] ?? o.shape[1] / 2, 0]), `shape = ${s.sub('CapsuleShape3D', [`radius = ${o.shape[0]}`, `height = ${o.shape[1]}`])}`]);
	s.node('Body', 'x', '.', [`it = ${s.ext('PackedScene', o.body)}`, 'editor_description = "What you see of it, a scene of its own: open that to change it. The animations in Moves move it, and a script in it moves what no animation can."']);
	s.node('Mover', 'Node', '.', [`editor_description = "${o.mover.about}"`, `script = ${s.ext('Script', o.mover.script)}`, ...(o.mover.props || [])]);
	s.node('Moves', 'AnimationPlayer', '.', ['editor_description = "One animation for each move, called like the move\'s id. It is the move\'s timing too: its calls track says when the wind-up starts, when it hits and when it is your turn."', 'callback_mode_process = 0', 'callback_mode_method = 1', `libraries/ = ${s.ext('AnimationLibrary', o.moves)}`]);
	s.node('Feel', 'Node', '.', ['editor_description = "How it feels to fight: the freeze when a hit lands, what makes it flinch (Poise), how it dies (Kill, a file of its own in resources/fx/kills)."', `script = ${s.ext('Script', 'res://scripts/enemies/fighter/fighter_feel.gd')}`, `kill = ${s.ext('Resource', o.kill)}`, ...o.feel, 'death_animation = &""', ...(o.death ? [`death_sound = ${s.sound(o.death[0], o.death[1])}`] : [])]);
	if (o.light) s.node('Light', 'Node', '.', ['editor_description = "Shows what it is doing: dim while it moves, bright from the wind-up until the blow, flickering while it is open."', `script = ${s.ext('Script', 'res://scripts/enemies/fighter/state_light.gd')}`, ...o.light]);
	if (o.extra) o.extra(s);
	s.node('Check', 'Node', '.', ['editor_description = "Wears a yellow triangle when something about this enemy is wrong: hold the mouse over it to read what. It looks again each time you save."', `script = ${s.ext('Script', 'res://scripts/enemies/fighter/enemy_scene_check.gd')}`]);
}) ?? fix(file);
// how it dies: the pieces, and its body that stays. o: {inside, glow: colours [r,g,b], gore: material path, guts, leaves: [...], opened: {}, body: [...more settings]}
exports.kill = (d, file, o) => d.resource(file, 'KillLook', 'res://scripts/fx/looks/kill_look.gd', r => {
	const spark = p => r.own('res://scripts/fx/looks/spark_look.gd', p), c = v => `Color(${v.join(', ')}, 1)`;
	return [
		`bits = ${spark(['count = 34', 'size = 2.2', 'size_variation = 0.7', 'pattern = 1', 'speed = 9', 'time = 0.8', 'time_variation = 0.0', 'gravity = 16', 'slow_down = 0.6'])}`,
		`sparks = ${spark(['count = 450', 'size = 0.8', 'streak = 0.035', 'brightness = 2.0', 'pattern = 2', 'spread = 95.0', 'speed = 34.0', 'speed_variation = 0.85', 'upward = 4.0', 'start_distance = 0.5', 'time = 1.0', 'time_variation = 0.7', 'shrink_from = 0.2', 'gravity = 18.0', 'slow_down = 2.0', 'bounce = 0.4'])}`,
		`chunks = ${spark(['count = 45', 'size = 2.2', 'size_variation = 0.7', 'spin = 18.0', 'pattern = 2', 'spread = 65.0', 'speed = 15.0', 'speed_variation = 0.7', 'upward = 5.0', 'start_distance = 0.4', 'time = 1.8', 'time_variation = 0.4', 'shrink_from = 0.7', 'gravity = 24.0', 'bounce = 0.5'])}`,
		`embers = ${spark(['count = 90', 'size = 0.9', 'size_variation = 0.7', 'brightness = 4.0', 'speed = 8.0', 'speed_variation = 0.9', 'start_distance = 1.0', 'time = 2.5', 'time_variation = 0.6', 'gravity = -0.5', 'slow_down = 2.5', 'shrink_from = 0.3'])}`,
		`cut = ${r.own('res://scripts/fx/looks/clean_cut_look.gd', ['glow = 2.2', 'own_color = true', `color = ${c(o.glow || [0.55, 0.03, 0.015])}`, `inside_color = ${c(o.inside || [0.22, 0.008, 0.01])}`])}`,
		`punch = ${r.own('res://scripts/fx/looks/punch_kill_look.gd', [])}`, `burn = ${r.own('res://scripts/fx/looks/burnt_kill_look.gd', [])}`,
		...(o.noBody ? [] : [`body = ${r.own('res://scripts/fx/looks/dead_body_look.gd', [`cut_glow_color = ${c(o.glow || [0.55, 0.03, 0.015])}`, `inside_color = ${c(o.inside || [0.22, 0.008, 0.01])}`, `gore = ${r.ext('Material', o.gore)}`,
			...(o.leaves ? [`leaves_out = PackedStringArray(${o.leaves.map(x => `"${x}"`).join(', ')})`] : []), ...(o.opened ? [`opened = Dictionary[String, Mesh]({\n${Object.entries(o.opened).map(([k, v]) => `"${k}": ${r.ext('ArrayMesh', v)}`).join(',\n')}\n})`] : []), ...(o.guts ? [`guts_from = "${o.guts}"`] : []), ...(o.body || [])])}`])];
});
// how it bleeds, alive and dead (its FighterDef's `wounds`). o: {blood: [r,g,b], much: 0 = it has none, hit: the health a normal hit takes off it, inside: [r,g,b] in a cut}
exports.wounds = (d, file, o) => d.resource(file, 'WoundLook', 'res://scripts/pixels/wound_look.gd', () => [`blood = ${o.much ?? 1}`, `color = Color(${(o.blood || [0.17, 0.018, 0.03]).join(', ')}, 1)`, `normal_hit = ${o.hit ?? 5}`, ...(o.inside ? [`inside = Color(${o.inside.join(', ')}, 1)`] : [])]);
// one blow of a move
exports.hit = (r, o) => r.own('res://scripts/enemies/moves/hit_def.gd', Object.entries(o).map(([k, v]) => k === 'shape' ? `shape = &"${v}"` : k === 'tags' ? `tags = PackedStringArray(${v.map(x => `"${x}"`).join(', ')})` : `${k} = ${v}`));
exports.hitList = (r, hits) => `hits = Array[${r.ext('Script', 'res://scripts/enemies/moves/hit_def.gd')}]([${hits.map(h => exports.hit(r, h)).join(', ')}])`;
exports.moveList = (r, files) => `moves = Array[${r.ext('Script', 'res://scripts/enemies/moves/move_def.gd')}]([${files.map(x => r.ext('Resource', x)).join(', ')}])`;
