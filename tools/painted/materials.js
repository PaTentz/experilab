// Writes down which part of the painted sheets goes where: node tools/painted/materials.js
// It reads blade.json and hands.json beside it (blade.js and hands.js make those together with the pictures) and writes resources/pixels/blade.tres and
// hands.tres (PaintedSet). Numbers you change in those two files by hand are lost when this runs again: change them here.
const fs = require('fs'), path = require('path'), root = path.join(__dirname, '..', '..');
const json = f => JSON.parse(fs.readFileSync(path.join(__dirname, f), 'utf8'));
const v4 = l => 'Array[Vector4]([' + l.map(a => 'Vector4(' + a.map(x => +(+x).toFixed(5)).join(', ') + ')').join(', ') + '])';

function file(name, make) {   // make(res, sub, thing): res(path) = a file it uses, sub(id, lines) = a material in it, thing(own, shape, look)
	const files = [], subs = [], things = [], id = {};
	const res = (p, type) => { if (!id[p]) { id[p] = 'x' + (files.length + 1); files.push(`[ext_resource type="${type}" path="${p}" id="${id[p]}"]`); } return `ExtResource("${id[p]}")`; };
	const script = res('res://scripts/pixels/painted_set.gd', 'Script'), one = res('res://scripts/pixels/painted.gd', 'Script');
	const sub = (n, lines) => { subs.push(`[sub_resource type="ShaderMaterial" id="${n}"]\n${lines.join('\n')}\n`); return `SubResource("${n}")`; };
	const thing = (n, own, shape, look) => { subs.push(`[sub_resource type="Resource" id="on_${n}"]\nscript = ${one}\nown = ${own}\n${shape ? `on_shape = ${shape}\n` : ''}look = ${look}\n`); things.push(`SubResource("on_${n}")`); };
	make(res, sub, thing);
	fs.writeFileSync(path.join(root, 'resources/pixels', name + '.tres'), `[gd_resource type="Resource" script_class="PaintedSet" format=3]\n\n${files.join('\n')}\n\n${subs.join('\n')}\n[resource]\nscript = ${script}\nthings = Array[${one}]([${things.join(', ')}])\n`);
	console.log(name + '.tres:', things.length, 'things');
}
const SH = n => ['res://assets/shaders/painted/' + n + '.gdshader', 'Shader'], PIC = n => ['res://assets/textures/painted/' + n + '.png', 'Texture2D'], MAT = n => ['res://assets/materials/' + n + '.tres', 'Material'];
const p = (n, v) => `shader_parameter/${n} = ${v}`;

file('blade', (res, sub, thing) => {
	// his hall
	const wall = (n, more) => sub(n, [`resource_name = "${n}"`, `shader = ${res(...SH('round_wall'))}`, p('picture', res(...PIC('blade_hall_wall'))), p('relief', res(...PIC('blade_hall_wall_normal'))), p('stone', res(...PIC('blade_hall_stone'))), ...more]);
	thing('wall', res(...MAT('blade_room_wall')), null, wall('wall', [p('bright', 0.78), p('dry_roughness', 0.85)]));
	thing('shaft', res(...MAT('blade_shaft_wall')), null, wall('shaft', [p('bright', '1.0'), p('dry_roughness', 0.85), p('from', '1000.0'), p('to', '-1000.0')]));
	thing('floor', res(...MAT('blade_room_floor')), null, sub('floor', ['resource_name = "floor"', `shader = ${res(...SH('flat_floor'))}`, p('picture', res(...PIC('blade_hall_floor'))), p('relief', res(...PIC('blade_hall_floor_normal'))),
		p('water', res(...PIC('blade_hall_floor_wet'))), p('bright', 0.4), p('dry_roughness', 0.6)]));
	// himself: his hide, what's under it, his blade, the empty ones on the ropes, and any other shape that wears his hide: the strips that fall off him
	const map = json('blade.json'), ORDER = { y: ['F', 'B', 'L', 'R', 'T'], z: ['U', 'V', 'L', 'R'], blade: ['L', 'R'] };
	const piece = (id, n, picture, more) => {
		const part = map[n], at = [], box = [];
		for (const s of ORDER[part.along]) { const a = part.sides[s] || Object.values(part.sides)[0]; at.push([a[0], a[1], a[6] || 0, 0]); box.push([a[2], a[3], a[4], a[5]]); }
		while (at.length < 5) { at.push(at[0]); box.push(box[0]); }
		return sub(id, [`resource_name = "${id}"`, `shader = ${res(...SH(n === 'steel' ? 'nerved_steel' : 'hide'))}`, p('picture', res(...PIC(picture))), p('view_at', v4(at)), p('view_box', v4(box)),
			p('middle', 'Vector4(' + part.middle.join(', ') + ')'), p('along', ['y', 'z', 'blade'].indexOf(part.along)), p('a_metre', map.px.toFixed(1)), ...more]);
	};
	for (const n in map) {
		if (['px', 'size'].includes(n)) continue;
		const mesh = n === 'strip' ? null : res(`res://assets/models/blade/${n}.res`, 'ArrayMesh');
		if (n === 'steel') thing(n, res(...MAT('blade/steel')), mesh, piece(n, n, 'blade', [p('bright', 0.9), p('nerves', res(...PIC('blade_nerves')))]));
		else if (n === 'worn') thing(n, res(...MAT('blade/worn')), mesh, piece(n, n, 'blade', []));
		else {
			thing(n, res(...MAT('blade/blade')), mesh, piece(n, n, 'blade', n === 'strip' ? [] : [p('rim', 0.3)]));
			if (n !== 'strip') thing(n + '_under', res(...MAT('blade/under')), mesh, piece(n + '_under', n, 'blade_under', [p('rim', 0.3)]));
		}
	}
});

file('hands', (res, sub, thing) => {
	const OWN = {   // what the game makes it of: how metal, how rough, how bright here
		gun_steel: [0.45, 0.42, 0.55], steel: [0.40, 0.44, 0.52], alloy: [0.40, 0.48, 0.50], dark: [0.10, 0.55, 0.52], leather: [0, 0.75, 0.55],
		grey_leather: [0, 0.80, 0.55], old_brass: [0.55, 0.45, 0.58], pale_plate: [0, 0.50, 0.55], black_hose: [0, 0.27, 0.70] };
	const map = json('hands.json');
	for (const key in map) {
		const [mesh, surface] = key.split('|'), part = map[key], at = [], box = [], made = part.made;
		for (let s = 0; s < 6; s++) { const a = part.sides[s] || Object.values(part.sides)[0]; at.push([a[0], a[1], 0, 0]); box.push([a[2], a[3], a[4], a[5]]); }
		const id = mesh.replace(/^.*\/(\w+)\/(\w+)\.t?res$/, '$1_$2') + (mesh.includes('/player/') ? '_' + made : '');
		const group = mesh.includes('/player/') ? 'player' : 'weapons', gun = key.includes('/hand_cannon/') && made === 'gun_steel';
		const own = res(...MAT(group + '/' + made));
		const shape = res(mesh, mesh.endsWith('.tres') ? 'PrimitiveMesh' : 'ArrayMesh');
		thing(id, own, shape, sub(id, [`resource_name = "${id}"`, `shader = ${res(...SH('in_your_hands'))}`, p('picture', res(...PIC('hands'))), p('blood_map', res(...PIC('hands_blood'))), p('view_at', v4(at)), p('view_box', v4(box)),
			p('a_metre', part.px.toFixed(1)), p('metal', OWN[made][0]), p('rough', OWN[made][1]), p('bright', OWN[made][2]), ...(gun ? [p('worn_edges', 2.6)] : [])]));
	}
});
